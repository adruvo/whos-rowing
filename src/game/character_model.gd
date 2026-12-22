class_name CharacterModel
extends Node3D
## A round little rower with a big head, or a giant rubber duck for bot seats. Built from
## smooth blobs; posed by the world view from the sim state, with springy squash and
## stretch, arms that hold the oar and a face that shows how it is going.

const SHIRTS: PackedColorArray = [
	Color("f0413f"), Color("2fa8e0"), Color("ffb31a"), Color("9b6bf2"), Color("6cc234")
]
## With the color safe palette: hues told apart with every common color blindness (after
## Okabe and Ito), and far apart in lightness as well.
const SAFE_SHIRTS: PackedColorArray = [
	Color("d55e00"), Color("0072b2"), Color("f0e442"), Color("cc79a7"), Color("009e73")
]
const SKINS: PackedColorArray = [
	Color("ffcf9f"), Color("a8683c"), Color("f2b483"), Color("7a4a2c"), Color("ffd9b0")
]
const PANTS: Color = Color("33415f")
const DUCK_COLOR: Color = Color("ffc91f")
const HEAD: Vector3 = Vector3(0.43, 0.41, 0.4)
const DUCK_HEAD: Vector3 = Vector3(0.42, 0.39, 0.4)
const HEAD_Y: float = 1.12
const DUCK_HEAD_Y: float = 0.98
const SHOULDER: Vector3 = Vector3(0.3, 0.72, 0.0)
const ARM: float = 0.44
const SIZE: float = 1.18
## A swimmer dries in this time.
const DRY_SECONDS: float = 8.0
const SPRING: float = 190.0
const DAMPING: float = 11.0

var is_duck: bool = false

var _body: Node3D
var _head: Node3D
var _face: FaceModel
var _arms: Array[Node3D] = []
var _legs: Array[Node3D] = []
var _stretch: float = 0.0
var _stretch_speed: float = 0.0
var _time: float = 0.0
var _mood: FaceModel.Mood = FaceModel.Mood.HAPPY
var _cheer: float = 0.0
var _slip: float = 0.0
var _slip_mood: FaceModel.Mood = FaceModel.Mood.OOPS
var _bucket: Node3D
var _scoop: float = 0.0
var _signal: float = 0.0
var _signal_way: Vector3 = Vector3.UP
## Side to side rocking after a knock, dies away by itself.
var _wobble: float = 0.0
## 1 dripping, 0 dry.
var _wet: float = 0.0
var _wet_paint: ShaderMaterial
## Little stars that circle the head of somebody who was knocked out.
var _stars: Node3D


## Shirt (and blade) color of a player slot, color safe when the setting asks for it.
static func shirt_of(slot: int) -> Color:
	var shirts: PackedColorArray = SAFE_SHIRTS if Palette.color_safe else SHIRTS
	return shirts[posmod(slot, shirts.size())]


func build(slot: int, hat: String, duck: bool, mood: RowBot.Mood = RowBot.Mood.LATE) -> void:
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	_arms.clear()
	_legs.clear()
	_bucket = null
	_stars = null
	is_duck = duck
	_time = float(slot) * 1.7
	_body = Node3D.new()
	_body.scale = Vector3.ONE * SIZE
	add_child(_body)
	_head = Node3D.new()
	_head.position.y = DUCK_HEAD_Y if duck else HEAD_Y
	_body.add_child(_head)
	var shirt: Color = shirt_of(slot)
	var skin: Color = DUCK_COLOR if duck else SKINS[slot % SKINS.size()]
	var torso: SurfaceTool = MeshKit.begin()
	var skull: SurfaceTool = MeshKit.begin()
	if duck:
		_duck_body(torso)
		MeshKit.blob(
			skull, Vector3.ZERO, DUCK_HEAD, MeshKit.glossy(DUCK_COLOR, 0.55), Basis(), 22, 14
		)
		HatModel.add_mood(skull, mood, Vector3(0.0, DUCK_HEAD.y, 0.0))
	else:
		_person_body(torso, shirt)
		_person_head(skull, skin, hat)
	_body.add_child(MeshKit.instance(torso))
	_head.add_child(MeshKit.instance(skull))
	_face = FaceModel.new()
	_head.add_child(_face)
	_face.build(DUCK_HEAD if duck else HEAD, duck, skin)
	for side: float in [-1.0, 1.0]:
		_arms.append(_wing(side) if duck else _arm(side, shirt, skin))
		_body.add_child(_arms[_arms.size() - 1])
		if not duck:
			_legs.append(_leg(side))
			_body.add_child(_legs[_legs.size() - 1])


## Squash and stretch kick, for landings, grabs and bumps. Positive squashes.
func squash(amount: float = 0.35) -> void:
	_stretch_speed -= amount * 14.0


## Rocks the whole body from side to side for a moment, like a toy that was knocked.
func wobble(amount: float) -> void:
	_wobble = clampf(maxf(_wobble, amount), 0.0, 1.0)


func is_wobbling() -> bool:
	return _wobble > 0.02


## Arms up and a big grin for a moment.
func cheer(seconds: float = 0.7) -> void:
	_cheer = maxf(_cheer, seconds)


## A stroke went wrong: show it on the face for a moment.
func blunder(mood: FaceModel.Mood, seconds: float = 1.3) -> void:
	_slip = seconds
	_slip_mood = mood
	_stretch_speed += 3.0


func set_mood(mood: FaceModel.Mood) -> void:
	_mood = mood


func mood() -> FaceModel.Mood:
	return _face.mood()


## state is CrewMember.State. stroke -1..1 leans the rower with the oar, moving tells
## if the character walks or swims, carrying lifts the arms, stunned lays it down.
func pose(
	state: int, stroke: float, moving: bool, carrying: bool, stunned: bool, delta: float
) -> void:
	_time += delta
	_cheer = maxf(_cheer - delta, 0.0)
	_slip = maxf(_slip - delta, 0.0)
	var feels: FaceModel.Mood = _mood
	if _slip > 0.0:
		feels = _slip_mood
	elif _cheer > 0.0 and _mood != FaceModel.Mood.PANIC:
		feels = FaceModel.Mood.CHEER
	_face.set_mood(FaceModel.Mood.DIZZY if stunned else feels)
	_face.animate(delta, sin(_time * 0.7) * 0.8)
	_spring(delta)
	_wobble = move_toward(_wobble, 0.0, delta * 1.6)
	_show_stars(stunned, delta)
	_soak(state == CrewMember.State.SWIMMING, delta)
	var wave: float = sin(_time * 12.0)
	var lean: float = 0.0
	var arms: float = -0.25
	var spread: float = 0.35
	var lift: float = 0.0
	var tilt: float = 0.0
	var panic: bool = feels == FaceModel.Mood.PANIC
	match state:
		CrewMember.State.SEATED:
			lean = stroke * 0.42
			lift = -0.26
		CrewMember.State.STANDING:
			lift = absf(wave) * 0.1 if moving else 0.0
			tilt = 0.0
			if carrying:
				arms = -2.75
				spread = 0.12
			if stunned:
				tilt = -1.45
				lift = 0.12
				arms = -2.6 + wave * 0.5
				spread = 0.7
		CrewMember.State.SWIMMING:
			lift = -0.95 + sin(_time * 5.0) * 0.06
			arms = -2.3 + wave * 0.5
			spread = 0.7
			lean = -0.3 if moving else 0.0
		CrewMember.State.CLIMBING:
			lift = -0.45 + sin(_time * 20.0) * 0.05
			arms = -2.7
			lean = -0.5
	if _cheer > 0.0 and not carrying and state != CrewMember.State.SEATED:
		arms = -2.8 + wave * 0.25
	_body.position.y = lerpf(_body.position.y, lift, minf(delta * 14.0, 1.0))
	_body.rotation.x = lerp_angle(_body.rotation.x, lean + tilt, minf(delta * 12.0, 1.0))
	_body.rotation.z = wave * 0.07 if moving and state == CrewMember.State.STANDING else 0.0
	_body.rotation.z += sin(_time * 19.0) * _wobble * 0.32
	# The head stays upright while the body leans, and shakes in panic.
	_head.rotation.x = -_body.rotation.x * 0.55 if not stunned else 0.0
	_head.rotation.y = sin(_time * 30.0) * 0.1 if panic else sin(_time * 0.9) * 0.12
	_head.rotation.z = sin(_time * 1.3) * 0.05
	var walking: bool = moving and state == CrewMember.State.STANDING
	for index: int in 2:
		var side: float = -1.0 if index == 0 else 1.0
		var swing: float = wave * 0.9 * side if walking and not carrying else 0.0
		_arms[index].rotation = Vector3(arms + swing, 0.0, spread * side)
		_arms[index].scale = Vector3.ONE
		if index < _legs.size():
			_legs[index].rotation.x = -wave * 0.9 * side if walking else 0.0
			if state == CrewMember.State.SEATED:
				_legs[index].rotation.x = 1.45


## Puts both hands on a point in the world (the oar handle). Call after pose.
func hold(point: Vector3) -> void:
	if _arms.is_empty():
		return
	var local: Vector3 = _body.global_transform.affine_inverse() * point
	for index: int in 2:
		var side: float = -1.0 if index == 0 else 1.0
		var arm: Node3D = _arms[index]
		var target: Vector3 = local + Vector3(side * 0.07, 0.0, 0.0)
		var way: Vector3 = target - arm.position
		var reach: float = clampf(way.length() / ARM, 0.6, 1.9)
		if way.length() < 0.05:
			continue
		# The arm mesh hangs along -Y.
		var turn: Quaternion = Quaternion(Vector3.DOWN, way.normalized())
		arm.basis = Basis(turn) * Basis.from_scale(Vector3(1.0, reach, 1.0))


## Turns the head toward a point, as far as a neck allows (and then some). After pose.
func look_toward(point: Vector3) -> void:
	var local: Vector3 = _body.global_transform.affine_inverse() * point
	_head.rotation.y = clampf(atan2(-local.x, -local.z), -2.1, 2.1) + sin(_time * 30.0) * 0.06


## Throws water over the side with a bucket. Call after pose while it goes on, with false
## when it is over.
func bail(active: bool, delta: float) -> void:
	if not active:
		if _bucket != null:
			_bucket.visible = false
		return
	if _bucket == null:
		_bucket = _make_bucket()
		_body.add_child(_bucket)
	_bucket.visible = true
	_scoop = fmod(_scoop + delta * 1.9, 1.0)
	# Down into the water, up and out to the side.
	var up: float = smoothstep(0.1, 0.55, _scoop) * (1.0 - smoothstep(0.8, 1.0, _scoop))
	_body.rotation.x = lerpf(-0.6, 0.05, up)
	_body.rotation.y = up * 0.9
	_bucket.position = Vector3(0.0, lerpf(0.12, 0.95, up), -0.62)
	_bucket.rotation = Vector3(-up * 1.5, 0.0, 0.0)
	hold(_body.to_global(_bucket.position + Vector3(0.0, 0.2, 0.0)))


## Sticks one arm out for a moment, in a direction of the world.
func signal_way(way: Vector3) -> void:
	_signal = 0.9
	_signal_way = way
	_stretch_speed += 2.5


## The arm of signal_way. Call last, it wins over the oar.
func finish_pose(delta: float) -> void:
	if _scoop > 0.0 and (_bucket == null or not _bucket.visible):
		_scoop = 0.0
		_body.rotation.y = 0.0
	if _signal <= 0.0 or _arms.is_empty():
		return
	_signal -= delta
	var local: Vector3 = (_body.global_transform.basis.inverse() * _signal_way).normalized()
	var index: int = 1 if local.x > 0.0 else 0
	var shake: float = sin(_time * 16.0) * 0.12
	_arms[index].basis = (
		Basis(Quaternion(Vector3.DOWN, (local + Vector3(0.0, 0.25 + shake, 0.0)).normalized()))
		* Basis.from_scale(Vector3(1.15, 1.5, 1.15))
	)


## Out of the water a swimmer stays dark and shiny for a while and then dries.
func _soak(swims: bool, delta: float) -> void:
	var before: float = _wet
	_wet = 1.0 if swims else move_toward(_wet, 0.0, delta / DRY_SECONDS)
	if _wet == before:
		return
	if _wet_paint == null:
		_wet_paint = MeshKit.solid().duplicate()
	_wet_paint.set_shader_parameter("wet", _wet)
	if (before > 0.0) == (_wet > 0.0):
		return
	for node: Node in find_children("*", "MeshInstance3D", true, false):
		(node as MeshInstance3D).material_override = _wet_paint if _wet > 0.0 else null


func _show_stars(stunned: bool, delta: float) -> void:
	if not stunned:
		if _stars != null:
			_stars.visible = false
		return
	if _stars == null:
		_stars = _make_stars()
		_head.add_child(_stars)
	_stars.visible = true
	_stars.rotation.y += delta * 5.0
	_stars.position.y = 0.62 + sin(_time * 6.0) * 0.04


func _make_stars() -> Node3D:
	var ring: Node3D = Node3D.new()
	var tool: SurfaceTool = MeshKit.begin()
	for star: int in 3:
		var angle: float = TAU * float(star) / 3.0
		var center: Vector3 = Vector3(cos(angle) * 0.42, float(star % 2) * 0.07, sin(angle) * 0.42)
		_star(tool, center, 0.11, Color("ffd23f") if star != 1 else Color("fff6e0"))
	ring.add_child(MeshKit.instance(tool, false))
	return ring


## A flat five pointed star facing out of the ring, lit from both sides.
static func _star(tool: SurfaceTool, center: Vector3, radius: float, color: Color) -> void:
	var out: Vector3 = Vector3(center.x, 0.0, center.z).normalized()
	var up: Vector3 = Vector3.UP
	var across: Vector3 = up.cross(out)
	for point: int in 10:
		var a: float = TAU * float(point) / 10.0
		var b: float = TAU * float(point + 1) / 10.0
		var ra: float = radius if point % 2 == 0 else radius * 0.45
		var rb: float = radius if point % 2 == 1 else radius * 0.45
		var pa: Vector3 = center + (up * cos(a) + across * sin(a)) * ra
		var pb: Vector3 = center + (up * cos(b) + across * sin(b)) * rb
		MeshKit.tri(tool, center, pa, pb, color, out)
		MeshKit.tri(tool, center, pa, pb, color.darkened(0.15), -out)


func _make_bucket() -> Node3D:
	var tool: SurfaceTool = MeshKit.begin()
	MeshKit.prism(tool, Vector3.ZERO, 0.17, 0.24, 0.34, 10, Color("9aa5b1"))
	MeshKit.prism(tool, Vector3(0.0, 0.3, 0.0), 0.255, 0.255, 0.06, 10, Color("e4572e"))
	MeshKit.prism(tool, Vector3(0.0, 0.345, 0.0), 0.2, 0.2, 0.02, 10, Color("48d6c9"))
	return MeshKit.instance(tool)


func _spring(delta: float) -> void:
	var rest: float = minf(delta, 0.05)
	_stretch_speed += (-_stretch * SPRING - _stretch_speed * DAMPING) * rest
	_stretch = clampf(_stretch + _stretch_speed * rest, -0.45, 0.45)
	# Breathing, so nobody stands like a statue while waiting.
	var tall: float = 1.0 + _stretch + sin(_time * 2.3) * 0.018
	var wide: float = 1.0 / sqrt(tall)
	_body.scale = Vector3(wide, tall, wide) * SIZE


func _person_body(tool: SurfaceTool, shirt: Color) -> void:
	MeshKit.blob(tool, Vector3(0.0, 0.34, 0.0), Vector3(0.31, 0.2, 0.28), PANTS)
	MeshKit.blob(tool, Vector3(0.0, 0.56, 0.0), Vector3(0.34, 0.34, 0.3), shirt)
	# White sailor stripes.
	for stripe: int in 2:
		var y: float = 0.5 + 0.17 * float(stripe)
		var wide: float = 0.345 - 0.03 * float(stripe)
		MeshKit.prism(tool, Vector3(0.0, y, 0.0), wide, wide - 0.005, 0.07, 14, Color("fff6e0"))
	# Belt with a brass buckle, a sailor collar on the back and a knotted neckerchief.
	MeshKit.prism(tool, Vector3(0.0, 0.37, 0.0), 0.322, 0.33, 0.06, 16, Color("5a3a22"))
	MeshKit.box(tool, Vector3(0.0, 0.4, -0.315), Vector3(0.1, 0.075, 0.03), Color("e8b84a"))
	MeshKit.blob(
		tool, Vector3(0.0, 0.8, 0.17), Vector3(0.24, 0.05, 0.16), PANTS, Basis(Vector3.RIGHT, 0.5)
	)
	MeshKit.prism(tool, Vector3(0.0, 0.82, 0.0), 0.2, 0.17, 0.05, 12, Color("fff6e0"))
	MeshKit.blob(tool, Vector3(0.0, 0.78, -0.23), Vector3(0.06, 0.05, 0.04), shirt.darkened(0.3))
	for side: float in [-1.0, 1.0]:
		MeshKit.blob(
			tool,
			Vector3(side * 0.05, 0.7, -0.27),
			Vector3(0.035, 0.08, 0.025),
			shirt.darkened(0.3),
			Basis(Vector3.BACK, side * 0.35)
		)


func _person_head(tool: SurfaceTool, skin: Color, hat: String) -> void:
	MeshKit.blob(tool, Vector3.ZERO, HEAD, MeshKit.glossy(skin, 0.18), Basis(), 22, 14)
	for side: float in [-1.0, 1.0]:
		MeshKit.blob(
			tool, Vector3(side * 0.42, -0.02, 0.03), Vector3(0.08, 0.11, 0.07), skin.darkened(0.08)
		)
		# Rosy cheeks.
		MeshKit.blob(
			tool,
			Vector3(side * 0.27, -0.12, -0.285),
			Vector3(0.075, 0.05, 0.03),
			skin.lerp(Color("ff6b6b"), 0.5)
		)
	MeshKit.blob(tool, Vector3(0.0, -0.05, -0.4), Vector3(0.065, 0.06, 0.07), skin.darkened(0.06))
	if hat.is_empty() or hat == "none":
		# A tuft of hair for the hatless.
		for tuft: int in 3:
			MeshKit.blob(
				tool,
				Vector3(float(tuft - 1) * 0.13, 0.36, -0.04),
				Vector3(0.14, 0.12, 0.2),
				Color("6b3f23")
			)
	else:
		HatModel.add(tool, hat, Vector3(0.0, HEAD.y - 0.06, 0.0))


func _duck_body(tool: SurfaceTool) -> void:
	MeshKit.blob(
		tool,
		Vector3(0.0, 0.4, 0.08),
		Vector3(0.46, 0.36, 0.5),
		MeshKit.glossy(DUCK_COLOR, 0.55),
		Basis(),
		22,
		14
	)
	MeshKit.blob(
		tool,
		Vector3(0.0, 0.62, 0.55),
		Vector3(0.16, 0.12, 0.24),
		DUCK_COLOR.darkened(0.04),
		Basis(Vector3.RIGHT, -0.7)
	)
	MeshKit.blob(tool, Vector3(0.0, 0.36, -0.24), Vector3(0.3, 0.26, 0.22), Color("ffe17a"))


func _arm(side: float, shirt: Color, skin: Color) -> Node3D:
	var pivot: Node3D = Node3D.new()
	pivot.position = SHOULDER * Vector3(side, 1.0, 1.0)
	var tool: SurfaceTool = MeshKit.begin()
	MeshKit.blob(tool, Vector3(0.0, -0.12, 0.0), Vector3(0.115, 0.2, 0.115), shirt.darkened(0.08))
	MeshKit.blob(tool, Vector3(0.0, -0.3, 0.0), Vector3(0.085, 0.14, 0.085), skin)
	MeshKit.blob(tool, Vector3(0.0, -0.42, 0.0), Vector3(0.115, 0.1, 0.115), skin)
	pivot.add_child(MeshKit.instance(tool))
	return pivot


func _wing(side: float) -> Node3D:
	var pivot: Node3D = Node3D.new()
	pivot.position = Vector3(side * 0.4, 0.58, 0.0)
	var tool: SurfaceTool = MeshKit.begin()
	MeshKit.blob(
		tool, Vector3(0.0, -0.2, 0.02), Vector3(0.1, 0.27, 0.18), DUCK_COLOR.darkened(0.12)
	)
	pivot.add_child(MeshKit.instance(tool))
	return pivot


func _leg(side: float) -> Node3D:
	var pivot: Node3D = Node3D.new()
	pivot.position = Vector3(side * 0.14, 0.3, 0.0)
	var tool: SurfaceTool = MeshKit.begin()
	MeshKit.blob(tool, Vector3(0.0, -0.1, 0.0), Vector3(0.12, 0.17, 0.12), PANTS)
	MeshKit.blob(tool, Vector3(0.0, -0.24, -0.05), Vector3(0.13, 0.08, 0.19), Color("f2f2f2"))
	pivot.add_child(MeshKit.instance(tool))
	return pivot
