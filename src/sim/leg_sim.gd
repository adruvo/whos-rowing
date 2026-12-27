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
## A boat that whirls free of a bank slides past things: crates feel this much of its knocks.
const WHIRL_KNOCK: float = 0.6
const BRIDGE_SWEEP_LEVEL: int = 2
const HELPER_CRATES: int = 2
## A duck with the wisp says where to go this often.
const QUACK_TICKS: int = 42
const QUACK_LOOK: float = 15.0
const QUACK_OFFSET: float = 1.5
## Stumps show through the fog from here on, so a blind crew has a moment to react.
const FOG_SIGHT: float = 7.5
const GOAT_STARTLE: float = 0.4
## Lowest focus of a duck on the gentle river.
const GUIDE_FOCUS: float = 0.8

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
## Crates that lost condition on this leg.
var cracks: int = 0
## Water in the boat.
var bilge: Bilge = Bilge.new()
## ContractDefs id of this leg, "" for none.
var contract: String = ""
## DifficultyDefs.Level of the voyage.
var difficulty: int = DifficultyDefs.Level.NORMAL
## Counters of the river part, for contracts and the logbook.
var honks: int = 0
var calls: int = 0
var falls: int = 0
var pulls: int = 0
## Hull points lost to hits and landings.
var hull_lost: float = 0.0
## Seat that can see in the fog bank the boat is in, -1 in clear air.
var wisp_seat: int = -1
## The last call of the crew (CallDefs.Call, -1 for none) and when it was.
var last_call: int = -1
var last_call_tick: int = 0
## More counters for contracts: back strokes of people, the turn of the boat added up
## (radians, signed), whether somebody stood all through the last quarter, whether the boat
## went backwards on the last stretch, how often it ran into floes and how often it tipped.
var back_strokes: int = 0
var spun: float = 0.0
var lookout_kept: bool = true
var stern_seen: bool = false
var floe_hits: int = 0
var tips: int = 0
## True while the boat touches a floe (for counting floe hits once each).
var on_floe: bool = false
## Lost ducklings that follow the boat, one bit each (Ducklings).
var ducklings: int = 0
## The ones a knock scared away for good.
var scared: int = 0
## What only the whole crew can do.
var deeds: DeedSim = DeedSim.new()
## Who makes trouble on this leg.
var troubles: TroubleSim = TroubleSim.new()
## The two arms of an island, the parcels for the piers and what flies through the air.
var arms: ArmSim = ArmSim.new()
var mail: Mail = Mail.new()
var throws: ThrowSim = ThrowSim.new()
## The way off a bank.
var bank: BankPush = BankPush.new()
## The hands on the pole, the pump, the tiller and the cargo.
var stations: StationSim = StationSim.new()
## What the kits of the voyage change.
var kits: KitRules
## What each player did on this leg, for the crew awards.
var crew_log: CrewLog
var events: Array[SimEvent] = []
## The duck of every seat, and how long it is at its bucket.
var bots: Array[RowBot] = []
var duck_scoop: PackedInt32Array = PackedInt32Array()
## The low bridge that comes next.
var next_bridge: int = 0

var _rng: SimRng
var _dock_hand: DockHand = DockHand.new()
var _forces: PackedFloat32Array = PackedFloat32Array()
var _braces: PackedFloat32Array = PackedFloat32Array()
var _idle_input: PlayerInput = PlayerInput.new()
var _fog: int = -1
var _wisp_turn: int = 0
var _quack_in: int = 0
var _quack_last: int = -1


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
		bots.append(_new_bot(seat))
	rhythm = RhythmMeter.new(sides)
	_forces.resize(spec.seat_count)
	_braces.resize(spec.seat_count)
	duck_scoop.resize(spec.seat_count)
	cargo.setup(crate_types)
	mail.setup(river, crate_types.size())
	cargo.moor(river.finds)
	StageRules.forgive(cargo, river, players)
	crew.setup(players)
	crew_log = CrewLog.new(players)
	kits = KitRules.new(spec.kits)
	troubles.setup(river.seed_value + river.leg_index)
	LegHazards.fit_crew(self)
	boat.hull = spec.hull_max if hull < 0.0 else minf(hull, spec.hull_max)
	boat.position = dock_position(river)


## Where the boat is moored: next to the dock on the left bank.
static func dock_position(new_river: River) -> Vector2:
	var y: float = River.DOCK_Y
	var bank: float = new_river.center_at(y) - new_river.half_width_at(y)
	return Vector2(bank + 4.2 + BoatSpec.HALF_WIDTH, y)


func player_count() -> int:
	return crew.members.size()


## A player joins a running leg. A duck makes room, or the boat gets another seat (a duck
## brings the oar). Returns the new slot, -1 when all four seats have a player.
func add_player(new_spec: BoatSpec) -> int:
	var slot: int = crew.members.size()
	if slot >= BoatSpec.MAX_SEATS:
		return -1
	while oars.size() < new_spec.seat_count:
		var seat: int = oars.size()
		oars.append(OarSim.new())
		seat_owner.append(-1)
		bots.append(_new_bot(seat))
		_forces.append(0.0)
		_braces.append(0.0)
		duck_scoop.append(0)
		rhythm.add_seat(BoatSpec.seat_side(seat))
	spec = new_spec
	LegHazards.fit_crew(self)
	crew.add_member(phase == Phase.DOCK)
	seat_owner[slot] = slot
	crew_log.fit(slot + 1)
	events.append(SimEvent.create(SimEvent.Type.RELIEF, slot, 1.0, boat.position))
	return slot


## The first input of a player who just came (back): what the press counters say now is
## where counting starts.
func adopt_input(slot: int, input: PlayerInput) -> void:
	if slot < 0 or slot >= crew.members.size():
		return
	var member: CrewMember = crew.members[slot]
	member.last_interact = input.interact
	member.last_grab = input.grab
	member.last_honk = input.honk


## The player behind a slot lost the connection, or is back.
func set_away(slot: int, away: bool) -> void:
	if slot < 0 or slot >= crew.members.size() or crew.is_away(slot) == away:
		return
	crew.set_away(slot, away, boat, cargo, phase == Phase.DOCK)
	events.append(SimEvent.create(SimEvent.Type.RELIEF, slot, 0.0 if away else 1.0, boat.position))


## Only one person is aboard (the others are ducks): the river is kinder to a boat like that.
func is_lone() -> bool:
	return crew.active_count() == 1


## A duck holds this oar: nobody's seat, a player who dropped out, a lone rower who got up.
func is_duck_at(seat: int) -> bool:
	var slot: int = seat_owner[seat]
	if slot < 0 or crew.is_away(slot) or phase != Phase.RIVER or not is_lone():
		return slot < 0 or crew.is_away(slot)
	return crew.members[slot].state != CrewMember.State.SEATED


## True when the duck at this seat has the bucket.
func is_duck_bailing(seat: int) -> bool:
	return is_duck_at(seat) and bots[seat].is_bailing()


func is_foggy() -> bool:
	return _fog >= 0


## Whether the rower at a seat sees the stumps ahead.
func sees(seat: int) -> bool:
	return (_fog < 0 or seat == wisp_seat) and not ArmSim.is_blind(self)


## Whether the ducks know the way: out of the fog, with the wisp, on the gentle river, or with
## somebody at the bow.
func sees_any_duck() -> bool:
	if ArmSim.is_blind(self):
		return is_lone()
	var seen: bool = _fog < 0 or seat_owner[wisp_seat] < 0 or crew.someone_at_bow()
	return seen or DifficultyDefs.ducks_guide(difficulty)


## Whether the player in a slot sees through the fog from the lookout perch.
func perched(slot: int) -> bool:
	return LegHazards.perched(self, slot)


## A player calls something (CallDefs.Call). The ducks obey; one of them takes the bucket.
func hear(slot: int, call: int) -> void:
	if slot < 0 or slot >= crew.members.size() or not CallDefs.is_order(call):
		return
	last_call = call
	last_call_tick = tick
	if phase == Phase.RIVER:
		calls += 1
	for seat: int in oars.size():
		if not is_duck_at(seat):
			continue
		if call != CallDefs.Call.BAIL:
			bots[seat].obey(call)
		elif bilge.level > 0.0:
			bots[seat].obey(call)
			duck_scoop[seat] = 0
			return


func contract_state() -> Contract.State:
	return Contract.state(contract, self)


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
	river.clock = float(tick)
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
	crew_log.read(crew.events)
	for event: SimEvent in cargo.events:
		if event.type == SimEvent.Type.CRATE_CRACK:
			cracks += 1
	cargo.events.clear()
	crew.events.clear()


func result() -> LegResult:
	return LegScoring.of(self)


## What this leg adds to the lifetime stats, see LegScoring.tally.
func tally() -> Dictionary:
	return LegScoring.tally(self)


func _new_bot(seat: int) -> RowBot:
	return RowBot.new(BoatSpec.seat_side(seat), RowBot.mood_for(seat, river.leg_index))


func _honks(inputs: Array[PlayerInput]) -> void:
	for member: CrewMember in crew.members:
		var input: PlayerInput = inputs[member.slot]
		if input.honk != member.last_honk:
			member.last_honk = input.honk
			honks += 1 if phase == Phase.RIVER else 0
			var loud: float = 1.0 if spec.has_horn else 0.0
			events.append(SimEvent.create(SimEvent.Type.HONK, member.slot, loud, boat.position))
			crew.pranks.startle(member, self)
			kits.honked(self)
			for bot: RowBot in bots:
				bot.shout()
			for crate: CrateState in cargo.crates:
				if CrateDefs.nature(crate.type) == CrateDefs.Nature.HOPS:
					crate.stress = minf(crate.stress + GOAT_STARTLE, 1.0)


func _step_dock(inputs: Array[PlayerInput]) -> void:
	crew.step(inputs, boat, river, cargo, true, Vector2.ZERO)
	if _dock_hand.is_leaving(self, inputs):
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
	kits.cast_off(self)
	mail.cast_off(cargo)
	phase = Phase.RIVER
	cast_off_ticks = -1
	boat.velocity = Vector2(0.9, 0.8)
	events.append(SimEvent.create(SimEvent.Type.CAST_OFF, -1, float(loaded), boat.position))


func _step_river(inputs: Array[PlayerInput]) -> void:
	river_ticks += 1
	river.notice(boat.position)
	_step_fog()
	stations.step(self, inputs)
	_step_oars(inputs)
	LegHazards.duck_buckets(self)
	var old_velocity: Vector2 = boat.velocity
	var old_turn: float = boat.turn_rate
	var old_heading: float = boat.heading
	boat.lone = is_lone()
	boat.helm = LegHazards.helm(self, inputs)
	boat.step(river, spec, _forces, _braces, cargo.aboard_mass() + bilge.mass())
	spun += wrapf(boat.heading - old_heading, -PI, PI)
	hull_lost += boat.damage
	bilge.add(boat.damage * Bilge.PER_DAMAGE + boat.landing * Bilge.PER_LANDING)
	bilge.add(DifficultyDefs.leak(difficulty) * BoatSim.DT)
	bilge.step()
	LegHazards.after_boat(self)
	# A net, a rope and a gate catch softly: they stop the boat, they do not sweep the deck.
	old_velocity -= boat.velocity
	arms.step(self)
	troubles.step(self, inputs)
	old_velocity += boat.velocity
	boat.hull = maxf(boat.hull - bilge.damage(), 0.0)
	var felt: float = WHIRL_KNOCK if boat.whirl > 0.0 else 1.0
	var knock: Vector2 = boat.direction_to_local(boat.velocity - old_velocity) * felt
	if boat.bump > BUMP_EVENT_SPEED:
		bumps += 1
		events.append(SimEvent.create(SimEvent.Type.BUMP, -1, boat.bump, boat.bump_point))
	if boat.went_over:
		falls += 1
		events.append(SimEvent.create(SimEvent.Type.FALLS, -1, 0.0, boat.position))
	if boat.landing > 0.0:
		events.append(SimEvent.create(SimEvent.Type.LAND, -1, boat.landing, boat.position))
		cargo.scatter(boat.landing * FALL_SCATTER, _rng, boat)
		crew.stun_standing(Vector2(0.0, 1.5))
	var spin: float = boat.turn_rate
	cargo.step(boat, river, spec, knock, spin, (spin - old_turn) * felt, bilge.grip())
	var parrot: int = CargoLife.step(cargo, boat, bilge, crew.standing_spots(), _rng, last_call)
	if parrot >= 0:
		_parrot_says(parrot)
	crew.step(inputs, boat, river, cargo, false, knock)
	kits.step(self)
	throws.step(self)
	mail.step(self, _rng)
	for event: SimEvent in crew.events:
		pulls += 1 if event.type == SimEvent.Type.PULL else 0
	rhythm.step()
	if next_bridge < river.bridges.size() and boat.position.y >= river.bridges[next_bridge]:
		next_bridge += 1
		crew.bonk_standing(boat, cargo)
		cargo.sweep_level(BRIDGE_SWEEP_LEVEL, boat)
	LegHazards.watch_contracts(self)
	_check_end()


## The parrot shouted: the ducks cannot tell it from a person, and nor can a careless crew.
func _parrot_says(call: int) -> void:
	last_call = call
	last_call_tick = tick
	for seat: int in oars.size():
		if is_duck_at(seat) and call != CallDefs.Call.BAIL:
			bots[seat].obey(call)


## Who sees what: at the edge of a fog bank the wisp picks a seat. With several players it
## goes around, a lone rower and the ducks take turns and a duck starts.
func _step_fog() -> void:
	var now: int = river.fog_at(boat.position.y + BoatSpec.HALF_LENGTH)
	if now < 0 and _fog >= 0 and river.fog_at(boat.position.y - BoatSpec.HALF_LENGTH) == _fog:
		now = _fog
	if now != _fog:
		_fog = now
		wisp_seat = -1
		if _fog >= 0:
			_wisp_turn += 1
			wisp_seat = _next_wisp_seat()
			_quack_in = QUACK_TICKS / 2
			_quack_last = -1
		events.append(SimEvent.create(SimEvent.Type.WISP, wisp_seat, 0.0, boat.position))
	elif _fog >= 0 and seat_owner[wisp_seat] >= 0 and crew.is_away(seat_owner[wisp_seat]):
		wisp_seat = _next_wisp_seat()
		events.append(SimEvent.create(SimEvent.Type.WISP, wisp_seat, 0.0, boat.position))
	if _fog >= 0 and is_duck_at(wisp_seat) and seat_owner[wisp_seat] < 0:
		_quack()


func _next_wisp_seat() -> int:
	var people: PackedInt32Array = PackedInt32Array()
	var ducks: PackedInt32Array = PackedInt32Array()
	for seat: int in seat_owner.size():
		if seat_owner[seat] < 0:
			ducks.append(seat)
		elif not crew.is_away(seat_owner[seat]):
			people.append(seat)
	if people.is_empty():
		return 0
	if people.size() == 1 and not ducks.is_empty() and _wisp_turn % 2 == 1:
		return ducks[(_wisp_turn / 2) % ducks.size()]
	return people[(_wisp_turn + river.leg_index) % people.size()]


## A duck with the wisp tells where the gap is. It never lies, it is a duck.
func _quack() -> void:
	_quack_in -= 1
	if _quack_in > 0:
		return
	var ahead: float = boat.position.y + QUACK_LOOK
	var way: float = boat.to_local(Vector2(river.lane_x_at(ahead), ahead)).x
	var call: int = CallDefs.Call.ROW
	if absf(way) > QUACK_OFFSET:
		call = CallDefs.Call.RIGHT if way > 0.0 else CallDefs.Call.LEFT
	if call == CallDefs.Call.ROW and call == _quack_last:
		_quack_in = QUACK_TICKS / 4
		return
	_quack_last = call
	_quack_in = QUACK_TICKS
	last_call = call
	last_call_tick = tick
	events.append(SimEvent.create(SimEvent.Type.QUACK, wisp_seat, float(call), boat.position))


func _step_oars(inputs: Array[PlayerInput]) -> void:
	var lead_started: bool = false
	var lead_bracing: bool = false
	var alone: bool = true
	for member: CrewMember in crew.members:
		alone = alone and member.state != CrewMember.State.SEATED
	# Ducks tell each other what they see, people have to say it.
	var guide: bool = DifficultyDefs.ducks_guide(difficulty)
	var steer: float = steer_hint() if sees_any_duck() else 0.0
	# Alone or on the gentle river the ducks wait for an open floe door by themselves; with
	# people at the oars somebody has to call stop.
	var hold: bool = (alone or guide) and LegHazards.floe_wait(self)
	for seat: int in oars.size():
		var oar: OarSim = oars[seat]
		var change: OarSim.Change = OarSim.Change.NONE
		var hands: int = DoubleOar.hands_on(self, seat)
		var driven: float = troubles.oar(seat)
		if driven != Trouble.FREE:
			change = oar.step(maxf(driven, 0.0), maxf(-driven, 0.0))
		elif not is_duck_at(seat) and (hands < 0 or not is_duck_at(hands)):
			var input: PlayerInput = _idle_input
			if hands >= 0 and not boat.is_airborne():
				input = inputs[seat_owner[hands]]
			var ease: float = DoubleOar.ease_of(self, seat, input)
			change = oar.step(input.row * ease, input.back * ease)
			if change == OarSim.Change.CRAB and hands != seat:
				# It was in the water when the other hand took it over.
				change = OarSim.Change.NONE
			lead_started = lead_started or change == OarSim.Change.STARTED
			lead_bracing = lead_bracing or oar.phase == OarSim.Phase.BRACE
		else:
			var bot: RowBot = bots[seat]
			bot.alone = alone
			bot.drum = spec.has_drum
			bot.drum_tick = tick
			bot.quiet = deeds.hanging or troubles.keeps_ducks_still(self)
			if hold and bot.order != CallDefs.Call.STOP:
				bot.obey(CallDefs.Call.STOP)
			if guide:
				# On the gentle river the ducks keep their heads.
				bot.focus = maxf(bot.focus, GUIDE_FOCUS)
			bot.beat_tick = river_ticks
			var ready: bool = oar.phase == OarSim.Phase.READY
			var power: float = bot.decide(lead_started, lead_bracing, steer, _rng, ready)
			change = oar.step(maxf(power, 0.0), maxf(-power, 0.0))
			var slip: RowBot.Slip = bots[seat].slip
			if slip != RowBot.Slip.NONE:
				events.append(SimEvent.create(SimEvent.Type.SLIP, seat, float(slip), boat.position))
		_oar_changed(seat, change)
		_forces[seat] = oar.force_factor() * DoubleOar.strength(self, seat)
		_forces[seat] *= troubles.strength(seat)
		_braces[seat] = oar.brace_factor()


func _oar_changed(seat: int, change: OarSim.Change) -> void:
	var oar: OarSim = oars[seat]
	var at: Vector2 = boat.to_world(BoatSpec.seat_position(seat) * Vector2(2.4, 1.0))
	match change:
		OarSim.Change.STARTED:
			events.append(SimEvent.create(SimEvent.Type.STROKE, seat, float(oar.direction), at))
			oar.boost = spec.off_beat
			if oar.direction < 0 and not is_duck_at(seat):
				back_strokes += 1
			var partner: int = -1
			if DoubleOar.is_double(self, seat):
				oar.boost = OarSim.SYNC_BOOST if kits.is_one_two() else 1.0
			else:
				partner = rhythm.stroke_started(seat, tick)
			LegHazards.rock(self, seat, partner >= 0 or DoubleOar.is_double(self, seat))
			LegHazards.push_off(self, seat)
			var rower: int = DoubleOar.rower_of(self, seat)
			crew_log.add(CrewLog.Stat.STROKES, rower)
			if partner >= 0:
				crew_log.add(CrewLog.Stat.SYNCED, rower)
				crew_log.add(
					CrewLog.Stat.SYNCED, -1 if is_duck_at(partner) else seat_owner[partner]
				)
				oar.boost = OarSim.sync_boost(rhythm.streak)
				oars[partner].boost = oar.boost
				events.append(
					SimEvent.create(SimEvent.Type.SYNC, seat, float(rhythm.streak), boat.position)
				)
		OarSim.Change.ENDED when not DoubleOar.is_double(self, seat):
			rhythm.stroke_ended(seat)
		OarSim.Change.CRAB:
			crabs += 1
			crew_log.add(CrewLog.Stat.CRABS, DoubleOar.rower_of(self, seat))
			events.append(SimEvent.create(SimEvent.Type.CRAB, seat, 0.0, at))


func _check_end() -> void:
	if boat.hull <= 0.0 and kits.sinks(self):
		_finish(LegResult.Outcome.SUNK, SimEvent.Type.SUNK)
	elif boat.position.y >= river.finish_y():
		_finish(LegResult.Outcome.DELIVERED, SimEvent.Type.FINISH)
	elif float(river_ticks) > float(par_ticks()) * LATE_FACTOR:
		_finish(LegResult.Outcome.LATE, SimEvent.Type.SUNK)


func _finish(new_outcome: LegResult.Outcome, event_type: int) -> void:
	outcome = new_outcome
	phase = Phase.DONE
	events.append(SimEvent.create(event_type, -1, 0.0, boat.position))
