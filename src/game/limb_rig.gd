class_name LimbRig
extends Node3D
## An arm or a leg of two bones: from the joint it hangs on over an elbow or knee to a hand or
## foot. Give it a place to reach and a side to bend to; the bones stretch a little when the
## place is out of reach, like everything in a cartoon. Space: that of the parent.

## The bones get this much longer than built before the hand lets go.
const STRETCH: float = 1.5

## Meshes that were built before.
static var _limbs: Dictionary[String, Array] = {}

var upper: Node3D = Node3D.new()
var lower: Node3D = Node3D.new()
var tip: Node3D = Node3D.new()

var _lengths: Vector2 = Vector2(0.3, 0.28)


## at: the shoulder or hip. lengths: upper and lower bone. The meshes hang along -Y from their
## joint, the one of the tip sits on the wrist or ankle.
func setup(at: Vector3, lengths: Vector2, meshes: Array[MeshInstance3D]) -> void:
	position = at
	_lengths = lengths
	for part: Node3D in [upper, lower, tip]:
		add_child(part)
	upper.add_child(meshes[0])
	lower.add_child(meshes[1])
	tip.add_child(meshes[2])


## Where the tip can go at most, from the joint.
func reach() -> float:
	return (_lengths.x + _lengths.y) * STRETCH


## Bends the limb so the tip is at target. bend: the way the elbow or knee points. grip: the
## basis of the hand or foot, IDENTITY lets it follow the lower bone.
func solve(target: Vector3, bend: Vector3, grip: Basis = Basis.IDENTITY) -> void:
	var way: Vector3 = target - position
	var far: float = clampf(way.length(), 0.08, reach())
	var along: Vector3 = way.normalized() if way.length() > 0.001 else Vector3.DOWN
	var total: float = _lengths.x + _lengths.y
	var grow: float = maxf(far / (total * 0.985), 1.0)
	var a: float = _lengths.x * grow
	var b: float = _lengths.y * grow
	# Law of cosines: how far along the way the elbow is and how far beside it.
	var near: float = clampf((far * far + a * a - b * b) / (2.0 * far), -a, a)
	var beside: float = sqrt(maxf(a * a - near * near, 0.0))
	var out: Vector3 = bend - along * bend.dot(along)
	out = out.normalized() if out.length() > 0.001 else along.cross(Vector3.RIGHT).normalized()
	var elbow: Vector3 = along * near + out * beside
	var hand: Vector3 = along * far
	upper.basis = _hang(elbow, out, a / _lengths.x)
	lower.position = elbow
	lower.basis = _hang(hand - elbow, out, b / _lengths.y)
	tip.position = hand
	tip.basis = grip if grip != Basis.IDENTITY else _hang(hand - elbow, out, 1.0)


## A basis whose -Y runs along a bone and whose +Z looks to the outside of the bend.
static func _hang(bone: Vector3, out: Vector3, grow: float) -> Basis:
	var y: Vector3 = -bone.normalized() if bone.length() > 0.001 else Vector3.UP
	var x: Vector3 = y.cross(out)
	x = x.normalized() if x.length() > 0.001 else Vector3.RIGHT
	return Basis(x, y * grow, x.cross(y))


## The three meshes of an arm or a leg, built once (MeshKit.kept).
static func kept(key: Array, build: Callable) -> Array[MeshInstance3D]:
	var name_of: String = str(key)
	if not _limbs.has(name_of):
		var made: Array[MeshInstance3D] = build.call()
		var shapes: Array[Mesh] = []
		for part: MeshInstance3D in made:
			shapes.append(part.mesh)
		_limbs[name_of] = shapes
		return made
	var parts: Array[MeshInstance3D] = []
	for shape: Mesh in _limbs[name_of]:
		var part: MeshInstance3D = MeshInstance3D.new()
		part.mesh = shape
		parts.append(part)
	return parts
