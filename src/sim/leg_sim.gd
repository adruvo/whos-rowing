class_name LegSim
extends RefCounted
## One leg of a voyage: load crates at the dock, cast off, row down the river, arrive.
## Owns the boat, the oars, the cargo and the crew and steps them in a fixed order.

enum Phase { DOCK, RIVER, DONE }

const TICKS_PER_SECOND: int = 30
## How hard a waterfall landing throws the crates about, per m/s of the fall.
const FALL_SCATTER: float = 0.45
const DOCK_SECONDS: int = 75
const CAST_OFF_TICKS: int = 45
const LATE_FACTOR: float = 4.0
const STEER_LOOK: float = 14.0
const BUMP_EVENT_SPEED: float = 0.5
const BRIDGE_SWEEP_LEVEL: int = 2
const HELPER_CRATES: int = 2

var river: River
var spec: BoatSpec
var boat: BoatSim = BoatSim.new()
var cargo: CargoSim = CargoSim.new()
var crew: CrewSim = CrewSim.new()
var rhythm: RhythmMeter
var oars: Array[OarSim] = []
## Player slot that rows at each seat, -1 for a bot.
var seat_owner: PackedInt32Array = PackedInt32Array()
var phase: Phase = Phase.DOCK
var outcome: LegResult.Outcome = LegResult.Outcome.NONE
var tick: int = 0
var river_ticks: int = 0
var dock_ticks_left: int = DOCK_SECONDS * TICKS_PER_SECOND
## Counts down to the cast off while everyone sits. -1 when somebody stands.
var cast_off_ticks: int = -1
var loaded: int = 0
var bumps: int = 0
var crabs: int = 0
## Events of the last step.
var events: Array[SimEvent] = []

var _rng: SimRng
var _bots: Array[RowBot] = []
var _forces: PackedFloat32Array = PackedFloat32Array()
var _braces: PackedFloat32Array = PackedFloat32Array()
var _next_bridge: int = 0
var _idle_input: PlayerInput = PlayerInput.new()


func _init(
	new_river: River,
	new_spec: BoatSpec,
	players: int,
	crate_types: PackedInt32Array,
	rng: SimRng,
	hull: float = -1.0
) -> void:
	river = new_river
	spec = new_spec
	_rng = rng
	var sides: PackedInt32Array = PackedInt32Array()
	for seat: int in spec.seat_count:
		oars.append(OarSim.new())
		sides.append(BoatSpec.seat_side(seat))
		seat_owner.append(seat if seat < players else -1)
		var mood: RowBot.Mood = RowBot.mood_for(seat, new_river.leg_index)
		_bots.append(null if seat < players else RowBot.new(BoatSpec.seat_side(seat), mood))
	rhythm = RhythmMeter.new(sides)
	_forces.resize(spec.seat_count)
	_braces.resize(spec.seat_count)
	cargo.setup(crate_types)
	crew.setup(players)
	boat.hull = spec.hull_max if hull < 0.0 else minf(hull, spec.hull_max)
	boat.position = dock_position(river)


## Where the boat is moored: next to the dock on the left bank.
static func dock_position(new_river: River) -> Vector2:
	var y: float = River.DOCK_Y
	var bank: float = new_river.center_at(y) - new_river.half_width_at(y)
	return Vector2(bank + 4.2 + BoatSpec.HALF_WIDTH, y)


func player_count() -> int:
	return crew.members.size()


func is_done() -> bool:
	return phase == Phase.DONE


## Part of the river behind the boat, 0..1.
func progress() -> float:
	var span: float = river.finish_y() - River.DOCK_Y
	return clampf((boat.position.y - River.DOCK_Y) / maxf(span, 1.0), 0.0, 1.0)


func par_ticks() -> int:
	return roundi(LegScoring.par_seconds(river.length) * float(TICKS_PER_SECOND))


## Where the boat should turn to follow the rock-free lane: -1 (toward -x) to 1.
func steer_hint() -> float:
	var ahead_y: float = boat.position.y + STEER_LOOK
	var target_x: float = river.lane_x_at(ahead_y)
	var wanted: float = atan2(target_x - boat.position.x, STEER_LOOK)
	var error: float = wrapf(wanted - boat.heading, -PI, PI)
	return clampf(error * 2.2 - boat.turn_rate * 0.7, -1.0, 1.0)


## Advances one tick. inputs holds one PlayerInput per player slot.
func step(inputs: Array[PlayerInput]) -> void:
	events.clear()
	if phase == Phase.DONE:
		return
	tick += 1
	if tick == 1:
		# Press counters carry over from the last leg: do not read them as presses.
		for member: CrewMember in crew.members:
			member.last_interact = inputs[member.slot].interact
			member.last_grab = inputs[member.slot].grab
			member.last_honk = inputs[member.slot].honk
	_honks(inputs)
	if phase == Phase.DOCK:
		_step_dock(inputs)
	else:
		_step_river(inputs)
	events.append_array(cargo.events)
	events.append_array(crew.events)
	cargo.events.clear()
	crew.events.clear()


func result() -> LegResult:
	var types: PackedInt32Array = PackedInt32Array()
	var conditions: PackedFloat32Array = PackedFloat32Array()
	for crate: CrateState in cargo.crates:
		if crate.is_aboard():
			types.append(crate.type)
			conditions.append(crate.condition)
	return LegScoring.compute(
		outcome,
		types,
		conditions,
		loaded,
		float(river_ticks) / float(TICKS_PER_SECOND),
		LegScoring.par_seconds(river.length),
		rhythm,
		crew.total_swims()
	)


func _honks(inputs: Array[PlayerInput]) -> void:
	for member: CrewMember in crew.members:
		var input: PlayerInput = inputs[member.slot]
		if input.honk != member.last_honk:
			member.last_honk = input.honk
			var loud: float = 1.0 if spec.has_horn else 0.0
			events.append(SimEvent.create(SimEvent.Type.HONK, member.slot, loud, boat.position))
			for bot: RowBot in _bots:
				if bot != null:
					bot.shout()


func _step_dock(inputs: Array[PlayerInput]) -> void:
	crew.step(inputs, boat, river, cargo, true, Vector2.ZERO)
	dock_ticks_left -= 1
	if crew.all_seated() and cargo.aboard_count() > 0:
		if cast_off_ticks < 0:
			cast_off_ticks = CAST_OFF_TICKS
		cast_off_ticks -= 1
	else:
		cast_off_ticks = -1
	if cast_off_ticks == 0 or dock_ticks_left <= 0:
		_cast_off()


func _cast_off() -> void:
	crew.seat_all(cargo)
	# Nobody loaded anything in time: the dock hand throws a few crates aboard.
	var slot: int = 0
	while cargo.aboard_count() < HELPER_CRATES and cargo.count_in(CrateState.Zone.DOCK) > 0:
		var crate: CrateState = cargo.nearest(CrateState.Zone.DOCK, Vector2.ZERO, 100.0)
		cargo.place_on_deck(crate, CargoSim.deck_slot(slot))
		slot += 1
	loaded = cargo.aboard_count()
	phase = Phase.RIVER
	cast_off_ticks = -1
	boat.velocity = Vector2(0.9, 0.8)
	events.append(SimEvent.create(SimEvent.Type.CAST_OFF, -1, float(loaded), boat.position))


func _step_river(inputs: Array[PlayerInput]) -> void:
	river_ticks += 1
	_step_oars(inputs)
	var old_velocity: Vector2 = boat.velocity
	var old_turn: float = boat.turn_rate
	boat.step(river, spec, _forces, _braces, cargo.aboard_mass())
	var knock: Vector2 = boat.direction_to_local(boat.velocity - old_velocity)
	if boat.bump > BUMP_EVENT_SPEED:
		bumps += 1
		events.append(SimEvent.create(SimEvent.Type.BUMP, -1, boat.bump, boat.bump_point))
	if boat.went_over:
		events.append(SimEvent.create(SimEvent.Type.FALLS, -1, 0.0, boat.position))
	if boat.landing > 0.0:
		events.append(SimEvent.create(SimEvent.Type.LAND, -1, boat.landing, boat.position))
		cargo.scatter(boat.landing * FALL_SCATTER, _rng, boat)
		crew.stun_standing(Vector2(0.0, 1.5))
	cargo.step(boat, river, spec, knock, boat.turn_rate, boat.turn_rate - old_turn)
	crew.step(inputs, boat, river, cargo, false, knock)
	rhythm.step()
	if _next_bridge < river.bridges.size() and boat.position.y >= river.bridges[_next_bridge]:
		_next_bridge += 1
		crew.bonk_standing(boat)
		cargo.sweep_level(BRIDGE_SWEEP_LEVEL, boat)
	_check_end()


func _step_oars(inputs: Array[PlayerInput]) -> void:
	var lead_started: bool = false
	var lead_bracing: bool = false
	var steer: float = steer_hint()
	for seat: int in oars.size():
		var oar: OarSim = oars[seat]
		var owner: int = seat_owner[seat]
		var change: OarSim.Change = OarSim.Change.NONE
		if owner >= 0:
			var input: PlayerInput = inputs[owner]
			if crew.members[owner].state != CrewMember.State.SEATED or boat.is_airborne():
				input = _idle_input
			change = oar.step(input.row, input.back)
			lead_started = lead_started or change == OarSim.Change.STARTED
			lead_bracing = lead_bracing or oar.phase == OarSim.Phase.BRACE
		else:
			var power: float = _bots[seat].decide(lead_started, lead_bracing, steer, _rng)
			change = oar.step(maxf(power, 0.0), maxf(-power, 0.0))
			var slip: RowBot.Slip = _bots[seat].slip
			if slip != RowBot.Slip.NONE:
				events.append(SimEvent.create(SimEvent.Type.SLIP, seat, float(slip), boat.position))
		_oar_changed(seat, change)
		_forces[seat] = oar.force_factor()
		_braces[seat] = oar.brace_factor()


func _oar_changed(seat: int, change: OarSim.Change) -> void:
	var oar: OarSim = oars[seat]
	var at: Vector2 = boat.to_world(BoatSpec.seat_position(seat) * Vector2(2.4, 1.0))
	match change:
		OarSim.Change.STARTED:
			events.append(SimEvent.create(SimEvent.Type.STROKE, seat, float(oar.direction), at))
			var partner: int = rhythm.stroke_started(seat, tick)
			if partner >= 0:
				oar.boost = OarSim.sync_boost(rhythm.streak)
				oars[partner].boost = oar.boost
				events.append(
					SimEvent.create(SimEvent.Type.SYNC, seat, float(rhythm.streak), boat.position)
				)
		OarSim.Change.ENDED:
			rhythm.stroke_ended(seat)
		OarSim.Change.CRAB:
			crabs += 1
			events.append(SimEvent.create(SimEvent.Type.CRAB, seat, 0.0, at))


func _check_end() -> void:
	if boat.hull <= 0.0:
		_finish(LegResult.Outcome.SUNK, SimEvent.Type.SUNK)
	elif boat.position.y >= river.finish_y():
		_finish(LegResult.Outcome.DELIVERED, SimEvent.Type.FINISH)
	elif float(river_ticks) > float(par_ticks()) * LATE_FACTOR:
		_finish(LegResult.Outcome.LATE, SimEvent.Type.SUNK)


func _finish(new_outcome: LegResult.Outcome, event_type: int) -> void:
	outcome = new_outcome
	phase = Phase.DONE
	events.append(SimEvent.create(event_type, -1, 0.0, boat.position))
