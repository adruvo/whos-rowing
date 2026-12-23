class_name WorldView
extends Node3D
## Draws a leg in 3D from LegSnapshots: scenery, boat, oars, crew, crates, splashes and
## the chase camera. It only reads; rules live in src/sim.

const DOCK_TOP: float = 0.42
const PLAYER_ARC: float = 0.9
## Upward speed at the lip of a waterfall, in meters per flight.
const LIP_KICK: float = 4.6
## A world in this group is still building its leg; SceneRouter keeps the fade up for it.
const LOADING_GROUP: StringName = &"world_loading"
## A sunk boat goes this deep (m) over SINK_SECONDS, bow up, the crew still aboard.
const SINK_DEPTH: float = 0.95
const SINK_SECONDS: float = 1.6
## An oar drips this long after a stroke.
const DRIP_SECONDS: float = 0.9

var scenery: RiverScenery = RiverScenery.new()
var camera: RiverCamera = RiverCamera.new()
var effects: RiverEffects = RiverEffects.new()
var boat_root: Node3D = Node3D.new()
var boat: BoatModel = BoatModel.new()
var air: RiverAir = RiverAir.new()
var marks: LookMarks = LookMarks.new()
var course: CourseLine = CourseLine.new()
var hazards: RiverHazards = RiverHazards.new()
var cargo: CargoView = CargoView.new()
var guests: RiverGuests = RiverGuests.new()
## True when the boat has a lookout perch: standing at the bow sees through the fog.
var perch: bool = false
## False on a wild river and the blind daily: no arrows on the water.
var arrows: bool = true

var _river: River
var _players: Array[CharacterModel] = []
var _ducks: Array[CharacterModel] = []
var _wisp: WispLight = WispLight.new()
var _time: float = 0.0
var _jolt: float = 0.0
var _pitch: float = 0.0
var _joy: float = 0.0
## The bow lifts a little on every stroke.
var _surge: float = 0.0
## 0 afloat, 1 sunk (only after a leg that ended with the boat sinking).
var _sink: float = 0.0
var _player_hops: Array[Hop] = []
var _blades: PackedVector3Array = PackedVector3Array()
var _wet: PackedVector3Array = PackedVector3Array()
## Seconds since a seat's blade left the water, for the drops that run off it.
var _blade_wet: PackedFloat32Array = PackedFloat32Array()
## The next leg and a new crew, built a piece per frame.
var _loader: LegLoader = LegLoader.new()
## A leg nobody built ahead (the first one of a voyage) is built while the game holds a
## curtain over it.
var _loading: bool = false
## The frame a new leg was asked for does no piece of it: it has its own work.
var _rest_frame: int = -1
## Rowers and ducks of a new crew, built a piece per frame and put in all at once.
var _new_people: Array[CharacterModel] = []
var _new_ducks: Array[CharacterModel] = []


func _ready() -> void:
	add_child(scenery)
	add_child(hazards)
	add_child(air)
	camera.far = 420.0
	add_child(camera)
	camera.make_current()
	add_child(boat_root)
	boat_root.add_child(boat)
	add_child(cargo)
	add_child(guests)
	add_child(effects)
	add_child(marks)
	add_child(course)
	add_child(_wisp)
	Events.setting_changed.connect(_on_setting_changed)


## Puts in the scenery built ahead of time for a leg. Without one the leg is built a piece
## per frame from now on; is_loading() says when it is there.
func setup_leg(river: River) -> void:
	_river = river
	_sink = 0.0
	# The same leg again while its very first boat is still being built: wait for the boat.
	if not _loader.has_for(river) or (_players.is_empty() and _loader.is_building_crew()):
		_loader.start(river, self)
		begin_loading()
		_rest_frame = Engine.get_process_frames()
		scenery.visible = false
		return
	_loading = false
	if is_in_group(LOADING_GROUP):
		remove_from_group(LOADING_GROUP)
	remove_child(scenery)
	scenery.queue_free()
	scenery = _loader.take()
	scenery.visible = true
	hazards.build(river)
	air.setup(river, scenery.palette)
	if scenery.fen != null:
		air.backdrop.dress(river, scenery.trees, scenery.fen.poles, scenery.fen.flames)
	effects.setup(river)
	guests.build(river, scenery.acts, effects)
	camera.reset()


## Starts building the scenery of a leg in the background: one piece per frame.
func prepare_leg(river: River) -> void:
	_loader.start(river, self)


## True while the leg set up last, or its crew, is still being built. Nothing of it is drawn.
func is_loading() -> bool:
	return _loading


## Holds the screen dark (SceneRouter, LoadCurtain) until the leg set up next is built.
func begin_loading() -> void:
	_loading = true
	add_to_group(LOADING_GROUP)


func _on_setting_changed(key: StringName) -> void:
	if key == &"graphics" or key == &"":
		air.apply_quality()


func _exit_tree() -> void:
	for model: CharacterModel in _new_people + _new_ducks:
		model.free()
	_new_people.clear()
	_new_ducks.clear()


func _process(delta: float) -> void:
	if _rest_frame == Engine.get_process_frames():
		return
	if _loader.has_work():
		if _loading:
			_loader.run_behind_curtain(delta)
		else:
			_loader.step()
	elif _loading and _river != null:
		setup_leg(_river)


## Rebuilds the boat and the crew. hats: HatDefs id per player slot. Every seat gets its
## duck, shown while no player holds the oar, so a dropped rower is replaced at once.
func setup_boat(
	seat_count: int,
	levels: Dictionary,
	hats: PackedStringArray,
	hull: int = 0,
	paint: String = "classic",
	pennant: String = "none"
) -> void:
	for model: CharacterModel in _new_people + _new_ducks:
		model.free()
	_new_people.clear()
	_new_ducks.clear()
	var parts: Array[Callable] = []
	for slot: int in hats.size():
		parts.append(_make_person.bind(slot, hats[slot]))
	for seat: int in seat_count:
		parts.append(_make_duck.bind(seat))
	parts.append(_put_crew_in.bind(seat_count, levels, hats.size(), hull, paint, pennant))
	_loader.queue_crew(parts)


func _make_person(slot: int, hat: String) -> void:
	var person: CharacterModel = CharacterModel.new()
	person.build(slot, hat, false)
	_new_people.append(person)


func _make_duck(seat: int) -> void:
	var duck: CharacterModel = CharacterModel.new()
	var leg: int = _river.leg_index if _river != null else 0
	duck.build(seat, "", true, RowBot.mood_for(seat, leg))
	var at: Vector2 = BoatSpec.seat_position(seat)
	duck.position = Vector3(at.x, BoatModel.DECK_Y + 0.34, -at.y - BoatModel.SEAT_BACK)
	# Rowers sit with their back to the bow, like in a real boat.
	duck.rotation.y = PI
	duck.visible = false
	_new_ducks.append(duck)


## The last piece of a new crew: the boat, then everybody in at once.
func _put_crew_in(
	seat_count: int, levels: Dictionary, players: int, hull: int, paint: String, pennant: String
) -> void:
	perch = VoyageState.number(levels, "perch") > 0
	boat.build(seat_count, levels, players, hull, paint, pennant)
	for model: CharacterModel in _players + _ducks:
		model.queue_free()
	_players = _new_people.duplicate()
	_ducks = _new_ducks.duplicate()
	_new_people.clear()
	_new_ducks.clear()
	var frost: bool = _river != null and RiverDefs.is_frosty(_river.river_index)
	for person: CharacterModel in _players:
		person.cold = frost
		add_child(person)
	for duck: CharacterModel in _ducks:
		boat_root.add_child(duck)
	_player_hops.clear()
	for slot: int in _players.size():
		_player_hops.append(Hop.new())


func setup_crates(types: PackedByteArray) -> void:
	cargo.setup(types)


## How loud the water is at the boat: 0 in calm water, 1 at a waterfall.
func wildness(snapshot: LegSnapshot) -> float:
	var y: float = snapshot.boat_position.y
	var wild: float = inverse_lerp(1.7, 3.9, _river.current_at(y + 4.0))
	for fall_y: float in _river.falls:
		wild = maxf(wild, 1.25 - absf(fall_y + 2.0 - y) / 26.0)
	return clampf(wild, 0.0, 1.0)


func crate_count() -> int:
	return cargo.count()


func sim_to_world(point: Vector2, lift: float = 0.0) -> Vector3:
	return RiverScenery.to_world(_river, point, lift)


## Screen position of a sim point, for popups.
func project(point: Vector2, lift: float = 1.5) -> Vector2:
	return camera.unproject_position(sim_to_world(point, lift))


## The part of the screen that boat and crew take.
func crew_on_screen() -> Rect2:
	var box: Rect2 = Rect2()
	for corner: int in 8:
		var local: Vector3 = Vector3(
			-1.5 if corner & 1 else 1.5, 0.0 if corner & 2 else 2.2, -2.2 if corner & 4 else 3.3
		)
		var world: Vector3 = boat_root.to_global(local)
		if camera.is_position_behind(world):
			return Rect2()
		var at: Vector2 = camera.unproject_position(world)
		box = Rect2(at, Vector2.ZERO) if corner == 0 else box.expand(at)
	return box


func is_visible_point(point: Vector2) -> bool:
	return not camera.is_position_behind(sim_to_world(point))


## A knock goes through the boat and its load, not through the picture.
func add_jolt(amount: float) -> void:
	_jolt = maxf(_jolt, amount)
	guests.startle()


## White water burst at a sim point. size 1 is a person falling in.
func splash(point: Vector2, size: float = 1.0) -> void:
	effects.splash(sim_to_world(point, 0.1), size)


## A blade digs in: the water flies the way the blade goes and the boat answers.
func stroke(seat: int, forward: bool) -> void:
	var way: Vector3 = boat_root.global_transform.basis.z * (1.0 if forward else -1.0)
	effects.splash(boat.blade_position(seat), 0.5, way)
	_surge = 1.0 if forward else -0.6
	if seat < _ducks.size() and _ducks[seat].visible:
		_ducks[seat].squash(0.2)
	else:
		squash_player(seat, 0.2)


## An oar against the land: the one who pushes sticks an arm out to it. way: where the boat goes.
func shove(who: int, way: float) -> void:
	var model: CharacterModel = _speaker(who)
	if model != null:
		model.squash(0.5)
		model.signal_way(Vector3(-way, 0.0, 0.0))
	effects.splash(boat_root.position + Vector3(-way * 2.2, 0.1, 0.0), 1.0, Vector3(-way, 0.0, 0.0))


func chips(point: Vector2, size: float = 1.0) -> void:
	effects.chips(sim_to_world(point, 0.5), size)


## The whole crew is happy (a run of strokes in sync, the finish).
func cheer(seconds: float) -> void:
	_joy = maxf(_joy, seconds)
	for model: CharacterModel in everyone():
		model.cheer(seconds)


## Everybody aboard rocks from side to side, the crates on deck jump.
func wobble_crew(amount: float) -> void:
	for model: CharacterModel in everyone():
		model.wobble(amount)
	cargo.jolt(0.12 + amount * 0.25)


## A duck got its stroke wrong.
func blunder(seat: int, slip: int) -> void:
	if seat < 0 or seat >= _ducks.size() or not _ducks[seat].visible:
		return
	var sleepy: bool = slip == RowBot.Slip.LATE or slip == RowBot.Slip.MISSED
	_ducks[seat].blunder(FaceModel.Mood.SLEEPY if sleepy else FaceModel.Mood.OOPS)
	_glare_at(_ducks[seat])


## Everybody else aboard gives the one who got it wrong an angry look.
func _glare_at(guilty: CharacterModel) -> void:
	for model: CharacterModel in everyone():
		if model != guilty and guilty != null:
			model.glare(guilty.global_position + Vector3(0.0, 1.3, 0.0))


## A player caught a crab.
func fumble(slot: int) -> void:
	var guilty: CharacterModel = _speaker(slot)
	if guilty != null:
		guilty.blunder(FaceModel.Mood.OOPS)
		_glare_at(guilty)


## The people and ducks aboard.
func everyone() -> Array[CharacterModel]:
	var all: Array[CharacterModel] = _players.duplicate()
	for duck: CharacterModel in _ducks:
		if duck.visible:
			all.append(duck)
	return all


func squash_player(slot: int, amount: float = 0.35) -> void:
	if slot >= 0 and slot < _players.size():
		_players[slot].squash(amount)


func squash_crate(id: int) -> void:
	cargo.kick(id)


## Somebody emptied a bucket: a splash beside the boat. who is a slot or seat + DUCK.
func bucket(who: int) -> void:
	var model: CharacterModel = _speaker(who)
	if model == null:
		return
	var local: Vector3 = boat_root.to_local(model.global_position)
	var side: float = 1.0 if local.x > 0.0 else -1.0
	effects.splash(boat_root.to_global(Vector3(side * 2.2, 0.1, local.z)), 0.4)


## The caller's arm goes up, left and right calls point over the side they mean.
func wave_at(slot: int, call: int) -> void:
	var model: CharacterModel = _speaker(slot)
	if model == null:
		return
	var way: Vector3 = Vector3.UP
	if call == CallDefs.Call.LEFT:
		way = -boat_root.global_transform.basis.x
	elif call == CallDefs.Call.RIGHT:
		way = boat_root.global_transform.basis.x
	elif call == CallDefs.Call.LOOK or call == CallDefs.Call.ROW:
		way = -boat_root.global_transform.basis.z
	model.signal_way(way)


## A marker that somebody pointed at.
func mark_spot(slot: int, point: Vector2, color: Color) -> void:
	marks.show_mark(slot, sim_to_world(point), color)


## The place on the water under a screen position, INF when it points at the sky.
func spot_under(screen: Vector2) -> Vector2:
	var from: Vector3 = camera.project_ray_origin(screen)
	var way: Vector3 = camera.project_ray_normal(screen)
	var down: float = boat_root.position.y - from.y
	if way.y > -0.02 or down >= 0.0:
		return Vector2.INF
	var hit: Vector3 = from + way * (down / way.y)
	var spot: Vector2 = Vector2(hit.x, -hit.z)
	return spot if spot.distance_to(Vector2(from.x, -from.z)) < 90.0 else Vector2.INF


func _speaker(who: int) -> CharacterModel:
	if who >= SimEvent.DUCK:
		var seat: int = who - SimEvent.DUCK
		return _ducks[seat] if seat < _ducks.size() else null
	return _players[who] if who >= 0 and who < _players.size() else null


## Beside the own blade, a place for the button that moves it.
func oar_side(seat: int) -> Vector3:
	var at: Vector2 = BoatSpec.seat_position(seat)
	return boat_root.to_global(Vector3(float(BoatSpec.seat_side(seat)) * 5.4, 0.3, 0.4 - at.y))


## Draws one blended snapshot. slot: the player at this screen, -1 for nobody.
func render(snapshot: LegSnapshot, delta: float, slot: int = -1) -> void:
	if _river == null or _loading:
		return
	_time += delta
	WaterShape.advance(delta)
	_jolt = move_toward(_jolt, 0.0, delta * 2.5)
	_prepare_next(snapshot)
	_joy = maxf(_joy - delta, 0.0)
	var calm: bool = Juice.reduced_motion
	_pose_boat(snapshot, calm, delta)
	var mood: FaceModel.Mood = _crew_mood(snapshot)
	_blades.clear()
	_wet.clear()
	_blade_wet.resize(snapshot.oar_phase.size())
	for seat: int in snapshot.oar_phase.size():
		var phase: int = snapshot.oar_phase[seat]
		boat.pose_oar(
			seat,
			phase,
			snapshot.oar_progress[seat],
			snapshot.oar_direction[seat],
			0.0 if calm else sin(_time * 3.0 + float(seat)) * 0.02
		)
		if phase == OarSim.Phase.PULL or phase == OarSim.Phase.BRACE:
			_blades.append(boat.blade_position(seat))
			_blade_wet[seat] = 0.0
		elif _blade_wet[seat] < DRIP_SECONDS:
			_blade_wet[seat] += delta
			_wet.append(boat.blade_position(seat))
		if seat < _ducks.size():
			_ducks[seat].visible = snapshot.oar_owner[seat] < 0
			if _ducks[seat].visible:
				_render_duck(snapshot, seat, CrewPose.seat_mood(mood, phase), delta)
	_render_players(snapshot, mood, delta)
	cargo.render(_river, snapshot, boat_root, _players, delta)
	var slosh: float = -boat_root.rotation.z * 0.8 + (0.0 if calm else sin(_time * 2.1) * 0.03)
	boat.set_water(snapshot.water, slosh, scenery.palette[1])
	hazards.update(snapshot.tick, delta, snapshot.boat_position.y)
	var perched: bool = perch and CrewPose.perched(snapshot, slot)
	air.update(snapshot, slot, delta, perched)
	if scenery.fen != null:
		scenery.fen.set_sight(air.sight() * air.fog_amount())
	_place_wisp(snapshot, delta)
	if slot >= 0 and arrows:
		var blind: bool = air.fog_amount() > 0.3 and not snapshot.sees(slot) and not perched
		course.follow(_river, snapshot, LegSim.FOG_SIGHT if blind else INF, delta)
	else:
		course.hide()
	effects.follow(snapshot, _blades, _wet, delta)
	if slot >= 0:
		guests.update(snapshot, boat_root.position, everyone(), wildness(snapshot), delta)
	camera.follow(_river, snapshot, boat_root.position, delta)
	if snapshot.phase == LegSim.Phase.DOCK:
		Veil.lift()
	else:
		Veil.tell(camera.position, boat_root.position)


## When a leg is over the next one is built, a piece per frame, behind the result panel.
func _prepare_next(snapshot: LegSnapshot) -> void:
	if snapshot.phase == LegSim.Phase.DONE and _river.leg_index + 1 < RiverDefs.LEGS_PER_RIVER:
		var key: Vector3i = Vector3i(_river.river_index, _river.leg_index + 1, _river.seed_value)
		if key != _loader.key:
			_loader.key = key
			prepare_leg(RiverGen.generate(key.x, key.y, key.z))


func _place_wisp(snapshot: LegSnapshot, delta: float) -> void:
	var seat: int = snapshot.wisp_seat
	var shown: bool = seat >= 0 and snapshot.phase == LegSim.Phase.RIVER
	var head: Vector3 = boat_root.position
	if shown:
		var holder: CharacterModel = _speaker(seat)
		if seat < _ducks.size() and _ducks[seat].visible:
			holder = _ducks[seat]
		if holder != null:
			head = holder.global_position + Vector3(0.0, 2.35, 0.0)
	_wisp.follow(head, shown, delta)


func _render_duck(snapshot: LegSnapshot, seat: int, mood: FaceModel.Mood, delta: float) -> void:
	var duck: CharacterModel = _ducks[seat]
	duck.set_mood(mood)
	duck.position.y = BoatModel.DECK_Y + 0.34 + CrewPose.float_up(snapshot, seat, 0.35)
	duck.pose(
		CrewMember.State.SEATED, CrewPose.stroke_lean(snapshot, seat), false, false, false, delta
	)
	duck.hold(boat.handle_position(seat), boat.handle_way(seat))
	duck.bail(snapshot.oar_bail[seat] == 1, delta)
	duck.finish_pose(delta)
	if snapshot.air_ticks > 0:
		duck.look_toward(camera.global_position)


func _pose_boat(snapshot: LegSnapshot, calm: bool, delta: float) -> void:
	# The hull rides the drawn waves: bow, stern and both sides feel the water under them.
	var bow: float = WaterShape.height(_river, snapshot.local_to_world(Vector2(0.0, 2.6)))
	var stern: float = WaterShape.height(_river, snapshot.local_to_world(Vector2(0.0, -2.6)))
	var left: float = WaterShape.height(_river, snapshot.local_to_world(Vector2(-1.2, 0.0)))
	var right: float = WaterShape.height(_river, snapshot.local_to_world(Vector2(1.2, 0.0)))
	var at: Vector3 = sim_to_world(snapshot.boat_position, (bow + stern + left + right) * 0.25)
	_surge = move_toward(_surge, 0.0, delta * 2.6)
	var pitch: float = (bow - stern) / 5.2 * 0.8
	if not calm:
		pitch += sin(_surge * PI) * 0.028
	if snapshot.air_ticks > 0:
		var part: float = CrewPose.flight(snapshot)
		var lip: float = RiverScenery.surface_height(
			_river, CrewPose.lip_of(_river, snapshot) - 2.0
		)
		at.y = lip + LIP_KICK * part - (LIP_KICK + River.FALL_DROP) * part * part
		pitch = lerpf(0.42, -0.8, smoothstep(0.0, 0.9, part))
	_pitch = lerpf(_pitch, pitch, minf(delta * 9.0, 1.0))
	var roll: float = clampf(-snapshot.boat_turn * 0.2, -0.36, 0.36)
	# A racing shell rocks toward the side that pulled alone.
	roll -= snapshot.roll * 0.3
	if not calm:
		roll += (right - left) / 2.4 * 0.7 + sin(_time * 31.0) * _jolt * 0.08
	var sinking: bool = (
		snapshot.phase == LegSim.Phase.DONE and snapshot.outcome == LegResult.Outcome.SUNK
	)
	_sink = move_toward(_sink, 1.0 if sinking else 0.0, delta / SINK_SECONDS)
	var down: float = smoothstep(0.0, 1.0, _sink)
	at.y -= SINK_DEPTH * down
	boat_root.position = at
	boat_root.rotation = Vector3(_pitch + 0.2 * down, -snapshot.boat_heading, roll + 0.22 * down)
	var hull: float = 0.0 if snapshot.air_ticks > 0 else 1.0 - down
	WaterShape.tell(at, snapshot.boat_heading, hull)


## What the crew feels about the boat as a whole.
func _crew_mood(snapshot: LegSnapshot) -> FaceModel.Mood:
	if snapshot.air_ticks > 0 or _jolt > 0.4 or absf(snapshot.boat_turn) > 0.85 or _sink > 0.0:
		return FaceModel.Mood.PANIC
	if _joy > 0.0 or (snapshot.streak >= 4 and snapshot.sync_meter > 0.55):
		return FaceModel.Mood.CHEER
	return FaceModel.Mood.HAPPY


func _render_players(snapshot: LegSnapshot, mood: FaceModel.Mood, delta: float) -> void:
	for slot: int in mini(_players.size(), snapshot.player_state.size()):
		var model: CharacterModel = _players[slot]
		var state: int = snapshot.player_state[slot]
		model.visible = state != CrewMember.State.AWAY
		if not model.visible:
			continue
		var local: Vector2 = snapshot.player_position[slot]
		var target: Vector3
		var yaw: float = -snapshot.boat_heading - snapshot.player_facing[slot]
		if state == CrewMember.State.SWIMMING:
			var afloat: Vector2 = snapshot.boat_position + local
			target = sim_to_world(afloat, WaterShape.height(_river, afloat))
		else:
			var height: float = BoatModel.DECK_Y
			if local.x < -BoatSpec.HALF_WIDTH - 0.1 and snapshot.phase == LegSim.Phase.DOCK:
				height = DOCK_TOP - 0.02
			var back: float = 0.0
			if state == CrewMember.State.SEATED:
				height += 0.34 + CrewPose.float_up(snapshot, slot, 0.35)
				back = BoatModel.SEAT_BACK
				yaw += PI
			elif height < DOCK_TOP - 0.1:
				height += CrewPose.float_up(snapshot, slot, 1.8)
			target = boat_root.to_global(Vector3(local.x, height, -local.y - back))
		var last: Vector3 = model.position
		var moved: float = last.distance_to(target)
		model.position = _player_hops[slot].move(state, last, target, PLAYER_ARC, delta)
		model.rotation.y = lerp_angle(model.rotation.y, yaw, minf(delta * 14.0, 1.0))
		var seat_lean: float = (
			CrewPose.stroke_lean(snapshot, slot) if slot < snapshot.oar_phase.size() else 0.0
		)
		var feels: FaceModel.Mood = mood
		if state == CrewMember.State.SEATED and slot < snapshot.oar_phase.size():
			feels = CrewPose.seat_mood(mood, snapshot.oar_phase[slot])
		elif state == CrewMember.State.SWIMMING:
			feels = FaceModel.Mood.PANIC
		model.set_mood(feels)
		model.pose(
			state,
			seat_lean,
			moved > 0.012,
			snapshot.player_held[slot] >= 0,
			snapshot.player_stun[slot] > 0,
			delta
		)
		if state == CrewMember.State.SEATED and not _player_hops[slot].is_flying():
			model.hold(boat.handle_position(slot), boat.handle_way(slot))
		model.bail(snapshot.player_scoop[slot] == 1, delta)
		model.finish_pose(delta)
		if snapshot.air_ticks > 0:
			model.look_toward(camera.global_position)
