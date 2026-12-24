class_name KrakenActor
extends TroubleActor
## Auntie (TroubleKraken): the water boils, one very large eye comes up and has a look, then an arm
## takes hold of an oar as if it was a spoon. With another arm she drinks tea. She is ticklish,
## always hungry, and she has very good manners after a meal.

const RISE: float = 1.3
const ARM_AT: float = 2.9
const PIECES: int = 13
const CURLS: int = 5
const TEA_PIECES: int = 7
const LOW: float = -2.4
const CHEW: float = 1.95
const SIZE: float = 1.25
## Off the bow (boat axes, on the side of the oar): there the crew has her before them, and whoever
## looks over their shoulders sees her eye.
const BEFORE: Vector2 = Vector2(4.1, 5.4)

var _root: Node3D
var _eye: Node3D
var _iris: Node3D
var _lids: Array[Node3D] = []
var _lips: Node3D
var _mouth: Node3D
var _arm: Array[Node3D] = []
var _tea_arm: Array[Node3D] = []
var _cup: Node3D
var _pick: Node3D
var _napkin: Node3D
var _crate: CrateModel
var _up: float = 0.0
var _reach: float = 0.0
var _laugh: float = 0.0
var _blink: float = 1.0
var _gaze: Vector2 = Vector2.ZERO
var _lid: float = 0.4
var _tip: Vector3 = Vector3.ZERO


func spot() -> Vector3:
	return _root.global_position + Vector3.UP * 1.4


func _build() -> void:
	_root = Node3D.new()
	add_child(_root)
	_root.scale = Vector3.ONE * SIZE
	_root.add_child(MeshKit.kept(["auntie head"], KrakenKit.head))
	_eye = Node3D.new()
	_eye.position = Vector3(0.0, 0.62, -0.78)
	_root.add_child(_eye)
	_eye.add_child(MeshKit.kept(["auntie white"], KrakenKit.white, false))
	_iris = MeshKit.kept(["auntie iris"], KrakenKit.iris, false)
	_eye.add_child(_iris)
	for way: float in [1.0, -1.0]:
		var lid: Node3D = MeshKit.kept(["auntie lid", way], KrakenKit.lid.bind(way), false)
		_eye.add_child(lid)
		_lids.append(lid)
	_lips = MeshKit.kept(["auntie lips"], KrakenKit.lips, false)
	_mouth = MeshKit.kept(["auntie mouth"], KrakenKit.open_mouth, false)
	for part: Node3D in [_lips, _mouth]:
		_root.add_child(part)
		part.position = Vector3(0.0, -0.28, -0.98)
	var hat: Node3D = MeshKit.kept(["auntie hat"], KrakenKit.hat)
	_root.add_child(hat)
	hat.position = Vector3(0.12, 1.72, 0.3)
	hat.rotation = Vector3(-0.12, 0.0, -0.16)
	for index: int in PIECES + TEA_PIECES:
		var node: Node3D = MeshKit.kept(["auntie arm"], KrakenKit.piece)
		add_child(node)
		if index < PIECES:
			_arm.append(node)
		else:
			_tea_arm.append(node)
	_cup = MeshKit.kept(["auntie cup"], KrakenKit.cup)
	add_child(_cup)
	_pick = MeshKit.kept(["auntie pick"], KrakenKit.toothpick)
	add_child(_pick)
	_napkin = MeshKit.kept(["auntie napkin"], KrakenKit.napkin)
	_root.add_child(_napkin)


func dress() -> void:
	_napkin.visible = now.mood == TroubleRecord.Mood.PLEASED
	_pick.visible = now.mood == TroubleRecord.Mood.WON


func hear(beat: Trouble.Beat, _who: int, by: int, _at: Vector2) -> void:
	if beat == Trouble.Beat.HIT and by >= 0:
		_laugh = 0.9
		sounded.emit(&"auntie_giggle", 0.06)
	elif beat == Trouble.Beat.HELP:
		sounded.emit(&"auntie_burp", 0.03)
		splashed.emit(_root.global_position + Vector3.UP * 0.2, 1.4)


func _play(delta: float) -> void:
	_laugh = maxf(_laugh - delta, 0.0)
	var side: float = 1.0 if now.place.x >= 0.0 else -1.0
	var at: Vector2 = BEFORE * Vector2(side, 1.0)
	var high: float = 0.0
	match now.phase:
		TroubleRecord.Phase.COMING:
			high = _show_up()
		TroubleRecord.Phase.HERE:
			high = 1.0
			_reach = move_toward(_reach, 1.0, delta * 3.0)
		_:
			high = _go_down()
	_up = lerpf(_up, high, minf(delta * 3.4, 1.0))
	var base: Vector3 = stage.boat_root.to_global(Vector3(at.x, 0.0, -at.y))
	var half: float = stage.river.half_width_at(-base.z) - 1.9
	var middle: float = stage.river.center_at(-base.z)
	base.x = clampf(base.x, middle - half, middle + half)
	base.y = on_water(Vector2(base.x, -base.z)).y
	var bob: float = 0.0 if Juice.reduced_motion else 0.08 * sin(_time * 1.6)
	_root.position = base + Vector3.UP * (lerpf(LOW, 0.12, _up) + bob)
	var shake: float = 0.07 * sin(_time * 34.0) * minf(_laugh * 2.0, 1.0)
	var to: Vector3 = stage.middle() - _root.position
	_root.rotation = Vector3(0.12, atan2(-to.x, -to.z), shake)
	_look(delta)
	_grip(side)
	_drink_tea(side)


## Bubbles, then the eye for a look around, then everything.
func _show_up() -> float:
	if fmod(age, 0.42) < 0.02 and age < 3.6:
		var turn: float = age * 7.0
		splashed.emit(_root.position + Vector3(cos(turn), -_root.position.y, sin(turn)), 0.4)
		sounded.emit(&"glug", 0.3)
	if cue(&"rise", 0.2):
		sounded.emit(&"auntie_hum", 0.03)
	if age < RISE:
		return 0.42 * smoothstep(0.3, RISE, age)
	return 0.42 if age < ARM_AT - 0.6 else 1.0


## _lid: 0 wide open, 1 shut.
func _look(delta: float) -> void:
	_blink -= delta
	if _blink < -0.16:
		_blink = 1.8 + fmod(_time * 3.7, 2.2)
	var goal: float = 0.22
	var rower: CharacterModel = stage.rower(now.who)
	var target: Vector3 = rower.crown() if rower != null else stage.middle()
	match now.phase:
		TroubleRecord.Phase.COMING:
			goal = 0.36 + 0.1 * sin(_time * 1.3)
			target = stage.middle()
		TroubleRecord.Phase.HERE:
			# The closer she is to losing it, the more she has to look.
			goal = lerpf(0.42, 0.05, now.progress)
			if fmod(_time, 4.0) > 3.0:
				target = _cup.global_position
		TroubleRecord.Phase.BEATEN:
			goal = 0.0
		TroubleRecord.Phase.PLEASED:
			goal = 0.62
	if _laugh > 0.0:
		goal = 0.72
	_lid = lerpf(_lid, goal, minf(delta * 11.0, 1.0))
	var shut: float = _lid
	if _blink < 0.0:
		shut = maxf(shut, sin(clampf(-_blink / 0.16, 0.0, 1.0) * PI))
	_lids[0].rotation.x = lerpf(1.4, -0.35, shut)
	_lids[1].rotation.x = lerpf(-1.4, 0.0, minf(shut * 0.8, 0.8))
	var local: Vector3 = (_eye.global_transform.affine_inverse() * target).normalized()
	_gaze = _gaze.lerp(Vector2(local.x, local.y) * 0.3, minf(delta * 9.0, 1.0))
	var deep: float = 1.0 - pow(_gaze.length() / KrakenKit.EYE, 2.0)
	_iris.position = Vector3(_gaze.x, _gaze.y, -0.42 * sqrt(maxf(deep, 0.1)))
	_iris.rotation = Vector3(-_gaze.y * 1.1, -_gaze.x * 1.1, 0.0) * -1.0
	var is_open: bool = _laugh > 0.0
	if now.phase == TroubleRecord.Phase.PLEASED:
		is_open = age < 0.55 or (age > CHEW and age < CHEW + 0.5)
	elif now.phase == TroubleRecord.Phase.BEATEN:
		is_open = age < 1.0
	_mouth.visible = is_open
	_lips.visible = not is_open
	if now.phase == TroubleRecord.Phase.PLEASED and not is_open and age < CHEW:
		_lips.scale = Vector3(1.0 + 0.25 * sin(_time * 14.0), 1.0 - 0.2 * sin(_time * 14.0), 1.0)
	else:
		_lips.scale = Vector3.ONE


## One arm out of the water, over the shaft and around it.
func _grip(side: float) -> void:
	var handle: Vector3 = stage.boat.handle_position(now.who)
	var blade: Vector3 = stage.boat.blade_position(now.who)
	var hold: Vector3 = handle.lerp(blade, 0.66)
	var root: Vector3 = stage.boat_root.to_global(
		Vector3(now.place.x + side * 1.35, 0.0, -now.place.y - 1.2)
	)
	root.y = on_water(Vector2(root.x, -root.z)).y - 0.7
	var rest: Vector3 = root + Vector3(0.0, 0.4, 0.0)
	var goal: Vector3 = hold
	if now.phase == TroubleRecord.Phase.COMING:
		_reach = smoothstep(ARM_AT, ARM_AT + 0.9, age)
		if cue(&"arm", ARM_AT):
			splashed.emit(root + Vector3.UP * 0.7, 1.3)
			sounded.emit(&"splash_mid", 0.1)
	elif now.phase == TroubleRecord.Phase.PLEASED:
		# The crate goes where crates go.
		goal = _feed()
	elif now.phase > TroubleRecord.Phase.BUSY:
		_reach = maxf(1.0 - age * 1.3, 0.0)
		goal = root + Vector3(0.0, 2.6, 0.0)
	var is_held: bool = now.phase == TroubleRecord.Phase.HERE
	_tip = rest.lerp(goal, _reach)
	var top: Vector3 = root.lerp(_tip, 0.45) + Vector3.UP * (1.9 * _reach + 0.12 * sin(_time * 2.6))
	var straight: int = PIECES - CURLS if is_held else PIECES
	var points: PackedVector3Array = PackedVector3Array()
	for index: int in straight + 1:
		var part: float = float(index) / float(straight)
		points.append(root.lerp(top, part).lerp(top.lerp(_tip, part), part))
	if is_held:
		var shaft: Vector3 = (blade - handle).normalized()
		var out: Vector3 = shaft.cross(Vector3.UP).normalized()
		var up: Vector3 = out.cross(shaft)
		var squeeze: float = 0.26 + 0.03 * sin(_time * 9.0)
		for curl: int in CURLS:
			var turn: float = 1.5 * float(curl + 1)
			var ring: Vector3 = (up * cos(turn) + out * sin(turn)) * squeeze
			points.append(hold + ring + shaft * (0.13 * float(curl) - 0.2))
	_lay(_arm, points, 0.62, 0.25)


## Puts the pieces of an arm between points, thick at the first one.
static func _lay(
	pieces: Array[Node3D], points: PackedVector3Array, thick: float, thin: float
) -> void:
	for index: int in pieces.size():
		var piece: Node3D = pieces[index]
		piece.visible = index + 1 < points.size()
		if not piece.visible:
			continue
		var way: Vector3 = points[index + 1] - points[index]
		var long: float = maxf(way.length(), 0.02)
		var y: Vector3 = way / long
		var x: Vector3 = y.cross(Vector3.BACK if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
		var wide: float = lerpf(thick, thin, float(index) / float(pieces.size()))
		piece.transform = Transform3D(Basis(x * wide, y * long, x.cross(y) * wide), points[index])


## The crate that was thrown, on its way to the mouth, and the arm that brings it.
func _feed() -> Vector3:
	var mouth: Vector3 = _mouth.global_position
	if _crate == null and age < 0.55:
		_crate = make_crate(now.goods)
	if _crate != null:
		var part: float = clampf(age / 0.55, 0.0, 1.0)
		_crate.visible = part < 1.0
		_crate.position = stage.middle().lerp(mouth, part) + Vector3.UP * sin(part * PI) * 1.4
		_crate.scale = Vector3.ONE * (1.0 - 0.5 * part)
	if cue(&"gulp", 0.55):
		sounded.emit(&"auntie_munch", 0.05)
	_reach = maxf(1.0 - maxf(age - 2.6, 0.0), 0.0)
	# She pats her lips.
	return mouth + Vector3(0.0, -0.1 + 0.12 * sin(_time * 7.0), 0.0)


func _drink_tea(side: float) -> void:
	var root: Vector3 = _root.to_global(Vector3(side * 1.55, -0.5, -0.1))
	var sip: float = (
		smoothstep(2.9, 3.3, fmod(_time, 4.0)) * (1.0 - smoothstep(3.8, 4.0, fmod(_time, 4.0)))
	)
	if now.phase != TroubleRecord.Phase.HERE:
		sip = 0.0
	var out: Vector3 = _root.to_global(Vector3(side * 1.75, 1.05 + 0.08 * sin(_time * 1.9), -0.75))
	var hand: Vector3 = out.lerp(_root.to_global(Vector3(side * 0.45, -0.2, -1.35)), sip)
	var top: Vector3 = root.lerp(hand, 0.4) + (_root.global_basis * Vector3(side * 0.7, 0.75, 0.0))
	var points: PackedVector3Array = PackedVector3Array()
	for index: int in TEA_PIECES + 1:
		var part: float = float(index) / float(TEA_PIECES)
		points.append(root.lerp(top, part).lerp(top.lerp(hand, part), part))
	_lay(_tea_arm, points, 0.3, 0.13)
	var has_pick: bool = now.phase == TroubleRecord.Phase.WON or now.mood == TroubleRecord.Mood.WON
	_pick.visible = has_pick
	_cup.visible = not has_pick
	_cup.position = hand + Vector3.UP * 0.02
	_cup.rotation = Vector3(0.0, _root.rotation.y, side * 0.9 * sip)
	_pick.position = hand + Vector3.UP * 0.25
	_pick.rotation = Vector3(0.5, _root.rotation.y, side * (0.5 + 0.3 * sin(_time * 9.0)))


## Down she goes: laughing, fed, or picking her tooth with an oar.
func _go_down() -> float:
	outlasts = 3.5
	match now.phase:
		TroubleRecord.Phase.BEATEN:
			if cue(&"let go", 0.0):
				_laugh = 1.4
				sounded.emit(&"auntie_laugh", 0.03)
				splashed.emit(_tip, 1.0)
			return 1.0 if age < 1.5 else 0.0
		TroubleRecord.Phase.WON:
			if cue(&"snap", 0.0):
				sounded.emit(&"oar_snap", 0.03)
				chipped.emit(_tip, 1.4)
				sounded.emit(&"auntie_hum", 0.05)
			return 1.0 if age < 2.6 else 0.0
	return 1.0 if age < 3.9 else 0.0
