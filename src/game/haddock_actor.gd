class_name HaddockActor
extends TroubleActor
## Finn and Cod Haddock in their tub (TroubleHaddock). Cod rows, Finn fishes for other people's
## crates and has something to say about it. They laugh when it works, they spin like a top when
## they are rammed, and next time they look like it.

const HOOK_FROM: Vector3 = Vector3(0.0, 1.0, -0.35)
const LOOT_AT: Vector3 = Vector3(0.0, 0.62, -0.75)

const SIZE: float = 1.25

var _tub: Node3D
var _finn: Puppet
var _cod: Puppet
var _hook: Node3D
var _claw: Node3D
var _paddles: Array[Node3D] = []
var _loot: CrateModel
var _seat: CrateModel
var _plasters: Array[Node3D] = []
var _hats: Array[Node3D] = []
var _spin: float = 0.0
var _from: Vector3 = Vector3.ZERO
var _hold_at: Vector3 = Vector3.ZERO


func spot() -> Vector3:
	return _tub.global_position + Vector3.UP * 1.2


func bodies() -> PackedVector3Array:
	var all: PackedVector3Array = PackedVector3Array()
	for one: Node3D in [_finn, _cod]:
		all.append(one.to_global(Vector3(0.0, 0.9, 0.0)))
		all.append(one.to_global(Vector3(0.0, 0.3, 0.0)))
	return all


func _build() -> void:
	_tub = Node3D.new()
	add_child(_tub)
	_tub.scale = Vector3.ONE * SIZE
	_tub.add_child(MeshKit.kept(["haddock tub"], HaddockKit.tub))
	_cod = HaddockKit.brother(1)
	_tub.add_child(_cod)
	_cod.position = Vector3(0.0, 0.0, 0.5)
	# He rows as everybody does: backwards, with his face to the ones they rob.
	_cod.rotation.y = PI
	_finn = HaddockKit.brother(0)
	_tub.add_child(_finn)
	_finn.position = Vector3(0.0, 0.0, -0.32)
	_hook = MeshKit.kept(["haddock hook"], HaddockKit.hook)
	add_child(_hook)
	_claw = MeshKit.kept(["haddock claw"], HaddockKit.claw)
	add_child(_claw)
	_claw.scale = Vector3.ONE * SIZE
	for side: float in [-1.0, 1.0]:
		var paddle: Node3D = MeshKit.kept(["haddock paddle"], HaddockKit.paddle)
		_tub.add_child(paddle)
		_paddles.append(paddle)
	for one: Puppet in [_finn, _cod]:
		_plasters.append(one.wear(one.head, "haddock plaster", _plaster))
		var pot: Node3D = one.wear(one.head, "haddock pot", _pot)
		_hats.append(pot)


func dress() -> void:
	for part: Node3D in _plasters:
		part.visible = now.mood == TroubleRecord.Mood.BEATEN
	for part: Node3D in _hats:
		part.visible = now.mood == TroubleRecord.Mood.PLEASED
	var has_seat: bool = now.mood == TroubleRecord.Mood.WON and stage.types.size() > 0
	if has_seat and _seat == null:
		_seat = make_crate(0)
		_seat.reparent(_tub, false)
		_seat.position = Vector3(0.0, -0.05, 0.62)
		_seat.scale = Vector3.ONE * 0.8
		_cod.position.y = 0.42


func hear(beat: Trouble.Beat, _who: int, _by: int, _at: Vector2) -> void:
	if beat == Trouble.Beat.HURT:
		_finn.kick(-0.5)
		_cod.kick(-0.4)
		sounded.emit(&"haddock_laugh", 0.05)


func _play(delta: float) -> void:
	var at: Vector3 = on_water(now.place)
	if now.phase < TroubleRecord.Phase.BEATEN:
		_tub.position = at
		_tub.rotation = Vector3(0.05 * sin(_time * 2.3), -now.way, 0.06 * sin(_time * 1.9))
	match now.phase:
		TroubleRecord.Phase.COMING:
			_chase()
		TroubleRecord.Phase.HERE:
			_fish(delta)
		TroubleRecord.Phase.BUSY:
			_flee(delta)
		TroubleRecord.Phase.BEATEN:
			_whirl(delta, false)
		TroubleRecord.Phase.PLEASED:
			_whirl(delta, true)
		TroubleRecord.Phase.WON:
			_wave_off(delta)
	_finn.animate(delta)
	_cod.animate(delta)
	for index: int in 2:
		var hand: Vector3 = _cod.arms[index].tip.global_position
		_paddles[index].global_position = hand


## speed 0: they drift.
func _row(speed: float) -> void:
	var beat: float = sin(_time * speed)
	var lift: float = cos(_time * speed)
	_cod.lean = Vector2(0.28 * beat, 0.0)
	for index: int in 2:
		var side: float = -1.0 if index == 0 else 1.0
		_cod.hands[index] = Vector3(side * 0.62, 0.52 + 0.1 * lift, -0.18 - 0.3 * beat)
		_paddles[index].rotation = Vector3(0.7 * beat, 0.0, side * (0.75 + 0.2 * lift))
	if speed > 0.0 and fmod(_time * speed, TAU) < 0.25:
		splashed.emit(_tub.to_global(Vector3(1.5, 0.0, 0.2)), 0.3)
		splashed.emit(_tub.to_global(Vector3(-1.5, 0.0, 0.2)), 0.3)


func _chase() -> void:
	if cue(&"horn", 0.1):
		sounded.emit(&"haddock_horn", 0.0)
	_row(9.0)
	_cod.mood = FaceModel.Mood.STRAIN
	_finn.mood = FaceModel.Mood.HAPPY
	_finn.look_at_point(stage.middle())
	_cod.look_at_point(stage.middle())
	# The hook stands over his shoulder.
	_finn.hands[0] = Vector3(-0.2, 0.75, -0.35)
	_finn.hands[1] = Vector3(0.24, 0.95, -0.3)
	_carry_hook(_finn.to_global(Vector3(0.3, 2.1, 0.5)))


func _fish(delta: float) -> void:
	_row(5.0 + 5.0 * now.progress)
	_cod.mood = FaceModel.Mood.STRAIN
	_cod.look_at_point(stage.middle())
	if now.goods < 0 or now.goods >= stage.picture.crate_position.size():
		# Nothing on deck to take: they make faces.
		_finn.mood = FaceModel.Mood.ANGRY
		_finn.look_at_point(stage.middle())
		_finn.hands[0] = Vector3(-0.45, 1.05, -0.1)
		_carry_hook(_finn.to_global(Vector3(0.5, 2.0, -0.2)))
		return
	var crate: Vector2 = stage.picture.crate_position[now.goods]
	var lift: float = 0.5 + CrateModel.SIZE * float(stage.picture.crate_level[now.goods])
	var goal: Vector3 = on_deck(crate, lift)
	if cue(&"bite", 0.35):
		sounded.emit(&"hook", 0.08)
	var tug: float = sin(_time * 13.0) * 0.08 * (0.4 + now.progress)
	_hold_at = _hold_at.lerp(goal, minf(delta * 11.0, 1.0)) if age > 0.05 else goal
	var way: Vector3 = (goal - _finn.global_position).normalized()
	_finn.rotation.y = atan2(-way.x, -way.z) - _tub.rotation.y
	_finn.mood = FaceModel.Mood.STRAIN if fmod(_time, 2.0) < 1.4 else FaceModel.Mood.HAPPY
	_finn.look_at_point(goal)
	_finn.lean = Vector2(-0.35 - tug * 2.0, 0.0)
	_finn.hands[0] = Vector3(-0.14, 0.78, -0.42 + tug)
	_finn.hands[1] = Vector3(0.14, 0.82, -0.26 + tug)
	_carry_hook(_hold_at)
	if fmod(_time, 1.1) < delta:
		sounded.emit(&"creak_b", 0.15)


## From his paws to a point in the world.
func _carry_hook(to: Vector3) -> void:
	var from: Vector3 = _finn.arms[0].tip.global_position.lerp(
		_finn.arms[1].tip.global_position, 0.5
	)
	var way: Vector3 = to - from
	if way.length() < 0.05:
		return
	var up: Vector3 = Vector3.UP if absf(way.normalized().y) < 0.95 else Vector3.RIGHT
	_hook.visible = true
	_claw.visible = true
	_claw.position = to
	_claw.rotation.y = atan2(-way.x, -way.z)
	_hook.transform = Transform3D(
		Basis.looking_at(way, up).scaled_local(Vector3(1.0, 1.0, way.length())), from
	)


func _drop_hook() -> void:
	_hook.visible = false
	_claw.visible = false


## Away with it. Finn has time for gestures.
func _flee(delta: float) -> void:
	_row(15.0)
	_show_loot(delta)
	_drop_hook()
	_cod.mood = FaceModel.Mood.STRAIN
	_cod.look_at_point(_tub.to_global(Vector3(0.0, 1.0, -4.0)))
	_finn.mood = FaceModel.Mood.CHEER
	_finn.look_at_point(stage.middle())
	var back: Vector3 = stage.middle() - _finn.global_position
	_finn.rotation.y = lerp_angle(_finn.rotation.y, atan2(-back.x, -back.z) - _tub.rotation.y, 0.1)
	_finn.lean = Vector2.ZERO
	var is_teasing: bool = fmod(age, 2.6) < 1.5
	var wag: float = sin(_time * 14.0)
	if is_teasing:
		# A long nose, with both hands.
		_finn.hands[0] = Vector3(-0.12, 1.12, -0.52 + 0.03 * wag)
		_finn.hands[1] = Vector3(0.1, 1.12, -0.78 - 0.03 * wag)
	else:
		_finn.hands[0] = Vector3(-0.6, 1.3 + 0.1 * wag, 0.0)
		_finn.hands[1] = Vector3(0.6, 1.3 - 0.1 * wag, 0.0)
	if fmod(age, 3.1) < delta:
		sounded.emit(&"haddock_laugh", 0.1)


func _show_loot(delta: float) -> void:
	if _loot == null:
		_loot = make_crate(now.goods)
		if _loot == null:
			return
		_loot.position = stage.middle()
	_loot.position = _loot.position.lerp(_tub.to_global(LOOT_AT), minf(delta * 7.0, 1.0))
	_loot.rotation = _tub.rotation


## Hit: around and around, down the river. is_swimming: a crate went right through the tub.
func _whirl(delta: float, is_swimming: bool) -> void:
	outlasts = 5.0
	if cue(&"hit", 0.0):
		_from = _tub.position
		_drop_hook()
		if _loot != null:
			_loot.visible = false
		_finn.kick(0.9)
		_cod.kick(0.9)
		splashed.emit(_tub.position, 1.6)
		chipped.emit(_tub.position + Vector3.UP * 0.5, 0.9)
		sounded.emit(&"thunk_big", 0.05)
		sounded.emit(&"haddock_howl", 0.05)
	_spin = 9.0 * exp(-age * 0.75)
	_tub.rotation.y += _spin * delta
	var out: float = now.side() * (2.4 * (1.0 - exp(-age * 1.3)))
	var at: Vector2 = Vector2(_from.x + out, -_from.z + age * 0.7)
	var half: float = stage.river.half_width_at(at.y) - 1.4
	var middle: float = stage.river.center_at(at.y)
	at.x = clampf(at.x, middle - half, middle + half)
	var sinks: float = smoothstep(0.4, 1.6, age) * 0.85 if is_swimming else 0.0
	_tub.position = on_water(at, -sinks)
	_tub.rotation.z = 0.3 * exp(-age) * sin(age * 9.0) + sinks * 0.5
	_finn.rotation.y = lerp_angle(_finn.rotation.y, 0.0, 0.1)
	_row(0.0)
	for one: Puppet in [_finn, _cod]:
		one.lean = Vector2(0.0, 0.25 * sin(_time * 6.0))
		one.look_at_point(Vector3.INF if age < 2.4 else stage.middle())
		one.mood = FaceModel.Mood.DIZZY if age < 2.4 else FaceModel.Mood.ANGRY
		var beat: float = sin(_time * 12.0)
		one.hands[0] = Vector3(-0.6, 1.1 + 0.14 * beat, 0.0)
		one.hands[1] = Vector3(0.6, 1.1 - 0.14 * beat, 0.0)


## Too far ahead. Until next time!
func _wave_off(delta: float) -> void:
	outlasts = 4.0
	if cue(&"bye", 0.0):
		sounded.emit(&"haddock_horn", 0.1)
		_from = _tub.position
	var at: Vector2 = Vector2(_from.x, -_from.z)
	at.y += age * (stage.river.current_at(at.y) + 1.6)
	at.x = lerpf(at.x, stage.river.lane_x_at(at.y), minf(age * 0.5, 1.0))
	_tub.position = on_water(at)
	_row(12.0)
	_show_loot(delta)
	for one: Puppet in [_finn, _cod]:
		one.mood = FaceModel.Mood.CHEER
		one.look_at_point(stage.middle())
	_finn.hands[1] = Vector3(0.5, 1.35 + 0.12 * sin(_time * 9.0), 0.0)


static func _plaster(tool: SurfaceTool) -> void:
	for way: float in [-0.6, 0.6]:
		MeshKit.box(
			tool,
			Vector3(0.17, -0.12, -0.335),
			Vector3(0.19, 0.06, 0.03),
			Color("fff0d8"),
			Basis.from_euler(Vector3(0.0, -0.45, way))
		)
	# And a black eye.
	MeshKit.blob(tool, Vector3(-0.15, 0.0, -0.3), Vector3(0.13, 0.06, 0.03), Color("6b4a8a"))


## After last time each of them brought a pot.
static func _pot(tool: SurfaceTool) -> void:
	var steel: Color = MeshKit.glossy(Color("8f9aa6"), 0.9)
	CrewBody.lathe(
		tool,
		Vector3(0.0, 0.2, 0.0),
		[
			Vector2(0.0, 0.42),
			Vector2(0.03, 0.43),
			Vector2(0.32, 0.39),
			Vector2(0.36, 0.34),
			Vector2(0.37, 0.0)
		],
		[steel],
		1.05,
		Basis.IDENTITY,
		20
	)
	MeshKit.prism_along(
		tool,
		Vector3(0.4, 0.3, 0.0),
		Basis(Vector3.BACK, -PI * 0.5),
		Vector2(0.045, 0.045),
		0.42,
		Color("3b4250")
	)
