class_name Puppet
extends Node3D
## The body of somebody who makes trouble: a round trunk, a big head with a face (FaceModel), arms
## that reach for things and a spring in the middle, like the rowers have. Looks along -Z and
## stands on its origin. Who it is and what it does is up to its TroubleActor.

const SPRING: float = 170.0
const DAMPING: float = 9.5
## Turning the head farther would break even a cartoon neck (rad).
const NECK: float = 1.5

var body: Node3D = Node3D.new()
var head: Node3D = Node3D.new()
var face: FaceModel = FaceModel.new()
var mood: FaceModel.Mood = FaceModel.Mood.HAPPY
## Where the hands want to be, in the space of the body: left, right.
var hands: PackedVector3Array = [Vector3.ZERO, Vector3.ZERO]
var arms: Array[LimbRig] = []
## Where the head sits on the body. A long neck moves it (goose).
var head_at: Vector3 = Vector3.ZERO
## Leans the trunk: forward and to the side (rad).
var lean: Vector2 = Vector2.ZERO
## Everything stands still but trembles.
var is_stiff: bool = false

var _held: PackedVector3Array = [Vector3.ZERO, Vector3.ZERO]
var _rest: PackedVector3Array = [Vector3.ZERO, Vector3.ZERO]
var _stretch: float = 0.0
var _speed: float = 0.0
var _time: float = 0.0
var _look: Vector3 = Vector3.INF
var _last: Vector3 = Vector3.ZERO


## trunk and skull draw the two big parts around their own origins, the skull hangs at head_at.
func setup(
	id: String,
	trunk: Callable,
	skull: Callable,
	new_head_at: Vector3,
	radii: Vector3,
	skin: Color,
	hair: Color,
	has_beak: bool = false
) -> void:
	_time = randf() * 6.0
	add_child(body)
	body.add_child(MeshKit.kept(["puppet", id, "trunk"], trunk))
	body.add_child(head)
	head_at = new_head_at
	head.position = head_at
	head.add_child(MeshKit.kept(["puppet", id, "skull"], skull))
	head.add_child(face)
	face.build(radii, has_beak, skin, hair)


## An arm with a sleeve and a paw. rest: where the hand hangs.
func add_arm(
	side: float, shoulder: Vector3, bones: Vector2, thick: float, colors: PackedColorArray
) -> void:
	var parts: Array[MeshInstance3D] = []
	for part: int in 3:
		var bone: float = bones.x if part == 0 else bones.y
		var build: Callable = func(tool: SurfaceTool) -> void:
			if part == 2:
				MeshKit.blob(
					tool, Vector3.ZERO, Vector3(1.35, 1.25, 1.35) * thick, colors[1], Basis(), 11, 8
				)
				return
			MeshKit.blob(
				tool,
				Vector3(0.0, -bone * 0.5, 0.0),
				Vector3(thick, bone * 0.5 + thick * 0.75, thick),
				colors[0],
				Basis(),
				11,
				8
			)
		parts.append(MeshKit.kept(["limb", part, bone, thick, colors], build))
	add_rig(side, shoulder, bones, parts)


## An arm, a wing or a flipper of three meshes that hang along -Y (LimbRig).
func add_rig(side: float, shoulder: Vector3, bones: Vector2, parts: Array[MeshInstance3D]) -> void:
	var arm: LimbRig = LimbRig.new()
	body.add_child(arm)
	arm.setup(shoulder * Vector3(side, 1.0, 1.0), bones, parts)
	arms.append(arm)
	var index: int = arms.size() - 1
	_rest[index] = shoulder * Vector3(side * 1.25, 1.0, 1.0) + Vector3(0.0, -bones.x - 0.1, -0.1)
	hands[index] = _rest[index]
	_held[index] = _rest[index]


## Something it wears or holds. Shared by all who wear it.
func wear(parent: Node3D, id: String, build: Callable) -> MeshInstance3D:
	var part: MeshInstance3D = MeshKit.kept(["puppet wear", id], build)
	parent.add_child(part)
	return part


func rest_hands() -> void:
	hands = _rest.duplicate()


## A hand goes to a point of the world.
func reach(index: int, point: Vector3) -> void:
	hands[index] = body.global_transform.affine_inverse() * point


## The head turns to a point of the world, until told otherwise. INF: it looks around.
func look_at_point(point: Vector3) -> void:
	_look = point


## Squash and stretch. Positive squashes.
func kick(amount: float = 0.4) -> void:
	_speed -= amount * 13.0


func animate(delta: float) -> void:
	var rest: float = minf(delta, 0.05)
	_time += delta
	# Whoever is thrown about bends the other way.
	var moved: Vector3 = position - _last
	_last = position
	if moved.length() < 2.0:
		_speed += clampf(moved.y / maxf(rest, 0.001), -5.0, 5.0) * 2.2 * rest
	_speed += (-_stretch * SPRING - _speed * DAMPING) * rest
	_stretch = clampf(_stretch + _speed * rest, -0.4, 0.4)
	var tall: float = 1.0 + _stretch + (0.0 if is_stiff else sin(_time * 2.6) * 0.022)
	var wide: float = 1.0 / sqrt(maxf(tall, 0.3))
	body.scale = Vector3(wide, tall, wide)
	var shiver: float = sin(_time * 52.0) * 0.012 if is_stiff else 0.0
	body.position.x = shiver
	var pace: float = minf(delta * 12.0, 1.0)
	body.rotation.x = lerp_angle(body.rotation.x, -lean.x, pace)
	body.rotation.z = lerp_angle(body.rotation.z, -lean.y, pace)
	_turn_head(delta)
	for index: int in arms.size():
		_held[index] = _held[index].lerp(hands[index], minf(delta * 16.0, 1.0))
		var side: float = signf(arms[index].position.x)
		arms[index].solve(_held[index], Vector3(side * 0.9, -0.4, 0.6))


func _turn_head(delta: float) -> void:
	face.set_mood(mood)
	head.position = head.position.lerp(head_at, minf(delta * 14.0, 1.0))
	var turn: float = sin(_time * 0.8) * 0.25
	var nod: float = 0.0
	var eyes: Vector2 = Vector2.INF
	if _look.is_finite():
		var local: Vector3 = body.global_transform.affine_inverse() * _look - head_at
		turn = clampf(atan2(-local.x, -local.z), -NECK, NECK)
		nod = clampf(atan2(local.y, Vector2(local.x, local.z).length()), -0.7, 0.6)
		eyes = Vector2(-signf(turn) * minf(absf(turn), 0.8), clampf(nod, -0.6, 0.6))
	if is_stiff:
		turn = head.rotation.y
	var pace: float = minf(delta * 10.0, 1.0)
	head.rotation.y = lerp_angle(head.rotation.y, turn, pace)
	head.rotation.x = lerp_angle(head.rotation.x, nod + lean.x * 0.7, pace)
	head.rotation.z = lerp_angle(
		head.rotation.z, 0.0 if is_stiff else sin(_time * 1.7) * 0.06, pace
	)
	face.animate(delta, eyes)
