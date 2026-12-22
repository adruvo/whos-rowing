class_name FaceModel
extends Node3D
## Big eyes, brows and a mouth on a round head (or the eyes and beak of a duck). Shows
## what a rower feels: effort on a pull, joy in sync, panic when the boat tips.
## The face looks along -Z and sits on an ellipsoid with the given radii.

enum Mood { HAPPY, STRAIN, CHEER, PANIC, DIZZY, SLEEPY, OOPS }

const DARK: Color = Color("2a2233")
const LIP: Color = Color("8c2f39")
const TONGUE: Color = Color("ff7d7d")
const BEAK: Color = Color("ff8a2b")

var _radii: Vector3 = Vector3.ONE
var _duck: bool = false
var _eyes: Array[Node3D] = []
var _pupils: Array[Node3D] = []
var _brows: Array[Node3D] = []
var _lids: Array[Node3D] = []
var _mouths: Dictionary[int, MeshInstance3D] = {}
var _beak: Node3D
var _mood: Mood = Mood.HAPPY
var _time: float = 0.0
var _blink: float = 2.0
var _open: float = 0.0
var _size: float = 1.0


func build(radii: Vector3, duck: bool, skin: Color) -> void:
	_radii = radii
	_duck = duck
	_time = randf() * 10.0
	for side: float in [-1.0, 1.0]:
		_build_eye(side, skin)
	if duck:
		_build_beak()
	else:
		_build_mouths()
	_show_mouth()


func set_mood(mood: Mood) -> void:
	if mood == _mood:
		return
	_mood = mood
	_show_mouth()


func mood() -> Mood:
	return _mood


## Blinks, looks around and moves the brows toward the current mood. look is where the
## pupils go, -1..1 to each side.
func animate(delta: float, look: float) -> void:
	_time += delta
	_blink -= delta
	if _blink < -0.12:
		_blink = 1.6 + fmod(_time * 7.3, 2.4)
	var wide: float = 1.0
	var lid: float = 0.0
	var tilt: float = 0.0
	var raise: float = 0.0
	var pupil: float = 1.0
	var open: float = 0.15
	match _mood:
		Mood.STRAIN:
			wide = 0.72
			tilt = -0.5
			raise = -0.05
			open = 0.0
		Mood.CHEER:
			wide = 1.08
			raise = 0.07
			open = 0.9
		Mood.PANIC:
			wide = 1.35
			tilt = 0.5
			raise = 0.13
			pupil = 0.55
			open = 1.0
		Mood.DIZZY:
			wide = 1.1
			raise = 0.04
			pupil = 0.7
			open = 0.5
		Mood.SLEEPY:
			lid = 0.62
			tilt = 0.15
			open = 0.0
		Mood.OOPS:
			wide = 1.2
			raise = 0.1
			pupil = 0.75
			open = 0.35
	if _blink < 0.0 and _mood != Mood.PANIC:
		lid = 1.0
	var pace: float = minf(delta * 16.0, 1.0)
	_size = lerpf(_size, wide, pace)
	_open = lerpf(_open, open, pace)
	for index: int in 2:
		var side: float = -1.0 if index == 0 else 1.0
		_eyes[index].scale = Vector3(minf(_size, 1.15), _size, 1.0)
		var at: Vector2 = Vector2(look * 0.045, 0.0)
		if _mood == Mood.DIZZY:
			at = Vector2.from_angle(_time * 9.0 * side) * 0.05
		elif _mood == Mood.PANIC:
			at += Vector2(sin(_time * 41.0), cos(_time * 37.0)) * 0.012
		_pupils[index].position = Vector3(at.x, at.y, 0.0)
		_pupils[index].scale = Vector3(pupil, pupil, 1.0)
		_lids[index].visible = lid > 0.05
		_lids[index].scale = Vector3(1.0, maxf(lid, 0.05), 1.0)
		_brows[index].position.y = lerpf(_brows[index].position.y, _brow_height() + raise, pace)
		_brows[index].rotation.z = lerp_angle(_brows[index].rotation.z, tilt * -side, pace)
	if _beak != null:
		_beak.rotation.x = _open * 0.6


func _brow_height() -> float:
	return _radii.y * 0.62


## Z of the face surface at a point.
func _surface(x: float, y: float) -> float:
	var rest: float = 1.0 - pow(x / _radii.x, 2.0) - pow(y / _radii.y, 2.0)
	return -_radii.z * sqrt(maxf(rest, 0.02))


func _build_eye(side: float, skin: Color) -> void:
	var at: Vector2 = Vector2(side * _radii.x * 0.4, _radii.y * 0.16)
	var eye: Node3D = Node3D.new()
	eye.position = Vector3(at.x, at.y, _surface(at.x, at.y) + 0.02)
	add_child(eye)
	var white: SurfaceTool = MeshKit.begin()
	var size: float = _radii.x * 0.33
	MeshKit.blob(
		white, Vector3.ZERO, Vector3(size, size * 1.12, 0.07), MeshKit.glossy(Color.WHITE, 0.8)
	)
	eye.add_child(MeshKit.instance(white, false))
	var pupil: Node3D = Node3D.new()
	var dark: SurfaceTool = MeshKit.begin()
	MeshKit.blob(
		dark,
		Vector3(0.0, 0.0, -0.06),
		Vector3(size * 0.58, size * 0.66, 0.035),
		MeshKit.glossy(DARK, 0.9),
		Basis.IDENTITY,
		10,
		6
	)
	MeshKit.blob(
		dark,
		Vector3(size * 0.2, size * 0.26, -0.09),
		Vector3(size * 0.17, size * 0.17, 0.02),
		Color.WHITE,
		Basis.IDENTITY,
		6,
		4
	)
	pupil.add_child(MeshKit.instance(dark, false))
	eye.add_child(pupil)
	# The lid hangs from the top of the eye and is scaled down over it.
	var lid: Node3D = Node3D.new()
	lid.position = Vector3(0.0, size * 1.15, -0.02)
	var cover: SurfaceTool = MeshKit.begin()
	MeshKit.blob(
		cover,
		Vector3(0.0, -size * 1.15, 0.0),
		Vector3(size * 1.06, size * 1.2, 0.11),
		skin.darkened(0.12)
	)
	lid.add_child(MeshKit.instance(cover, false))
	eye.add_child(lid)
	var brow: Node3D = Node3D.new()
	brow.position = Vector3(at.x, _brow_height(), _surface(at.x, _brow_height()) - 0.05)
	var line: SurfaceTool = MeshKit.begin()
	MeshKit.blob(line, Vector3.ZERO, Vector3(size * 0.95, 0.035, 0.04), DARK, Basis.IDENTITY, 8, 5)
	brow.add_child(MeshKit.instance(line, false))
	add_child(brow)
	_eyes.append(eye)
	_pupils.append(pupil)
	_lids.append(lid)
	_brows.append(brow)


func _build_beak() -> void:
	var upper: SurfaceTool = MeshKit.begin()
	var front: Vector3 = Vector3(0.0, -_radii.y * 0.26, -_radii.z * 0.92)
	MeshKit.blob(
		upper,
		front + Vector3(0.0, 0.03, -0.16),
		Vector3(0.24, 0.07, 0.26),
		BEAK,
		Basis(Vector3.RIGHT, 0.12)
	)
	add_child(MeshKit.instance(upper, false))
	_beak = Node3D.new()
	_beak.position = front + Vector3(0.0, -0.02, 0.05)
	var lower: SurfaceTool = MeshKit.begin()
	MeshKit.blob(lower, Vector3(0.0, -0.02, -0.17), Vector3(0.18, 0.045, 0.2), BEAK.darkened(0.2))
	_beak.add_child(MeshKit.instance(lower, false))
	add_child(_beak)


func _build_mouths() -> void:
	var smile: SurfaceTool = MeshKit.begin()
	_line_mouth(smile, 0.17, 0.09, 0.028)
	_add_mouth(Mood.HAPPY, smile)
	var grit: SurfaceTool = MeshKit.begin()
	_round_mouth(grit, Vector2(0.15, 0.065), 0.0, DARK, 0.012)
	for tooth: int in 3:
		_round_mouth(grit, Vector2(0.036, 0.042), float(tooth - 1) * 0.088, Color.WHITE, 0.02)
	_add_mouth(Mood.STRAIN, grit)
	var cheer: SurfaceTool = MeshKit.begin()
	_round_mouth(cheer, Vector2(0.18, 0.15), 0.0, LIP, 0.012)
	_round_mouth(cheer, Vector2(0.11, 0.07), 0.0, TONGUE, 0.02, -0.06)
	_round_mouth(cheer, Vector2(0.13, 0.032), 0.0, Color.WHITE, 0.024, 0.085)
	_add_mouth(Mood.CHEER, cheer)
	var scream: SurfaceTool = MeshKit.begin()
	_round_mouth(scream, Vector2(0.13, 0.19), 0.0, LIP, 0.012)
	_round_mouth(scream, Vector2(0.08, 0.08), 0.0, TONGUE, 0.02, -0.08)
	_add_mouth(Mood.PANIC, scream)
	var wavy: SurfaceTool = MeshKit.begin()
	_line_mouth(wavy, 0.16, -0.07, 0.028)
	_add_mouth(Mood.DIZZY, wavy)
	var small: SurfaceTool = MeshKit.begin()
	_round_mouth(small, Vector2(0.06, 0.07), 0.0, LIP, 0.012)
	_add_mouth(Mood.OOPS, small)


func _add_mouth(key: Mood, tool: SurfaceTool) -> void:
	var node: MeshInstance3D = MeshKit.instance(tool, false)
	node.visible = false
	add_child(node)
	_mouths[key] = node


func _show_mouth() -> void:
	var wanted: Mood = _mood
	if not _mouths.has(wanted):
		wanted = Mood.HAPPY
	for key: int in _mouths:
		_mouths[key].visible = key == wanted


## A curved line across the face. curve lifts the corners (smile) or drops them.
func _line_mouth(tool: SurfaceTool, half: float, curve: float, thick: float) -> void:
	var steps: int = 8
	var base: float = -_radii.y * 0.42
	for step: int in steps:
		var points: Array[Vector3] = []
		for corner: int in 2:
			var t: float = lerpf(-1.0, 1.0, float(step + corner) / float(steps))
			var width: float = thick * (1.0 - 0.45 * t * t)
			var y: float = base + curve * t * t
			for edge: float in [width, -width]:
				points.append(Vector3(t * half, y + edge, _surface(t * half, y + edge) - 0.014))
		MeshKit.quad(tool, points[0], points[1], points[3], points[2], DARK, Vector3.FORWARD)


## A filled ellipse on the face.
func _round_mouth(
	tool: SurfaceTool, half: Vector2, x: float, color: Color, lift: float, y: float = 0.0
) -> void:
	var center: Vector2 = Vector2(x, -_radii.y * 0.42 + y)
	var sides: int = 12
	var middle: Vector3 = Vector3(center.x, center.y, _surface(center.x, center.y) - lift)
	for side: int in sides:
		var rim: Array[Vector3] = []
		for corner: int in 2:
			var angle: float = TAU * float(side + corner) / float(sides)
			var point: Vector2 = center + Vector2(cos(angle), sin(angle)) * half
			rim.append(Vector3(point.x, point.y, _surface(point.x, point.y) - lift))
		MeshKit.tri(tool, middle, rim[0], rim[1], color, Vector3.FORWARD)
