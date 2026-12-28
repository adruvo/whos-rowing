class_name GooseActor
extends TroubleActor
## Lady Gertrude (TroubleGoose): pearls, a bonnet and no manners. Her shadow circles over a bench,
## she lands on it, takes the oar and stares down whoever called her last. She leaves as she was
## treated: head over heels, fast asleep on a crate, or with a captain's hat and somebody's cargo.

const WHITE: Color = Color("fbfaf3")
const ORANGE: Color = Color("f39a2c")
const LILAC: Color = Color("b78ad8")
const RADII: Vector3 = Vector3(0.24, 0.225, 0.235)
const SIZE: float = 1.25
const NECK_AT: Vector3 = Vector3(0.0, 0.62, -0.2)
const PROUD: Vector3 = Vector3(0.0, 1.2, -0.3)
const HISSING: Vector3 = Vector3(0.0, 0.92, -0.72)
const BITE_SECONDS: float = 0.34
const LANDS: float = 3.1
const FEATHERS: int = 9
## How long a hatching lady stays, before she takes her leave (s).
const HATCHED: float = 8.4

var _lady: Puppet
var _neck: LimbRig
var _hats: Array[Node3D] = []
var _chick: Node3D
var _nest: Node3D
var _feathers: Array[Node3D] = []
var _shed: float = -1.0
var _shed_at: Vector3 = Vector3.ZERO
var _from: Vector3 = Vector3.ZERO
var _bite: float = 0.0
var _bite_at: Vector3 = Vector3.ZERO
var _crate: CrateModel
var _bench: Vector3 = Vector3.ZERO


func spot() -> Vector3:
	return _lady.global_position + Vector3.UP * 1.2


func look() -> Vector3:
	return -_lady.head.global_basis.z.normalized()


func _build() -> void:
	_lady = Puppet.new()
	add_child(_lady)
	_lady.setup("goose", _trunk, _skull, PROUD, RADII, WHITE, Color("8b8578"), true)
	_lady.scale = Vector3.ONE * SIZE
	for side: float in [-1.0, 1.0]:
		var parts: Array[MeshInstance3D] = []
		for part: int in 3:
			parts.append(MeshKit.kept(["goose wing", part, side], _wing.bind(part)))
		_lady.add_rig(side, Vector3(0.24, 0.52, -0.02), Vector2(0.36, 0.34), parts)
	_neck = LimbRig.new()
	_lady.body.add_child(_neck)
	var bones: Array[MeshInstance3D] = []
	for part: int in 3:
		bones.append(MeshKit.kept(["goose neck", part], _neck_bone.bind(part)))
	_neck.setup(NECK_AT, Vector2(0.34, 0.32), bones)
	_hats = [
		_lady.wear(_lady.head, "goose bonnet", _bonnet),
		_lady.wear(_lady.head, "goose colander", _colander),
		_lady.wear(_lady.head, "goose captain", _captain),
	]
	_hats[2].scale = Vector3.ONE * 0.6
	_chick = _lady.wear(_lady.body, "gosling", _gosling)
	_nest = MeshKit.kept(["goose nest"], _twigs)
	add_child(_nest)
	_nest.visible = false
	for index: int in FEATHERS:
		var feather: MeshInstance3D = MeshKit.kept(["goose feather"], _feather, false)
		add_child(feather)
		feather.visible = false
		_feathers.append(feather)


func dress() -> void:
	_hats[0].visible = now.mood in [TroubleRecord.Mood.FIRST, TroubleRecord.Mood.PLEASED]
	_hats[1].visible = now.mood == TroubleRecord.Mood.BEATEN
	_hats[2].visible = now.mood == TroubleRecord.Mood.WON
	_chick.visible = now.mood == TroubleRecord.Mood.PLEASED


func hear(beat: Trouble.Beat, who: int, by: int, _at: Vector2) -> void:
	match beat:
		Trouble.Beat.HURT, Trouble.Beat.SLIP:
			_bite = BITE_SECONDS
			_bite_at = stage.head_of(who)
			sounded.emit(&"goose_hiss", 0.1)
			_shed_feathers()
		Trouble.Beat.HIT:
			if by >= 0:
				sounded.emit(&"goose_what", 0.08)
				_lady.kick(-0.25)
		Trouble.Beat.MOVES:
			_from = _lady.position
			_shed_feathers()
			sounded.emit(&"goose_honk", 0.08)


func _play(delta: float) -> void:
	_bite = maxf(_bite - delta, 0.0)
	_bench = on_deck(now.place, 0.3)
	match now.phase:
		TroubleRecord.Phase.COMING:
			_circle()
		TroubleRecord.Phase.HERE:
			_row(delta)
		TroubleRecord.Phase.BEATEN:
			_tumble(delta)
		TroubleRecord.Phase.PLEASED:
			_hatch(delta)
		TroubleRecord.Phase.WON:
			_steal(delta)
	_lady.animate(delta)
	_neck.solve(_lady.head.position + Vector3(0.0, -0.14, 0.06), Vector3(0.0, -0.2, -1.0))
	_drift_feathers(delta)


## Round and round over the bench she has picked, lower and lower.
func _circle() -> void:
	var part: float = clampf(age / LANDS, 0.0, 1.0)
	var turn: float = age * 2.9
	var wide: float = lerpf(3.4, 0.2, smoothstep(0.45, 1.0, part))
	var around: Vector3 = Vector3(cos(turn), 0.0, sin(turn)) * wide
	_lady.position = _bench + around + Vector3.UP * lerpf(4.6, 0.7, smoothstep(0.3, 1.0, part))
	_lady.rotation.y = -turn + PI
	_lady.mood = FaceModel.Mood.HAPPY if part < 0.7 else FaceModel.Mood.ANGRY
	_lady.look_at_point(_bench + Vector3.UP)
	_lady.lean = Vector2(0.4, 0.45)
	_lady.head_at = HISSING
	_flap(10.0, 0.75)
	if cue(&"honk", 0.25):
		sounded.emit(&"goose_honk", 0.05)
	if cue(&"again", 1.8):
		sounded.emit(&"goose_honk", 0.12)


func _row(delta: float) -> void:
	if cue(&"land", 0.0):
		_lady.kick(0.9)
		sounded.emit(&"goose_land", 0.05)
		_shed_feathers()
	var is_far: bool = _lady.position.distance_to(_bench) > 0.8
	_lady.position = _lady.position.lerp(_bench, minf(delta * (7.0 if is_far else 25.0), 1.0))
	_lady.rotation.y = lerp_angle(_lady.rotation.y, facing(now.way), minf(delta * 14.0, 1.0))
	_lady.lean = Vector2.ZERO
	var ahead: Vector3 = Vector3(sin(now.way), 0.0, -cos(now.way))
	_lady.look_at_point(_bench + stage.boat_root.global_basis * ahead * 3.0 + Vector3.UP * 1.0)
	_lady.mood = FaceModel.Mood.ANGRY
	_lady.head_at = PROUD.lerp(HISSING, 0.35 + 0.2 * sin(_time * 3.1))
	if _bite > 0.0:
		var into: Vector3 = _lady.body.global_transform.affine_inverse() * _bite_at
		var lunge: float = sin(_bite / BITE_SECONDS * PI)
		_lady.head_at = PROUD.lerp(into.limit_length(1.7), lunge)
		_lady.look_at_point(_bite_at)
		_flap(24.0, 0.8)
		return
	# One wing for the oar, the other one is for show.
	var seat: int = now.who
	var hand: int = 0 if _lady.body.to_local(stage.boat.handle_position(seat)).x < 0.0 else 1
	_lady.reach(hand, stage.boat.handle_position(seat))
	var fan: float = 0.55 + 0.12 * sin(_time * 5.0)
	_lady.hands[1 - hand] = Vector3((-1.0 if hand == 1 else 1.0) * 0.62, fan, 0.05)
	if fmod(_time, 3.7) < delta:
		sounded.emit(&"goose_mutter", 0.12)


func _flap(speed: float, high: float) -> void:
	var beat: float = sin(_time * speed)
	for index: int in 2:
		var side: float = -1.0 if index == 0 else 1.0
		_lady.hands[index] = Vector3(side * 0.82, 0.55 + high * 0.6 * beat, 0.05)


## Taken from behind: over the rail, over herself, and off with what is left of her dignity.
func _tumble(delta: float) -> void:
	if cue(&"thrown", 0.0):
		_from = _lady.position
		_lady.kick(-0.7)
		sounded.emit(&"goose_scream", 0.05)
		_shed_feathers()
	outlasts = 1.5
	var side: float = 1.0 if now.place.x >= 0.0 else -1.0
	var out: Vector3 = stage.boat_root.global_basis * Vector3(side, 0.0, 0.35)
	_lady.mood = FaceModel.Mood.DIZZY if age < 1.3 else FaceModel.Mood.ANGRY
	if age < 0.9:
		_lady.position = flight(_from, out * 4.6 + Vector3.UP * 7.4, age)
		_lady.body.rotation = Vector3(age * 8.5, 0.0, side * age * 2.0)
		_lady.head_at = PROUD
		_flap(31.0, 1.0)
		return
	if cue(&"caught", 0.9):
		_from = _lady.position
		sounded.emit(&"goose_honk", 0.1)
	_fly_away(delta, out, age - 0.9)


## Up and away, beating hard, with a last look back.
func _fly_away(_delta: float, out: Vector3, time: float) -> void:
	_lady.position = _from + out * 6.5 * time + Vector3.UP * (1.1 * time + 1.3 * time * time)
	_lady.rotation.y = lerp_angle(_lady.rotation.y, atan2(-out.x, -out.z), 0.12)
	_lady.lean = Vector2(0.55, 0.0)
	_lady.head_at = HISSING
	_lady.look_at_point(stage.middle())
	_flap(14.0, 1.0)


## She has a crate, a nest and no further interest in rowing.
func _hatch(delta: float) -> void:
	var lift: float = CrateModel.SIZE
	if now.goods >= 0 and now.goods < stage.picture.crate_level.size():
		lift *= 1.0 + float(stage.picture.crate_level[now.goods])
	var top: Vector3 = on_deck(now.place, lift)
	outlasts = 2.0
	if age > HATCHED:
		if cue(&"thanks", HATCHED):
			_from = _lady.position
			_nest.visible = false
			_chick.visible = true
			sounded.emit(&"goose_happy", 0.05)
		_lady.mood = FaceModel.Mood.CHEER
		_fly_away(delta, stage.boat_root.global_basis * Vector3(1.0, 0.0, -0.4), age - HATCHED)
		return
	if cue(&"nest", 0.0):
		_nest.visible = true
		sounded.emit(&"goose_happy", 0.05)
	_nest.position = top
	_nest.rotation.y = stage.boat_root.rotation.y
	_lady.position = _lady.position.lerp(top + Vector3.UP * 0.06, minf(delta * 9.0, 1.0))
	if cue(&"settle", 0.5):
		_lady.kick(0.7)
	_lady.lean = Vector2.ZERO
	_lady.rest_hands()
	_lady.head_at = PROUD + Vector3(0.0, -0.14, 0.05)
	var is_sleepy: bool = age > 3.0 and fmod(age, 3.0) < 1.9
	_lady.mood = FaceModel.Mood.SLEEPY if is_sleepy else FaceModel.Mood.HAPPY
	_lady.look_at_point(Vector3.INF if is_sleepy else top)


## Off with the lightest crate. She drops it far ahead: it was not worth it.
func _steal(delta: float) -> void:
	if cue(&"off", 0.0):
		_from = _lady.position
		_crate = make_crate(now.goods)
		sounded.emit(&"goose_happy", 0.08)
		_shed_feathers()
	outlasts = 2.0
	var ahead: Vector3 = stage.boat_root.global_basis * Vector3(0.0, 0.0, -1.0)
	_lady.mood = FaceModel.Mood.CHEER
	_fly_away(delta, ahead, age * 1.15)
	if _crate == null:
		return
	var hang: Vector3 = _lady.position + Vector3(0.0, -0.72, 0.0)
	var part: float = minf(age * 3.0, 1.0)
	if age < 2.6:
		_crate.position = stage.middle().lerp(hang, part) if part < 1.0 else hang
		_crate.rotation = Vector3(0.12 * sin(_time * 6.0), _lady.rotation.y, 0.1 * sin(_time * 5.0))
	else:
		_crate.position.y -= delta * 9.0
		_crate.rotation.x += delta * 3.0


func _shed_feathers() -> void:
	_shed = 0.0
	_shed_at = _lady.position + Vector3.UP * 0.8


func _drift_feathers(delta: float) -> void:
	if _shed < 0.0:
		return
	_shed += delta
	for index: int in _feathers.size():
		var feather: Node3D = _feathers[index]
		var turn: float = float(index) * 2.4
		var life: float = _shed / (1.5 + 0.12 * float(index))
		feather.visible = life < 1.0
		var out: float = 1.5 * (1.0 - exp(-3.0 * _shed)) * (0.5 + 0.06 * float(index))
		feather.position = _shed_at + Vector3(cos(turn) * out, 0.0, sin(turn) * out)
		feather.position.y += 0.75 * sin(minf(_shed * 3.0, 1.0) * PI * 0.5) - 0.8 * _shed
		feather.rotation = Vector3(sin(_shed * 5.0 + turn), turn + _shed, cos(_shed * 4.0))
		feather.scale = Vector3.ONE * minf((1.0 - life) * 5.0, 1.0) if life < 1.0 else Vector3.ZERO


static func _trunk(tool: SurfaceTool) -> void:
	MeshKit.blob(tool, Vector3(0.0, 0.42, 0.06), Vector3(0.33, 0.33, 0.44), WHITE, Basis(), 20, 13)
	MeshKit.blob(tool, Vector3(0.0, 0.5, -0.2), Vector3(0.23, 0.26, 0.2), WHITE, Basis(), 15, 10)
	for feather: int in 3:
		var side: float = float(feather - 1)
		MeshKit.blob(
			tool,
			Vector3(side * 0.12, 0.62, 0.5),
			Vector3(0.09, 0.06, 0.2),
			WHITE.darkened(0.05),
			Basis.from_euler(Vector3(-0.6, side * 0.4, 0.0)),
			10,
			7
		)
	for side: float in [-1.0, 1.0]:
		MeshKit.prism(tool, Vector3(side * 0.14, 0.0, 0.02), 0.035, 0.035, 0.2, 7, ORANGE)
		for toe: int in 3:
			MeshKit.blob(
				tool,
				Vector3(side * 0.14 + 0.06 * float(toe - 1), 0.015, -0.1),
				Vector3(0.035, 0.022, 0.11),
				ORANGE,
				Basis(Vector3.UP, -0.35 * float(toe - 1)),
				8,
				5
			)


static func _skull(tool: SurfaceTool) -> void:
	MeshKit.blob(tool, Vector3.ZERO, RADII, WHITE, Basis(), 20, 14)
	MeshKit.blob(tool, Vector3(0.0, -0.13, 0.08), Vector3(0.13, 0.12, 0.13), WHITE, Basis(), 12, 8)


## Two bones and a string of pearls.
static func _neck_bone(tool: SurfaceTool, part: int) -> void:
	if part == 2:
		MeshKit.blob(tool, Vector3.ZERO, Vector3.ONE * 0.1, WHITE, Basis(), 11, 8)
		for pearl: int in 11:
			var turn: float = TAU * float(pearl) / 11.0
			MeshKit.blob(
				tool,
				Vector3(cos(turn) * 0.125, 0.1, sin(turn) * 0.125),
				Vector3.ONE * 0.036,
				MeshKit.glossy(Color("f7e3ea"), 0.95),
				Basis(),
				8,
				6
			)
		return
	var bone: float = 0.34 if part == 0 else 0.32
	var thick: float = 0.135 if part == 0 else 0.11
	MeshKit.blob(
		tool,
		Vector3(0.0, -bone * 0.5, 0.0),
		Vector3(thick, bone * 0.5 + 0.09, thick),
		WHITE,
		Basis(),
		13,
		9
	)


static func _wing(tool: SurfaceTool, part: int) -> void:
	if part == 0:
		MeshKit.blob(
			tool, Vector3(0.0, -0.18, 0.03), Vector3(0.07, 0.25, 0.17), WHITE, Basis(), 12, 8
		)
	elif part == 1:
		for feather: int in 3:
			MeshKit.blob(
				tool,
				Vector3(0.0, -0.19 - 0.03 * float(feather), 0.03 + 0.08 * float(feather)),
				Vector3(0.045, 0.24, 0.08),
				WHITE.darkened(0.04 * float(feather)),
				Basis(Vector3.RIGHT, 0.16 * float(feather)),
				10,
				7
			)
	else:
		for finger: int in 3:
			MeshKit.blob(
				tool,
				Vector3(0.0, -0.09, 0.07 * float(finger - 1)),
				Vector3(0.03, 0.15, 0.045),
				Color("cfd3d2"),
				Basis(Vector3.RIGHT, 0.3 * float(finger - 1)),
				8,
				6
			)


static func _bonnet(tool: SurfaceTool) -> void:
	MeshKit.blob(
		tool, Vector3(0.0, 0.08, 0.05), Vector3(0.265, 0.235, 0.25), LILAC, Basis(), 18, 11
	)
	var frill: Color = Color("fff4e4")
	for step: int in 11:
		var turn: float = lerpf(-0.35, PI + 0.35, float(step) / 10.0)
		MeshKit.blob(
			tool,
			Vector3(cos(turn) * 0.27, 0.05 + sin(turn) * 0.25, -0.1),
			Vector3.ONE * 0.05,
			frill,
			Basis(),
			8,
			6
		)
	for petal: int in 5:
		var turn: float = TAU * float(petal) / 5.0
		MeshKit.blob(
			tool,
			Vector3(0.2 + cos(turn) * 0.05, 0.24 + sin(turn) * 0.05, -0.08),
			Vector3(0.038, 0.038, 0.025),
			Color("ff7f8a"),
			Basis(),
			8,
			5
		)
	MeshKit.blob(tool, Vector3(0.2, 0.24, -0.105), Vector3.ONE * 0.026, Color("ffd84a"))


## Whoever threw her should know that she has learned something.
static func _colander(tool: SurfaceTool) -> void:
	var steel: Color = MeshKit.glossy(Color("b9c4cf"), 0.9)
	(
		CrewBody
		. lathe(
			tool,
			Vector3(0.0, 0.07, 0.0),
			[
				Vector2(0.0, 0.31),
				Vector2(0.025, 0.32),
				Vector2(0.03, 0.27),
				Vector2(0.12, 0.25),
				Vector2(0.2, 0.17),
				Vector2(0.235, 0.02),
			],
			[steel],
			1.0,
			Basis.IDENTITY,
			20
		)
	)
	for row: int in 2:
		for hole: int in 9:
			var turn: float = TAU * (float(hole) + 0.5 * float(row)) / 9.0
			var out: float = 0.262 if row == 0 else 0.215
			MeshKit.blob(
				tool,
				Vector3(cos(turn) * out, 0.155 + 0.07 * float(row), sin(turn) * out),
				Vector3.ONE * 0.02,
				Color("3b4250"),
				Basis(),
				6,
				4
			)
	for side: float in [-1.0, 1.0]:
		MeshKit.box(tool, Vector3(side * 0.35, 0.085, 0.0), Vector3(0.1, 0.03, 0.14), steel)


static func _captain(tool: SurfaceTool) -> void:
	HatModel.add(tool, "captain", Vector3(0.0, 0.3, 0.0))


static func _gosling(tool: SurfaceTool) -> void:
	var yellow: Color = Color("ffd95e")
	var at: Vector3 = Vector3(0.0, 0.82, 0.16)
	MeshKit.blob(tool, at, Vector3(0.12, 0.11, 0.15), yellow, Basis(), 12, 8)
	MeshKit.blob(tool, at + Vector3(0.0, 0.15, -0.09), Vector3.ONE * 0.095, yellow, Basis(), 12, 8)
	MeshKit.blob(
		tool, at + Vector3(0.0, 0.135, -0.2), Vector3(0.035, 0.02, 0.05), ORANGE, Basis(), 8, 5
	)
	for side: float in [-1.0, 1.0]:
		MeshKit.blob(
			tool,
			at + Vector3(side * 0.045, 0.18, -0.165),
			Vector3.ONE * 0.02,
			Color("2a2226"),
			Basis(),
			6,
			5
		)


static func _twigs(tool: SurfaceTool) -> void:
	for twig: int in 22:
		var turn: float = TAU * float(twig) / 22.0
		var tint: Color = Color("a97a45").darkened(0.3 * RiverScenery.hash_of(twig * 5))
		MeshKit.prism_along(
			tool,
			Vector3(cos(turn) * 0.38, 0.05 + 0.05 * float(twig % 3), sin(turn) * 0.38),
			Basis(Vector3.UP, -turn) * Basis(Vector3.RIGHT, 1.35 + 0.25 * float(twig % 2)),
			Vector2(0.03, 0.02),
			0.36,
			tint
		)


static func _feather(tool: SurfaceTool) -> void:
	MeshKit.blob(tool, Vector3.ZERO, Vector3(0.05, 0.012, 0.15), WHITE, Basis(), 8, 5)
