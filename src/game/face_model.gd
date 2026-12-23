class_name FaceModel
extends Node3D
## Big eyes with lids, brows and a mouth on a round head (or the eyes and beak of a duck).
## Shows what a rower feels: effort on a pull, joy in sync, panic when the boat tips, anger at
## the one who got it wrong. The face looks along -Z and sits on an ellipsoid with given radii.

enum Mood { HAPPY, STRAIN, CHEER, PANIC, DIZZY, SLEEPY, OOPS, ANGRY, COLD, HOLD }

const DARK: Color = Color("2a2233")
const LIP: Color = Color("8c2f39")
const TONGUE: Color = Color("ff7d7d")
const BEAK: Color = Color("ff8a2b")
const SWEAT: Color = Color("bfeaff")
const FLUSH: Color = Color("ff5a4a")
## Per mood: how open the eyes are, upper lid, lower lid, slant and height of the brows, size of
## the pupils, how far a beak opens, how red and big the cheeks are.
const LOOK_SIZE: int = 8
## One row per mood, as one flat list (nested packed constants come out empty).
const LOOKS: PackedFloat32Array = [
	1.0,
	0.12,
	0.0,
	0.08,
	0.0,
	1.0,
	0.12,
	0.6,
	0.86,
	0.34,
	0.3,
	-0.42,
	-0.055,
	0.85,
	0.0,
	1.25,
	1.12,
	0.0,
	0.42,
	0.16,
	0.05,
	1.12,
	0.95,
	1.1,
	1.36,
	0.0,
	0.0,
	0.5,
	0.09,
	0.5,
	1.0,
	0.0,
	1.15,
	0.0,
	0.0,
	0.12,
	0.05,
	0.62,
	0.5,
	0.3,
	1.0,
	0.66,
	0.0,
	0.22,
	0.02,
	0.95,
	0.05,
	0.4,
	1.24,
	0.0,
	0.0,
	0.4,
	0.07,
	0.7,
	0.35,
	0.8,
	0.98,
	0.36,
	0.12,
	-0.72,
	-0.1,
	0.74,
	0.2,
	1.5,
	0.95,
	0.24,
	0.26,
	0.42,
	0.02,
	0.8,
	0.12,
	1.2,
	1.3,
	0.0,
	0.0,
	0.42,
	0.08,
	0.6,
	0.0,
	2.5,
]
const BLINK: float = 0.13

var _radii: Vector3 = Vector3.ONE
var _duck: bool = false
var _eyes: Array[Node3D] = []
var _pupils: Array[Node3D] = []
var _brows: Array[Node3D] = []
var _lids: Array[Node3D] = []
var _unders: Array[Node3D] = []
var _cheeks: Array[Node3D] = []
var _drops: Array[Node3D] = []
var _mouths: Dictionary[int, Node3D] = {}
var _beak: Node3D
var _mood: Mood = Mood.HAPPY
var _time: float = 0.0
var _blink: float = 2.0
## The look of now, moving toward LOOKS of the mood.
var _now: PackedFloat32Array = LOOKS.slice(0, LOOK_SIZE)
## Where the pupils are and where they go, -1..1; they jump and rest like real eyes.
var _colors: PackedColorArray = PackedColorArray()
var _gaze: Vector2 = Vector2.ZERO
var _aim: Vector2 = Vector2.ZERO
var _rest: float = 0.0
## A new mouth pops out and settles.
var _pop: float = 1.0
var _sweat: float = 0.0


func build(radii: Vector3, duck: bool, skin: Color, hair: Color = DARK) -> void:
	_radii = radii
	_duck = duck
	_colors = [skin, hair]
	_time = randf() * 10.0
	for side: float in [-1.0, 1.0]:
		_build_eye(side, skin, hair)
		_build_cheek(side, skin)
		_build_drop(side)
	if duck:
		_build_beak()
	else:
		_build_mouths()
	_show_mouth()


func set_mood(mood: Mood) -> void:
	if mood == _mood:
		return
	# Every change of heart is seen through a blink.
	_blink = minf(_blink, 0.0) if mood != Mood.PANIC else _blink
	_mood = mood
	_pop = 0.0
	_show_mouth()


func mood() -> Mood:
	return _mood


## Blinks, looks around and moves everything toward the current mood. look: where the eyes go,
## -1..1 to each side and up; Vector2.INF lets them wander.
func animate(delta: float, look: Vector2 = Vector2.INF) -> void:
	_time += delta
	_blink -= delta
	if _blink < -BLINK:
		# Now and then twice in a row.
		_blink = 0.12 if fmod(_time * 3.1, 1.0) > 0.8 else 1.4 + fmod(_time * 7.3, 2.6)
	var pace: float = minf(delta * 15.0, 1.0)
	for index: int in _now.size():
		_now[index] = lerpf(_now[index], LOOKS[int(_mood) * LOOK_SIZE + index], pace)
	_move_gaze(delta, look)
	var shut: float = 0.0
	if _blink < 0.0 and _mood != Mood.PANIC and _mood != Mood.HOLD:
		shut = sin(clampf(-_blink / BLINK, 0.0, 1.0) * PI)
	var lid: float = maxf(_now[1], shut)
	for index: int in 2:
		var side: float = -1.0 if index == 0 else 1.0
		_eyes[index].scale = Vector3(minf(_now[0], 1.18), _now[0] * (1.0 - shut * 0.12), 1.0)
		_pupils[index].position = _pupil_at(side)
		_pupils[index].scale = Vector3(_now[5], _now[5], 1.0)
		_lids[index].visible = lid > 0.04
		if lid > 0.04:
			_lids[index].rotation = Vector3(lerpf(1.35, -0.8, lid), 0.0, _now[3] * -side * 0.45)
		_unders[index].visible = _now[2] > 0.04
		if _now[2] > 0.04:
			_unders[index].rotation.x = -lerpf(1.35, -0.3, _now[2])
		_brows[index].position.y = _brow_height() + _now[4] - shut * 0.02
		_brows[index].rotation.z = _now[3] * -side
		_cheeks[index].visible = _now[7] > 0.05
		if _now[7] > 0.05:
			_cheeks[index].scale = Vector3.ONE * _now[7]
	_animate_mouth(delta)
	_animate_sweat(delta)


func _animate_mouth(delta: float) -> void:
	_pop = minf(_pop + delta * 5.0, 1.0)
	if _beak != null:
		var talk: float = sin(_time * 31.0) * 0.18 if _mood in [Mood.COLD, Mood.ANGRY] else 0.0
		_beak.rotation.x = (_now[6] + absf(talk)) * 0.62
		return
	var mouth: Node3D = _mouths.get(_mood, _mouths[Mood.HAPPY])
	var size: float = 1.0 + sin(_pop * PI) * 0.35 - (1.0 - _pop) * 0.5
	var chew: float = 1.0
	if _mood == Mood.COLD or _mood == Mood.STRAIN:
		chew += sin(_time * (38.0 if _mood == Mood.COLD else 17.0)) * 0.13
	elif _mood == Mood.PANIC or _mood == Mood.CHEER:
		chew += sin(_time * 13.0) * 0.1
	mouth.scale = Vector3(size, size * chew, 1.0)


## Drops fly off the forehead of somebody who works or panics.
func _animate_sweat(delta: float) -> void:
	var works: bool = _mood == Mood.STRAIN or _mood == Mood.PANIC
	_sweat = move_toward(_sweat, 1.0 if works else 0.0, delta * (2.5 if works else 1.2))
	for index: int in _drops.size():
		var side: float = -1.0 if index == 0 else 1.0
		var part: float = fmod(_time * 1.5 + float(index) * 0.5, 1.0)
		var drop: Node3D = _drops[index]
		drop.visible = _sweat > 0.4 and part < 0.8
		if not drop.visible:
			continue
		drop.position = Vector3(
			side * _radii.x * (0.92 + part * 0.55),
			_radii.y * (0.55 + sin(part * PI) * 0.3 - part * 0.55),
			-_radii.z * 0.42
		)
		drop.rotation.z = side * lerpf(-0.9, -2.6, part)
		drop.scale = Vector3.ONE * sin(clampf(part / 0.8, 0.0, 1.0) * PI)


func _move_gaze(delta: float, look: Vector2) -> void:
	if look.is_finite():
		_aim = look.limit_length(1.0)
		_rest = 0.4
	else:
		_rest -= delta
		if _rest <= 0.0:
			_rest = 0.5 + fmod(_time * 5.7, 1.7)
			_aim = Vector2(sin(_time * 12.9), sin(_time * 78.2) * 0.5) * 0.85
	_gaze = _gaze.lerp(_aim, minf(delta * 22.0, 1.0))


## The pupil slides on the ball of the eye.
func _pupil_at(side: float) -> Vector3:
	var room: float = _radii.x * 0.12
	var at: Vector2 = _gaze * room
	if _mood == Mood.DIZZY:
		at = Vector2.from_angle(_time * 9.0 * side) * room
	elif _mood == Mood.PANIC:
		at += Vector2(sin(_time * 41.0), cos(_time * 37.0)) * 0.012
	return Vector3(at.x, at.y, at.length_squared() * 1.6)


func _brow_height() -> float:
	return _radii.y * 0.62


## Z of the face surface at a point.
func _surface(x: float, y: float) -> float:
	var rest: float = 1.0 - pow(x / _radii.x, 2.0) - pow(y / _radii.y, 2.0)
	return -_radii.z * sqrt(maxf(rest, 0.02))


## One piece of the face. Every face of the same head shares its mesh.
func _part(part: String, build: Callable) -> MeshInstance3D:
	return MeshKit.kept(["face", part, _radii, _duck, _colors], build, false)


func _build_eye(side: float, skin: Color, hair: Color) -> void:
	var at: Vector2 = Vector2(side * _radii.x * 0.38, _radii.y * 0.18)
	var eye: Node3D = Node3D.new()
	eye.position = Vector3(at.x, at.y, _surface(at.x, at.y) + 0.035)
	add_child(eye)
	var size: float = _radii.x * 0.3
	var white: Callable = func(tool: SurfaceTool) -> void:
		var shine: Color = MeshKit.glossy(Color("fffdf6"), 0.8)
		MeshKit.blob(tool, Vector3.ZERO, Vector3(size, size * 1.14, 0.095), shine, Basis(), 18, 12)
	eye.add_child(_part("white", white))
	var pupil: Node3D = Node3D.new()
	var dark: Callable = func(tool: SurfaceTool) -> void:
		var spots: Array[Array] = [
			[Vector3(0.0, 0.0, -0.075), Vector3(size * 0.6, size * 0.68, 0.034), DARK, 14],
			[
				Vector3(size * 0.2, size * 0.27, -0.1),
				Vector3(size * 0.2, size * 0.2, 0.02),
				Color.WHITE,
				8
			],
			[
				Vector3(-size * 0.2, -size * 0.24, -0.099),
				Vector3(size * 0.1, size * 0.1, 0.018),
				Color("d9e6ff"),
				6
			],
		]
		for spot: Array in spots:
			var center: Vector3 = spot[0]
			var radii: Vector3 = spot[1]
			var color: Color = spot[2]
			var sides: int = spot[3]
			MeshKit.blob(tool, center, radii, MeshKit.glossy(color, 0.9), Basis(), sides, 6)
	pupil.add_child(_part("dark", dark))
	eye.add_child(pupil)
	_lids.append(_lid(eye, size, skin.darkened(0.1), 1.0))
	_unders.append(_lid(eye, size, skin.darkened(0.03), -1.0))
	var brow: Node3D = Node3D.new()
	brow.position = Vector3(at.x, _brow_height(), _surface(at.x, _brow_height()) - 0.055)
	var line: Callable = func(tool: SurfaceTool) -> void:
		var ink: Color = hair.darkened(0.35)
		for part: int in 3:
			# Thick at the nose, thin outside, a little arch.
			var x: float = float(part - 1) * size * 0.56
			MeshKit.blob(
				tool,
				Vector3(side * x, -absf(float(part - 1)) * 0.012, 0.0),
				Vector3(size * 0.5, 0.05 - 0.009 * float(part), 0.042),
				ink,
				Basis(Vector3.BACK, side * -0.12 * float(part - 1)),
				10,
				6
			)
	brow.add_child(_part("line %d" % side, line))
	add_child(brow)
	_eyes.append(eye)
	_pupils.append(pupil)
	_brows.append(brow)


## Half a shell that turns over the eye from above (way 1) or below (way -1).
func _lid(eye: Node3D, size: float, color: Color, way: float) -> Node3D:
	var lid: Node3D = Node3D.new()
	var shell: Callable = func(tool: SurfaceTool) -> void:
		var radii: Vector3 = Vector3(size * 1.1, size * 1.25, 0.158)
		var sides: int = 14
		var rings: int = 6
		for ring: int in rings:
			for side: int in sides:
				var points: Array[Vector3] = []
				for corner: Vector2i in [
					Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)
				]:
					# From the top of the eye forward to its middle.
					var down: float = PI * 0.5 * float(ring + corner.y) / float(rings)
					var around: float = PI * float(side + corner.x) / float(sides)
					var unit: Vector3 = Vector3(
						cos(around), cos(down) * sin(around) * way, -sin(down) * sin(around)
					)
					points.append(unit * radii)
				var out: Vector3 = (points[0] + points[2]) * Vector3(1.0, 1.0, 3.0)
				MeshKit.quad(tool, points[0], points[1], points[2], points[3], color, out)
	lid.add_child(_part("shell %d %s" % [way, color], shell))
	eye.add_child(lid)
	return lid


func _build_cheek(side: float, skin: Color) -> void:
	var at: Vector2 = Vector2(side * _radii.x * 0.62, -_radii.y * 0.26)
	var cheek: Node3D = Node3D.new()
	cheek.position = Vector3(at.x, at.y, _surface(at.x, at.y) + 0.012)
	cheek.rotation.y = side * -0.72
	var flush: Callable = func(tool: SurfaceTool) -> void:
		var color: Color = skin.lerp(FLUSH, 0.42 if not _duck else 0.3)
		MeshKit.blob(tool, Vector3.ZERO, Vector3(0.085, 0.058, 0.03), color, Basis(), 12, 8)
	cheek.add_child(_part("cheek", flush))
	add_child(cheek)
	_cheeks.append(cheek)


func _build_drop(_side: float) -> void:
	var drop: Node3D = Node3D.new()
	var bead: Callable = func(tool: SurfaceTool) -> void:
		(
			CrewBody
			. lathe(
				tool,
				Vector3.ZERO,
				[
					Vector2(-0.05, 0.004),
					Vector2(-0.035, 0.03),
					Vector2(-0.005, 0.038),
					Vector2(0.035, 0.022),
					Vector2(0.08, 0.003),
				],
				[MeshKit.glossy(SWEAT, 0.95)],
				1.0,
				Basis.IDENTITY,
				8
			)
		)
	drop.add_child(_part("drop", bead))
	drop.visible = false
	add_child(drop)
	_drops.append(drop)


func _build_beak() -> void:
	var front: Vector3 = Vector3(0.0, -_radii.y * 0.26, -_radii.z * 0.92)
	var gloss: Color = MeshKit.glossy(BEAK, 0.5)
	var upper: Callable = func(tool: SurfaceTool) -> void:
		MeshKit.blob(
			tool,
			front + Vector3(0.0, 0.03, -0.16),
			Vector3(0.25, 0.07, 0.27),
			gloss,
			Basis(Vector3.RIGHT, 0.12),
			18,
			10
		)
		for side: float in [-1.0, 1.0]:
			MeshKit.blob(
				tool, front + Vector3(side * 0.06, 0.09, -0.2), Vector3(0.018, 0.014, 0.03), DARK
			)
	add_child(_part("upper", upper))
	_beak = Node3D.new()
	_beak.position = front + Vector3(0.0, -0.02, 0.05)
	var lower: Callable = func(tool: SurfaceTool) -> void:
		MeshKit.blob(
			tool,
			Vector3(0.0, -0.02, -0.17),
			Vector3(0.19, 0.045, 0.21),
			BEAK.darkened(0.2),
			Basis(),
			16,
			8
		)
		MeshKit.blob(tool, Vector3(0.0, 0.012, -0.19), Vector3(0.12, 0.025, 0.14), TONGUE)
	_beak.add_child(_part("lower", lower))
	add_child(_beak)


func _build_mouths() -> void:
	var smile: Callable = func(tool: SurfaceTool) -> void: _line_mouth(tool, 0.17, 0.085, 0.03)
	_add_mouth(Mood.HAPPY, smile)
	var grit: Callable = func(tool: SurfaceTool) -> void: _teeth(tool, Vector2(0.165, 0.07), 0.0)
	_add_mouth(Mood.STRAIN, grit)
	var snarl: Callable = func(tool: SurfaceTool) -> void:
		_teeth(tool, Vector2(0.19, 0.075), -0.075)
	_add_mouth(Mood.ANGRY, snarl)
	var chatter: Callable = func(tool: SurfaceTool) -> void:
		_teeth(tool, Vector2(0.115, 0.055), -0.03)
	_add_mouth(Mood.COLD, chatter)
	var cheer: Callable = func(tool: SurfaceTool) -> void: _grin(tool, Vector2(0.215, 0.215))
	_add_mouth(Mood.CHEER, cheer)
	var scream: Callable = func(tool: SurfaceTool) -> void:
		_round_mouth(tool, Vector2(0.14, 0.185), 0.0, LIP, 0.012, -0.03)
		_round_mouth(tool, Vector2(0.115, 0.155), 0.0, LIP.darkened(0.45), 0.017, -0.03)
		_round_mouth(tool, Vector2(0.08, 0.07), 0.0, TONGUE, 0.022, -0.105)
		_round_mouth(tool, Vector2(0.075, 0.026), 0.0, Color.WHITE, 0.024, 0.098)
	_add_mouth(Mood.PANIC, scream)
	var wavy: Callable = func(tool: SurfaceTool) -> void: _line_mouth(tool, 0.16, -0.07, 0.03)
	_add_mouth(Mood.DIZZY, wavy)
	var small: Callable = func(tool: SurfaceTool) -> void:
		_round_mouth(tool, Vector2(0.07, 0.08), 0.0, LIP, 0.012)
		_round_mouth(tool, Vector2(0.05, 0.058), 0.0, LIP.darkened(0.45), 0.018)
	_add_mouth(Mood.OOPS, small)
	var yawn: Callable = func(tool: SurfaceTool) -> void: _line_mouth(tool, 0.1, 0.012, 0.028)
	_add_mouth(Mood.SLEEPY, yawn)
	# A breath held: lips pressed together between two full cheeks.
	var shut: Callable = func(tool: SurfaceTool) -> void:
		_round_mouth(tool, Vector2(0.062, 0.04), 0.0, LIP, 0.016)
		_line_mouth(tool, 0.05, 0.03, 0.013)
	_add_mouth(Mood.HOLD, shut)


## The mesh hangs under a node in the middle of the mouth, so it can grow in place.
func _add_mouth(key: Mood, build: Callable) -> void:
	var middle: Vector3 = Vector3(0.0, -_radii.y * 0.42, 0.0)
	var node: Node3D = Node3D.new()
	node.position = middle
	var mesh: MeshInstance3D = _part("mouth %d" % key, build)
	mesh.position = -middle
	node.add_child(mesh)
	node.visible = false
	add_child(node)
	_mouths[key] = node


func _show_mouth() -> void:
	for key: int in _mouths:
		_mouths[key].visible = key == _mood


## Two rows of clenched teeth in a dark mouth. bend drops the corners (below 0) or lifts them.
func _teeth(tool: SurfaceTool, half: Vector2, bend: float) -> void:
	var base: float = -_radii.y * 0.42
	var steps: int = 6
	for layer: int in 2:
		var size: Vector2 = half if layer == 0 else half - Vector2(0.022, 0.02)
		var lift: float = 0.014 if layer == 0 else 0.022
		for step: int in steps:
			var gap: float = 0.0 if layer == 0 else 0.04
			var ends: Vector2 = Vector2(
				lerpf(-1.0, 1.0, (float(step) + gap) / float(steps)),
				lerpf(-1.0, 1.0, (float(step) + 1.0 - gap) / float(steps))
			)
			for row: int in 1 if layer == 0 else 2:
				var top: float = size.y if row == 0 else -0.004
				var low: float = -size.y if layer == 0 or row == 1 else 0.004
				var points: Array[Vector3] = []
				for corner: Vector2 in [
					Vector2(ends.x, top),
					Vector2(ends.y, top),
					Vector2(ends.y, low),
					Vector2(ends.x, low)
				]:
					var x: float = corner.x * size.x
					var round_off: float = 1.0 - 0.45 * pow(absf(corner.x), 4.0)
					var y: float = base + corner.y * round_off + bend * corner.x * corner.x
					points.append(Vector3(x, y, _surface(x, y) - lift))
				var color: Color = DARK if layer == 0 else Color("fffaf0")
				MeshKit.quad(
					tool, points[0], points[1], points[2], points[3], color, Vector3.FORWARD
				)


## A wide laughing mouth: flat on top with teeth, round below with the tongue.
func _grin(tool: SurfaceTool, half: Vector2) -> void:
	var base: float = -_radii.y * 0.42 + half.y * 0.38
	var steps: int = 12
	# Outline, mouth, teeth, tongue: depth of the bowl, share of the width, lift, top.
	var layers: Array[Vector4] = [
		Vector4(1.0, 1.0, 0.012, 0.0),
		Vector4(0.84, 0.88, 0.017, -0.014),
		Vector4(0.26, 0.82, 0.023, -0.014),
		Vector4(0.8, 0.5, 0.022, -0.115),
	]
	var colors: PackedColorArray = [LIP, LIP.darkened(0.45), Color("fffaf0"), TONGUE]
	for index: int in layers.size():
		var layer: Vector4 = layers[index]
		for step: int in steps:
			var points: Array[Vector3] = []
			for corner: Vector2i in [
				Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)
			]:
				var t: float = lerpf(-1.0, 1.0, float(step + corner.x) / float(steps))
				var x: float = t * half.x * layer.y
				var bowl: float = half.y * layer.x * sqrt(maxf(1.0 - t * t, 0.0))
				var top: float = base + 0.03 * t * t + layer.w
				if index == 3:
					top = base + layer.w + 0.035 * sqrt(maxf(1.0 - t * t, 0.0))
					bowl = maxf(half.y * 0.84 * sqrt(maxf(1.0 - t * t * 0.3, 0.0)) + layer.w, 0.0)
				var y: float = top if corner.y == 0 else top - bowl
				points.append(Vector3(x, y, _surface(x, y) - layer.z))
			MeshKit.quad(
				tool, points[0], points[1], points[2], points[3], colors[index], Vector3.FORWARD
			)


## A curved line across the face. curve lifts the corners (smile) or drops them.
func _line_mouth(tool: SurfaceTool, half: float, curve: float, thick: float) -> void:
	var steps: int = 10
	var base: float = -_radii.y * 0.46
	for step: int in steps:
		var points: Array[Vector3] = []
		for corner: int in 2:
			var t: float = lerpf(-1.0, 1.0, float(step + corner) / float(steps))
			var width: float = thick * (1.0 - 0.45 * t * t)
			var y: float = base + curve * t * t
			for edge: float in [width, -width]:
				points.append(Vector3(t * half, y + edge, _surface(t * half, y + edge) - 0.016))
		MeshKit.quad(tool, points[0], points[1], points[3], points[2], DARK, Vector3.FORWARD)


## A filled ellipse on the face.
func _round_mouth(
	tool: SurfaceTool, half: Vector2, x: float, color: Color, lift: float, y: float = 0.0
) -> void:
	var center: Vector2 = Vector2(x, -_radii.y * 0.42 + y)
	var sides: int = 16
	var middle: Vector3 = Vector3(center.x, center.y, _surface(center.x, center.y) - lift)
	for side: int in sides:
		var rim: Array[Vector3] = []
		for corner: int in 2:
			var angle: float = TAU * float(side + corner) / float(sides)
			var point: Vector2 = center + Vector2(cos(angle), sin(angle)) * half
			rim.append(Vector3(point.x, point.y, _surface(point.x, point.y) - lift))
		MeshKit.tri(tool, middle, rim[0], rim[1], color, Vector3.FORWARD)
