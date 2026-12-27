class_name StationPilot
extends RefCounted
## What an AutoPilot does at the four places of the boat: who gets up, for what, and when they sit
## down again. Every pilot finds out for itself from the leg, in the same way, so a crew of them
## agrees without a word, like people who know each other. Whoever shares a bench takes turns.

## The two of a bench change after so long (ticks), and nobody goes for less than STAY.
const TURN: int = 20 * LegSim.TICKS_PER_SECOND
const STAY: int = 60
const THINK: int = 8
const ARRIVE: float = 0.28
## Water at which somebody goes to the pump, and when it is good enough.
const WET: float = 0.22
const DRY: float = 0.04
## How far ahead a fall, a rock and a crate in the river call for somebody (m).
const FALL_AHEAD: float = 15.0
const ROCK_AHEAD: float = 11.0
const ROCK_ASIDE: float = 3.2
const CRATE_NEAR: float = 9.0
const BORED: float = 0.55
## The river bends this much (LegSim.steer_hint) for a hand at the tiller.
const BEND: float = 0.22

var slot: int = 0
var input: PlayerInput
## Only runs to the pump, and late: a crew that was told nothing.
var is_clueless: bool = false
## Never gets up, to measure what the places are worth.
var is_off: bool = false
var job: Station.Job = Station.Job.NONE

var _stay: int = 0
var _wait: int = 0


func _init(new_slot: int, new_input: PlayerInput) -> void:
	slot = new_slot
	input = new_input


func clear() -> void:
	job = Station.Job.NONE
	_stay = 0
	_wait = 0


## True while this one is busy away from the oar: the input is filled in.
func act(leg: LegSim, me: CrewMember) -> bool:
	if is_off or leg.phase != LegSim.Phase.RIVER or me.state > CrewMember.State.STANDING:
		return false
	_shout(leg)
	if leg.crew.active_count() < 2:
		return false
	_stay = maxi(_stay - 1, 0)
	if leg.tick % THINK == slot or job == Station.Job.NONE and _stay == 0:
		var next: Station.Job = _wanted(leg)
		var is_urgent: bool = next == Station.Job.CARGO or next == Station.Job.PUMP
		is_urgent = is_urgent or next != Station.Job.NONE and next == _big_job(leg)
		if next != job and (_stay == 0 or is_urgent):
			job = next
			_stay = STAY if next != Station.Job.NONE else STAY / 2
	if _wait > 0:
		_wait -= 1
		return job != Station.Job.NONE
	if job == Station.Job.NONE:
		return false
	if me.state == CrewMember.State.SEATED:
		input.press_interact()
		_wait = 4
	elif me.held >= 0:
		_put_down(leg, me)
	else:
		_work(leg, me)
	return true


## With a circus aboard the first one honks where there is room to hop.
func _shout(leg: LegSim) -> void:
	if slot > 0 or leg.tick % THINK != 0 or not leg.kits.has(KitDefs.Kit.CIRCUS, 3):
		return
	if StageDefs.rule(leg.river.stage) == StageDefs.Rule.HUSH:
		return
	if leg.kits.hop_in == 0 and not _rock_ahead(leg) and not _fall_ahead(leg):
		input.press_honk()


func _work(leg: LegSim, me: CrewMember) -> void:
	var spot: Vector2 = _spot(leg)
	var way: Vector2 = spot - me.position
	if way.length() > ARRIVE and Station.place_of(me.position, _crates(leg)) != job:
		_walk(leg, way)
		return
	match job:
		Station.Job.TILLER:
			input.row = 1.0
			input.move = Vector2(clampf(leg.steer_hint() * 1.5, -1.0, 1.0), 0.0)
		Station.Job.POLE:
			# In open water the lookout only looks.
			var reach: float = StationSim.pole_reach(leg.spec)
			var boat: BoatSim = leg.boat
			var here: Vector2 = boat.to_world(me.position)
			var place: Vector2 = PolePush.target(leg.river, boat.position, boat.heading, reach)
			var crate: CrateState = leg.cargo.nearest(CrateState.Zone.WATER, here, reach)
			var is_big: bool = _big_job(leg) == Station.Job.POLE
			input.row = 1.0 if is_big or place != Vector2.INF or crate != null else 0.0
		_:
			input.row = 1.0


## A crate from the hook goes to the others, not back into the river.
func _put_down(leg: LegSim, me: CrewMember) -> void:
	if absf(me.position.y) > 1.7:
		_walk(leg, Vector2(0.0, signf(me.position.y) * 1.2) - me.position)
		return
	input.press_grab()
	_wait = 4


func _walk(leg: LegSim, way: Vector2) -> void:
	var world: Vector2 = leg.boat.right() * way.x + leg.boat.forward() * way.y
	world = world.normalized() if way.length() > 0.4 else world * 2.0
	input.move = Vector2(world.x, -world.y)


func _spot(leg: LegSim) -> Vector2:
	if job != Station.Job.CARGO:
		return Station.spot_of(job)
	# In front of the crates for the bow bench, behind them for the stern.
	var from: float = 1.0 if slot >= 2 else -1.0
	var crate: CrateState = _bored(leg)
	if crate != null:
		return Vector2(crate.position.x, clampf(crate.position.y + 0.9 * from, -1.9, 1.9))
	return Vector2(0.0, 1.2 * from)


## Which place needs this one now.
func _wanted(leg: LegSim) -> Station.Job:
	if is_clueless:
		var is_last: bool = slot == leg.player_count() - 1 and not leg.seat_owner.has(-1)
		return Station.Job.PUMP if is_last and _is_wet(leg, WET * 2.2) else Station.Job.NONE
	var big: Station.Job = _big_job(leg)
	if big != Station.Job.NONE and _is_for_me(leg, big):
		return big
	if not _is_my_turn(leg):
		return Station.Job.NONE
	if leg.crew.active_count() == 3 and slot == 2:
		# Alone on the bow bench: that is where the pole is.
		return _at_the_bow(leg)
	if leg.crew.active_count() == 4:
		return _at_the_stern(leg) if slot < 2 else _at_the_bow(leg)
	return _anywhere(leg)


## What nothing else than one place of the boat helps against now: the cake burns, the tub hangs on
## its hook, a door is shut, and beavers where nobody may honk.
static func _big_job(leg: LegSim) -> Station.Job:
	for trouble: Trouble in leg.troubles.active:
		var now: TroubleRecord = trouble.now
		var is_here: bool = now.phase == TroubleRecord.Phase.HERE
		match now.kind:
			TroubleDefs.Kind.WEDDING:
				if is_here and now.count > 0:
					return Station.Job.PUMP
			TroubleDefs.Kind.REGATTA:
				if now.phase == TroubleRecord.Phase.BUSY:
					return Station.Job.POLE
			TroubleDefs.Kind.BELL:
				if is_here:
					return Station.Job.POLE
			TroubleDefs.Kind.BEAVERS:
				var is_hushed: bool = StageDefs.rule(leg.river.stage) == StageDefs.Rule.HUSH
				if is_here and is_hushed and now.goods == TroubleRecord.NOBODY:
					return Station.Job.PUMP
	return Station.Job.NONE


## The one who stands there already, else one of the bench beside it, taking turns.
func _is_for_me(leg: LegSim, wanted: Station.Job) -> bool:
	for member: CrewMember in leg.crew.members:
		if member.job == wanted and member.slot != slot:
			return false
	if leg.crew.active_count() < 4:
		var last: int = -1
		for member: CrewMember in leg.crew.members:
			last = member.slot if member.state != CrewMember.State.AWAY else last
		return slot == last
	return _is_my_turn(leg) and (slot >= 2) == (wanted == Station.Job.POLE)


## Two or three aboard: whoever is free goes where it matters most.
func _anywhere(leg: LegSim) -> Station.Job:
	if _is_wet(leg, WET * 1.3):
		return Station.Job.PUMP
	if _fall_ahead(leg) or _bored(leg) != null or _is_wild(leg):
		return Station.Job.CARGO
	if leg.crew.active_count() == 2:
		return Station.Job.POLE if _crate_swims(leg) else Station.Job.NONE
	if leg.crew.active_count() == 3:
		if absf(leg.steer_hint()) > BEND * 2.0:
			return Station.Job.TILLER
	return Station.Job.NONE


func _at_the_stern(leg: LegSim) -> Station.Job:
	if _is_wet(leg, WET):
		return Station.Job.PUMP
	if absf(leg.steer_hint()) > BEND:
		return Station.Job.TILLER
	if leg.kits.has(KitDefs.Kit.TINKER, 2) and leg.boat.hull < leg.spec.hull_max * 0.85:
		return Station.Job.PUMP
	return Station.Job.NONE


func _at_the_bow(leg: LegSim) -> Station.Job:
	if _fall_ahead(leg) or _is_wild(leg):
		return Station.Job.CARGO
	if _crate_swims(leg) or _rock_ahead(leg) or leg.is_foggy():
		return Station.Job.POLE
	if _bored(leg) != null:
		return Station.Job.CARGO
	return Station.Job.NONE


## Two of a bench change; with an empty or a duck's place beside it there is nobody to change with.
func _is_my_turn(leg: LegSim) -> bool:
	var mate: int = DoubleOar.mate_of(slot)
	if mate >= leg.player_count() or leg.crew.is_away(mate):
		# The oar would lie idle: only with a duck beside it, or while two others row.
		return mate < leg.oars.size() or leg.crew.active_count() == 3
	return (leg.river_ticks / TURN + slot / 2 + slot) % 2 == 0


func _is_wet(leg: LegSim, from: float) -> bool:
	return leg.bilge.level > (DRY if job == Station.Job.PUMP else from)


static func _fall_ahead(leg: LegSim) -> bool:
	if leg.boat.is_airborne():
		return true
	for fall: float in leg.river.falls:
		if fall > leg.boat.position.y and fall - leg.boat.position.y < FALL_AHEAD:
			return true
	return false


## White water between the rocks: the boat is steered from the stern, the crates need arms.
static func _is_wild(leg: LegSim) -> bool:
	return leg.river.arm_at(leg.boat.position) == RiverFork.Arm.SHORT_CUT


static func _rock_ahead(leg: LegSim) -> bool:
	var bow: Vector2 = leg.boat.to_world(PolePush.BOW)
	var river: River = leg.river
	var index: int = river.first_rock_at(bow.y - 2.0)
	while index < river.rocks.size() and river.rocks[index].y < bow.y + ROCK_AHEAD:
		if absf(river.rocks[index].x - bow.x) < ROCK_ASIDE + river.rocks[index].z:
			return true
		index += 1
	return not river.floes_near(bow.y, 4.0).is_empty()


static func _crate_swims(leg: LegSim) -> bool:
	return (
		leg.cargo.nearest(CrateState.Zone.WATER, leg.boat.to_world(PolePush.BOW), CRATE_NEAR)
		!= null
	)


## An animal that is about to do something.
static func _bored(leg: LegSim) -> CrateState:
	for crate: CrateState in leg.cargo.crates:
		if crate.zone == CrateState.Zone.DECK and crate.stress > BORED:
			if ErrandDefs.is_animal(crate.type):
				return crate
	return null


func _crates(leg: LegSim) -> PackedVector2Array:
	return Station.crates_of(leg.cargo)
