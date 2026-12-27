class_name BeaverActor
extends TroubleActor
## Nibble & Sons, carpentry (TroubleBeavers): the father with the mustache and the pencil, and two
## sons. They swim across, hop aboard and gnaw. A honk makes statues of them, who are thrown out in
## a high arc, wave their fists and swim home. When they win, their work floats away: a lodge.

const FUR: Color = Color("7a4e30")
const BELLY: Color = Color("c99a68")
const HELMET: Color = Color("ffc21f")
const RADII: Vector3 = Vector3(0.31, 0.28, 0.29)
const SIZE: float = 1.55
const HOP: float = 0.45
const FLIGHT: float = 1.0
## How they sit in the water.
const AFLOAT: float = -0.66
## The rail: the sons stand on it, where everybody sees them.
const RAIL: Vector2 = Vector2(1.3, 0.42)
const LODGE_SECONDS: float = 7.0

var _crew: Array[Puppet] = []
var _tails: Array[Node3D] = []
var _hats: Array[Array] = []
## Per beaver seconds since it hopped aboard or was thrown out, below 0 before.
var _aboard: PackedFloat32Array = [-1.0, -1.0, -1.0]
var _out: PackedFloat32Array = [-1.0, -1.0, -1.0]
var _from: PackedVector3Array = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
var _speeds: PackedVector3Array = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
var _lodge: Node3D
var _smoke: Array[Node3D] = []
var _gnaw: float = 0.0
var _slap: float = 0.0
var _raft: Vector2 = Vector2.ZERO


func spot() -> Vector3:
	return place(1.0)


func bodies() -> PackedVector3Array:
	var all: PackedVector3Array = PackedVector3Array()
	for one: Puppet in _crew:
		if one != null:
			all.append(one.to_global(Vector3(0.0, 0.8, 0.0)))
			all.append(one.to_global(Vector3(0.0, 0.3, 0.0)))
	return all


## One of the family without a tail.
static func figure(parent: Node3D, is_father: bool) -> Puppet:
	var made: Puppet = Puppet.new()
	parent.add_child(made)
	var trunk: Callable = _trunk.bind(is_father)
	var skull: Callable = _skull.bind(is_father)
	made.setup("beaver%s" % is_father, trunk, skull, Vector3(0.0, 0.78, -0.03), RADII, FUR, FUR)
	for side: float in [-1.0, 1.0]:
		made.add_arm(
			side, Vector3(0.24, 0.5, -0.06), Vector2(0.2, 0.2), 0.075, [FUR, FUR.darkened(0.35)]
		)
	made.scale = Vector3.ONE * (SIZE if is_father else SIZE * 0.82)
	return made


func _build() -> void:
	for index: int in 3:
		if now.count & (1 << index) == 0:
			_crew.append(null)
			_tails.append(null)
			_hats.append([])
			continue
		var is_father: bool = index == 0
		var one: Puppet = BeaverActor.figure(self, is_father)
		var tail: Node3D = Node3D.new()
		tail.position = Vector3(0.0, 0.14, 0.24)
		one.body.add_child(tail)
		one.wear(tail, "beaver tail", _tail)
		_crew.append(one)
		_tails.append(tail)
		var muffs: Node3D = one.wear(one.head, "beaver muffs", _muffs)
		var gold: Node3D = one.wear(one.head, "beaver gold", _helmet.bind(Color("ffe27a"), 0.9))
		var plain: Node3D = one.wear(one.head, "beaver helmet", _helmet.bind(HELMET, 0.55))
		var bib: Node3D = one.wear(one.body, "beaver bib", _bib)
		# Pushed back: the river is seen from above, and their eyes are half the joke.
		gold.rotation.x = 0.42
		plain.rotation.x = 0.42
		_hats.append([muffs, gold, plain, bib])


func dress() -> void:
	for hats: Array in _hats:
		for index: int in hats.size():
			var part: Node3D = hats[index]
			match index:
				0:
					part.visible = roundi(now.way) == TroubleBeavers.Ears.MUFFED
				1:
					part.visible = now.mood == TroubleRecord.Mood.WON
				2:
					part.visible = now.mood != TroubleRecord.Mood.WON
				3:
					part.visible = now.mood == TroubleRecord.Mood.PLEASED


func hear(beat: Trouble.Beat, who: int, by: int, _at: Vector2) -> void:
	match beat:
		Trouble.Beat.SLIP:
			_slap = 0.35
		Trouble.Beat.HIT:
			if who >= 0 and who < _crew.size() and by >= 0:
				_throw(who, stage.player(by))


func _play(delta: float) -> void:
	_slap = maxf(_slap - delta, 0.0)
	_gnaw += delta
	for hats: Array in _hats:
		if not hats.is_empty():
			var muffs: Node3D = hats[0]
			muffs.visible = roundi(now.way) == TroubleBeavers.Ears.MUFFED
	for index: int in _crew.size():
		var one: Puppet = _crew[index]
		if one == null:
			continue
		var is_here: bool = now.count & (1 << index) != 0
		if _out[index] >= 0.0:
			_fly(index, one, delta)
		elif now.phase == TroubleRecord.Phase.COMING:
			_swim(index, one)
		elif now.phase == TroubleRecord.Phase.HERE and is_here:
			_work(index, one, delta)
		elif now.phase == TroubleRecord.Phase.HERE:
			_throw(index, null)
		else:
			_leave(index, one, delta)
		one.animate(delta)
	if _lodge != null:
		_float_lodge(delta)


## Three heads with yellow teeth, one behind the other, and a wake.
func _swim(index: int, one: Puppet) -> void:
	var behind: Vector2 = Vector2(now.side() * 0.95 * float(index), -0.35 * float(index % 2))
	one.position = on_water(now.place + behind, AFLOAT + 0.05 * sin(_time * 6.0 + float(index)))
	var way: Vector3 = stage.boat_root.global_position - one.position
	one.rotation.y = atan2(-way.x, -way.z)
	one.mood = FaceModel.Mood.STRAIN if index > 0 else FaceModel.Mood.HAPPY
	one.look_at_point(stage.middle())
	var beat: float = sin(_time * 9.0 + float(index))
	one.hands[0] = Vector3(-0.3, 0.55 + 0.1 * beat, -0.42)
	one.hands[1] = Vector3(0.3, 0.55 - 0.1 * beat, -0.42)
	if fmod(_time + 0.21 * float(index), 0.62) < 0.02:
		splashed.emit(one.position + Vector3(0.0, -AFLOAT, 0.3), 0.35)


func _work(index: int, one: Puppet, delta: float) -> void:
	if _aboard[index] < 0.0:
		_aboard[index] = -0.001 - 0.13 * float(index)
		_from[index] = one.position
	_aboard[index] += delta
	var at: Vector2 = TroubleBeavers.spot(now, index)
	var goal: Vector3 = _perch(index)
	var part: float = clampf(_aboard[index] / HOP, 0.0, 1.0)
	if _aboard[index] < 0.0:
		return
	if cue("hop%d" % index, 0.13 * float(index)):
		splashed.emit(_from[index] + Vector3.UP * 0.5, 0.7)
		sounded.emit(&"beaver_hop", 0.1)
	one.position = _from[index].lerp(goal, part) if part < 1.0 else one.position.lerp(goal, 0.3)
	one.position.y = lerpf(_from[index].y, goal.y, part) + sin(part * PI) * 1.1
	if part >= 1.0 and cue("land%d" % index, 0.0):
		one.kick(0.6)
		sounded.emit(&"place", 0.2)
	var to: Vector2 = now.place - at
	if to.length() < 0.15:
		to = Vector2(0.0, -1.0)
	var ears: int = roundi(now.way)
	if ears != TroubleBeavers.Ears.SHUT:
		one.rotation.y = lerp_angle(one.rotation.y, facing(atan2(to.x, to.y)), 0.25)
	one.is_stiff = ears == TroubleBeavers.Ears.SHUT
	if ears == TroubleBeavers.Ears.SHUT:
		_freeze(one)
		return
	_saw(index, one, ears == TroubleBeavers.Ears.MUFFED)


## On top of the pile, or on the rail beside it: nobody sees a beaver behind a crate.
func _perch(index: int) -> Vector3:
	if index == 2 or now.goods < 0:
		var side: Vector2 = Vector2(0.62 * (2.0 * float(index) - 1.0) if index < 2 else 0.0, 0.0)
		return on_deck(now.place + side, stage.pile(now.place + side))
	var rail: float = RAIL.x * (-1.0 if index == 0 else 1.0)
	return on_deck(Vector2(rail, TroubleBeavers.spot(now, index).y), RAIL.y)


## Paws on the ears, eyes wide open, not a hair moves.
func _freeze(one: Puppet) -> void:
	one.mood = FaceModel.Mood.PANIC
	one.lean = Vector2(-0.18, 0.0)
	# Caught: they turn around to whoever honked, and to the stern.
	one.rotation.y = lerp_angle(one.rotation.y, stage.boat_root.rotation.y + PI, 0.35)
	for index: int in 2:
		var side: float = -1.0 if index == 0 else 1.0
		one.hands[index] = Vector3(side * 0.34, 0.92, -0.04)


## Teeth like a sewing machine. The father stops now and then to look at the work.
func _saw(index: int, one: Puppet, is_deaf: bool) -> void:
	var turn: float = fmod(_time * 0.55 + float(index) * 0.37, 1.0)
	var is_resting: bool = turn > 0.8
	var bite: float = sin(_time * 30.0 + float(index))
	one.lean = Vector2(0.1 if is_resting else 0.62 + 0.09 * bite, 0.0)
	var grin: FaceModel.Mood = FaceModel.Mood.CHEER if is_deaf else FaceModel.Mood.HAPPY
	one.mood = grin if is_resting else FaceModel.Mood.STRAIN
	one.look_at_point(stage.head_of(index) if is_resting else place(0.35))
	one.hands[0] = Vector3(-0.2, 0.42, -0.5)
	one.hands[1] = Vector3(0.2, 0.42 + (0.32 if is_resting else 0.0), -0.5)
	var up: float = 0.9 if _slap > 0.0 else 0.25 + 0.1 * sin(_time * 5.0 + float(index))
	_tails[index].rotation.x = up
	if not is_resting and _gnaw > 0.17:
		_gnaw = 0.0
		var teeth: Vector3 = one.head.to_global(Vector3(0.0, -0.18, -0.36))
		chipped.emit(teeth, 0.28)
		sounded.emit(&"gnaw", 0.16)


## Through the air over the nearest rail, paws rowing.
func _throw(index: int, by: CharacterModel) -> void:
	if _crew[index] == null or _out[index] >= 0.0:
		return
	_out[index] = 0.0
	var one: Puppet = _crew[index]
	_from[index] = one.position
	var local: Vector3 = stage.boat_root.to_local(one.position)
	var side: float = signf(local.x) if absf(local.x) > 0.1 else now.side()
	var way: Vector3 = stage.boat_root.global_basis * Vector3(side * 5.2, 0.0, 1.8)
	_speeds[index] = way + Vector3.UP * 6.2
	one.kick(-0.5)
	if by != null:
		by.gaze(one.position, 1.2)
	sounded.emit(&"beaver_yelp", 0.12)


func _fly(index: int, one: Puppet, delta: float) -> void:
	var before: float = _out[index]
	_out[index] += delta
	var time: float = _out[index]
	one.is_stiff = false
	if time < FLIGHT:
		one.position = flight(_from[index], _speeds[index], time)
		one.body.rotation = Vector3(time * 7.0, 0.0, time * 3.0)
		one.mood = FaceModel.Mood.PANIC
		one.hands[0] = Vector3(-0.5, 0.8 + 0.15 * sin(_time * 30.0), 0.0)
		one.hands[1] = Vector3(0.5, 0.8 - 0.15 * sin(_time * 30.0), 0.0)
		return
	var at: Vector2 = Vector2(one.position.x, -one.position.z)
	if before < FLIGHT:
		splashed.emit(on_water(at), 1.3)
		sounded.emit(&"splash_mid", 0.12)
		one.lean = Vector2.ZERO
	# It comes up again, shakes a fist and swims home.
	at += Vector2(now.side() * 0.9, 0.6) * delta
	one.position = on_water(at, lerpf(-1.3, AFLOAT, clampf((time - FLIGHT) * 2.5, 0.0, 1.0)))
	one.mood = FaceModel.Mood.ANGRY
	one.look_at_point(stage.middle())
	var way: Vector3 = stage.boat_root.global_position - one.position
	one.rotation.y = lerp_angle(one.rotation.y, atan2(-way.x, -way.z), 0.2)
	one.hands[1] = Vector3(0.28, 1.05 + 0.12 * sin(_time * 17.0), -0.12)
	outlasts = 3.0


## It is over: whoever is still aboard goes the way it ended.
func _leave(index: int, one: Puppet, delta: float) -> void:
	one.is_stiff = false
	if now.phase == TroubleRecord.Phase.BEATEN:
		_throw(index, null)
		_fly(index, one, delta)
		return
	var has_won: bool = now.phase == TroubleRecord.Phase.WON
	if cue("jump%d" % index, 0.12 * float(index)):
		_from[index] = one.position
		_speeds[index] = stage.boat_root.global_basis * Vector3(now.side() * 4.4, 0.0, 0.6)
		_speeds[index] += Vector3.UP * 5.0
		if index == 0:
			sounded.emit(&"beaver_cheer", 0.05)
	var time: float = age - 0.12 * float(index)
	if time < 0.0:
		return
	one.mood = FaceModel.Mood.CHEER
	one.look_at_point(stage.middle())
	one.lean = Vector2.ZERO
	outlasts = LODGE_SECONDS if has_won else 3.0
	if time < 0.85:
		one.position = flight(_from[index], _speeds[index], time)
		one.hands[0] = Vector3(-0.42, 1.0, 0.0)
		one.hands[1] = Vector3(0.42, 1.0, 0.0)
		return
	var at: Vector2 = Vector2(one.position.x, -one.position.z)
	if cue("dive%d" % index, 0.0):
		splashed.emit(on_water(at), 1.1)
		sounded.emit(&"splash_mid", 0.15)
		if has_won and index == 0:
			_launch_lodge(at)
	if has_won and _lodge != null:
		# At home on the roof, with a wave.
		var seat: Vector3 = Vector3(-0.75 + 0.75 * float(index), 0.72, 0.62)
		one.position = one.position.lerp(_lodge.to_global(seat), minf(delta * 6.0, 1.0))
		one.rotation.y = PI
		one.hands[1] = Vector3(0.36, 1.0 + 0.1 * sin(_time * 11.0 + float(index)), 0.0)
		return
	one.position = on_water(at + Vector2(now.side() * 0.8, 0.5) * delta, AFLOAT)
	one.hands[1] = Vector3(0.3, 1.0 + 0.1 * sin(_time * 10.0), -0.1)


func _launch_lodge(at: Vector2) -> void:
	_lodge = Node3D.new()
	add_child(_lodge)
	_lodge.add_child(MeshKit.kept(["lodge"], _house))
	for puff: int in 5:
		var node: MeshInstance3D = MeshKit.kept(
			["lodge smoke"],
			func(tool: SurfaceTool) -> void:
				MeshKit.blob(tool, Vector3.ZERO, Vector3.ONE * 0.2, Color("e9e4dc"), Basis(), 9, 6),
			false
		)
		_lodge.add_child(node)
		_smoke.append(node)
	_raft = at
	chipped.emit(on_water(at, 0.6), 1.2)


func _float_lodge(delta: float) -> void:
	var half: float = stage.river.half_width_at(_raft.y) - 2.4
	var middle: float = stage.river.center_at(_raft.y)
	_raft.y += stage.river.current_at(_raft.y) * 0.8 * delta
	_raft.x = lerpf(_raft.x, middle + now.side() * half, minf(delta * 0.6, 1.0))
	_lodge.position = on_water(_raft, lerpf(-1.2, -0.12, smoothstep(0.8, 1.7, age)))
	_lodge.rotation = Vector3(0.03 * sin(_time * 1.9), 0.25 * now.side(), 0.04 * sin(_time * 1.4))
	for index: int in _smoke.size():
		var part: float = fmod(_time * 0.45 + float(index) * 0.2, 1.0)
		_smoke[index].position = Vector3(0.42 + 0.35 * part, 1.5 + 1.5 * part, 0.1 * part)
		_smoke[index].scale = Vector3.ONE * (0.4 + 1.1 * part) * minf((1.0 - part) * 4.0, 1.0)


static func _trunk(tool: SurfaceTool, is_father: bool) -> void:
	var rows: PackedVector2Array = [
		Vector2(0.0, 0.16),
		Vector2(0.04, 0.27),
		Vector2(0.2, 0.33),
		Vector2(0.38, 0.29),
		Vector2(0.56, 0.2),
		Vector2(0.68, 0.12),
	]
	CrewBody.lathe(tool, Vector3.ZERO, rows, [FUR], 0.9, Basis.IDENTITY, 18)
	MeshKit.blob(tool, Vector3(0.0, 0.28, -0.13), Vector3(0.22, 0.26, 0.19), BELLY, Basis(), 14, 9)
	# Dungarees of the firm: a belt with a hammer in it, a strap over one shoulder.
	var cloth: Color = Color("3f6ea8") if is_father else Color("4f86bd")
	CrewBody.lathe(
		tool,
		Vector3(0.0, 0.1, 0.0),
		[Vector2(0.0, 0.325), Vector2(0.05, 0.35), Vector2(0.12, 0.345), Vector2(0.14, 0.32)],
		[cloth],
		0.92,
		Basis.IDENTITY,
		18
	)
	MeshKit.box(tool, Vector3(0.0, 0.33, -0.3), Vector3(0.2, 0.2, 0.05), cloth)
	for side: float in [-1.0, 1.0]:
		MeshKit.blob(
			tool,
			Vector3(side * 0.15, 0.03, -0.18),
			Vector3(0.11, 0.055, 0.19),
			Color("3d2a22"),
			Basis(),
			10,
			6
		)
		MeshKit.blob(tool, Vector3(side * 0.075, 0.4, -0.325), Vector3.ONE * 0.026, HELMET)
	MeshKit.prism(tool, Vector3(0.31, 0.02, -0.12), 0.022, 0.022, 0.26, 7, Color("d9a566"))
	MeshKit.box(tool, Vector3(0.31, 0.29, -0.12), Vector3(0.07, 0.07, 0.16), Color("8a93a0"))


## The face looks along -Z, eyes and mouth come from FaceModel.
static func _skull(tool: SurfaceTool, is_father: bool) -> void:
	MeshKit.blob(tool, Vector3.ZERO, RADII, FUR, Basis(), 20, 14)
	for side: float in [-1.0, 1.0]:
		MeshKit.blob(
			tool,
			Vector3(side * 0.16, -0.12, -0.17),
			Vector3(0.13, 0.11, 0.12),
			BELLY,
			Basis(),
			12,
			8
		)
		MeshKit.blob(
			tool, Vector3(side * 0.26, 0.17, 0.03), Vector3(0.08, 0.08, 0.05), FUR.darkened(0.15)
		)
		MeshKit.blob(
			tool, Vector3(side * 0.265, 0.17, -0.005), Vector3(0.05, 0.05, 0.035), Color("e0a08c")
		)
		# Two teeth, the pride of the family.
		MeshKit.box(
			tool,
			Vector3(side * 0.046, -0.2, -0.3),
			Vector3(0.082, 0.16, 0.04),
			MeshKit.glossy(Color("ffe9a6"), 0.6)
		)
	var nose: Color = MeshKit.glossy(Color("2a2024"), 0.8)
	MeshKit.blob(
		tool, Vector3(0.0, -0.045, -0.31), Vector3(0.075, 0.05, 0.05), nose, Basis(), 12, 8
	)
	if not is_father:
		return
	for side: float in [-1.0, 1.0]:
		MeshKit.blob(
			tool,
			Vector3(side * 0.11, -0.1, -0.31),
			Vector3(0.12, 0.042, 0.04),
			Color("e6ded2"),
			Basis(Vector3.BACK, side * -0.35),
			11,
			7
		)
	# The pencil behind the ear.
	var tilt: Basis = Basis.from_euler(Vector3(1.35, 0.0, 0.1))
	MeshKit.prism_along(
		tool, Vector3(0.3, 0.13, -0.16), tilt, Vector2(0.018, 0.018), 0.3, Color("e8542f")
	)


static func _tail(tool: SurfaceTool) -> void:
	var dark: Color = Color("4a332a")
	MeshKit.blob(tool, Vector3(0.0, 0.0, 0.32), Vector3(0.19, 0.045, 0.34), dark, Basis(), 14, 8)
	for line: int in 4:
		MeshKit.box(
			tool,
			Vector3(0.0, 0.043, 0.12 + 0.13 * float(line)),
			Vector3(0.24, 0.012, 0.02),
			dark.lightened(0.16)
		)


static func _helmet(tool: SurfaceTool, color: Color, shine: float) -> void:
	var paint: Color = MeshKit.glossy(color, shine)
	(
		CrewBody
		. lathe(
			tool,
			Vector3(0.0, 0.11, 0.0),
			[
				Vector2(0.0, 0.36),
				Vector2(0.03, 0.365),
				Vector2(0.045, 0.31),
				Vector2(0.13, 0.28),
				Vector2(0.21, 0.18),
				Vector2(0.24, 0.02),
			],
			[paint],
			1.05,
			Basis.IDENTITY,
			20
		)
	)
	MeshKit.box(tool, Vector3(0.0, 0.3, 0.0), Vector3(0.07, 0.1, 0.42), paint.darkened(0.08))


static func _muffs(tool: SurfaceTool) -> void:
	var red: Color = Color("d8413a")
	for side: float in [-1.0, 1.0]:
		MeshKit.blob(tool, Vector3(side * 0.33, 0.06, 0.0), Vector3(0.09, 0.16, 0.16), red)
		MeshKit.blob(
			tool, Vector3(side * 0.39, 0.06, 0.0), Vector3(0.05, 0.1, 0.1), red.darkened(0.3)
		)
	for step: int in 8:
		var turn: float = PI * (float(step) + 0.5) / 8.0
		MeshKit.blob(
			tool,
			Vector3(cos(turn) * 0.34, 0.08 + sin(turn) * 0.3, 0.02),
			Vector3(0.07, 0.035, 0.035),
			Color("3b4250"),
			Basis(Vector3.BACK, turn + PI * 0.5),
			8,
			5
		)


## They come back for more, with a napkin.
static func _bib(tool: SurfaceTool) -> void:
	var cloth: Color = Color("fbf4e6")
	MeshKit.blob(tool, Vector3(0.0, 0.5, -0.22), Vector3(0.2, 0.17, 0.06), cloth, Basis(), 12, 7)
	for spot: int in 3:
		MeshKit.blob(
			tool,
			Vector3(-0.09 + 0.09 * float(spot), 0.47 + 0.05 * float(spot % 2), -0.275),
			Vector3(0.025, 0.025, 0.01),
			Color("d8413a"),
			Basis(),
			7,
			4
		)


## A crate is a lot of wood for people who know how.
static func _house(tool: SurfaceTool) -> void:
	for stick: int in 26:
		var turn: float = TAU * float(stick) / 13.0
		var high: float = 0.1 if stick < 13 else 0.45
		var out: float = 1.05 if stick < 13 else 0.7
		var way: Basis = Basis(Vector3.UP, -turn + 0.6) * Basis(Vector3.BACK, 1.25)
		var bark: Color = Color("8b6240").darkened(0.25 * RiverScenery.hash_of(stick * 11))
		MeshKit.prism_along(
			tool,
			Vector3(cos(turn) * out, high, sin(turn) * out),
			way,
			Vector2(0.09, 0.06),
			1.15,
			bark
		)
	MeshKit.blob(tool, Vector3(0.0, 0.2, 0.0), Vector3(1.05, 0.72, 1.0), Color("6a4a33"))
	# A door, a window with a light, a chimney.
	MeshKit.blob(tool, Vector3(0.0, 0.3, 0.92), Vector3(0.24, 0.34, 0.12), Color("c8503c"))
	MeshKit.box(tool, Vector3(-0.52, 0.48, 0.72), Vector3(0.26, 0.24, 0.1), Color("ffdf94"))
	MeshKit.box(tool, Vector3(-0.52, 0.48, 0.775), Vector3(0.04, 0.26, 0.03), Color("5a3a26"))
	MeshKit.prism(tool, Vector3(0.42, 0.7, 0.0), 0.15, 0.13, 0.6, 10, Color("a9544a"))
	MeshKit.prism(tool, Vector3(0.42, 1.27, 0.0), 0.18, 0.18, 0.08, 10, Color("8f8478"))
	for plank: int in 3:
		MeshKit.box(
			tool,
			Vector3(-0.55 + 0.55 * float(plank), 0.03, 0.95),
			Vector3(0.5, 0.08, 0.3),
			Color("d9b27c")
		)
