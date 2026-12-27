class_name ErrandSim
extends RefCounted
## The secret errands of one leg: who has which, and how far it is. Lives on the captain's machine
## only. It watches the leg and never changes it. Nothing in here may go into the voyage state or
## a snapshot: a guest hears of the own errand by a packet of its own (NetWire.Message.LETTER).

const NONE: int = -1
const SECOND: int = LegSim.TICKS_PER_SECOND
## Praise counts so long after a knock (ticks).
const APPLAUSE: int = 150
## A friend honks back within this time (ticks).
const ANSWER: int = 60
## The river bends this much (steer_hint) for a wrong call to be wrong.
const BEND: float = 0.3
## After a stop call the crew has so long to lift the oars before the seconds count.
const STOP_WINDOW: int = 270

## Per slot the errand, NONE without one.
var errands: PackedInt32Array = PackedInt32Array()
## Per slot how much of ErrandDefs.GOALS is done. Seconds are counted in ticks.
var progress: PackedInt32Array = PackedInt32Array()
var done: PackedByteArray = PackedByteArray()

var _held: PackedInt32Array = PackedInt32Array()
var _zones: PackedByteArray = PackedByteArray()
var _seated: PackedInt32Array = PackedInt32Array()
## Fell in and nobody has helped since.
var _alone_in: PackedByteArray = PackedByteArray()
var _bridge: int = 0
var _knocked_at: int = -1000
var _honked_at: PackedInt32Array = PackedInt32Array()
var _stop_at: PackedInt32Array = PackedInt32Array()


func _init(players: int = 0) -> void:
	fit(players)


## Room for a player who joined: no errand on this leg.
func fit(players: int) -> void:
	while errands.size() < players:
		errands.append(NONE)
		progress.append(0)
		done.append(0)
		_held.append(-1)
		_seated.append(-1)
		_alone_in.append(0)
		_honked_at.append(-1000)
		_stop_at.append(-100000)


func give(slot: int, errand: int) -> void:
	errands[slot] = errand


func has(slot: int) -> bool:
	return slot >= 0 and slot < errands.size() and errands[slot] != NONE


func is_done(slot: int) -> bool:
	return has(slot) and done[slot] == 1


func holders() -> PackedInt32Array:
	var found: PackedInt32Array = PackedInt32Array()
	for slot: int in errands.size():
		if has(slot):
			found.append(slot)
	return found


## Whole steps done, as the letter shows them: times or seconds.
func steps(slot: int) -> int:
	if not has(slot):
		return 0
	var goal: int = ErrandDefs.GOALS[errands[slot]]
	if done[slot] == 1:
		return goal
	var part: int = progress[slot]
	return mini(part / SECOND if ErrandDefs.is_timed(errands[slot]) else part, goal)


## True when an errand can be done on this leg by this crew.
static func fits(errand: int, leg: LegSim, people: int) -> bool:
	if people < ErrandDefs.CREW[errand]:
		return false
	match errand:
		ErrandDefs.Errand.UNDER_BRIDGE:
			return not leg.river.bridges.is_empty()
		ErrandDefs.Errand.PET_SWIM:
			for crate: CrateState in leg.cargo.crates:
				if ErrandDefs.is_animal(crate.type):
					return leg.cargo.from_dock() >= ErrandDefs.SPARE_CRATES
			return false
		ErrandDefs.Errand.OVERBOARD:
			return leg.cargo.from_dock() >= ErrandDefs.SPARE_CRATES
		ErrandDefs.Errand.HAT:
			return leg.crew.pranks.bare.count(0) >= 2
		ErrandDefs.Errand.BRIBE:
			var is_rich: bool = leg.cargo.from_dock() >= ErrandDefs.SPARE_CRATES
			return is_rich and not leg.river.troubles.is_empty()
		ErrandDefs.Errand.SOLO:
			return leg.river.has_trouble(TroubleDefs.Kind.TROLL)
		ErrandDefs.Errand.BITTEN:
			return leg.river.has_trouble(TroubleDefs.Kind.GOOSE)
		ErrandDefs.Errand.SIGNPOST:
			return not leg.river.forks.is_empty()
	return true


## A call somebody made, before the ducks obey it.
func heard(slot: int, call: int, leg: LegSim) -> void:
	if not has(slot) or leg.phase != LegSim.Phase.RIVER:
		return
	if errands[slot] == ErrandDefs.Errand.WRONG_WAY:
		var bend: float = leg.steer_hint()
		var left: bool = call == CallDefs.Call.LEFT and bend > BEND
		var right: bool = call == CallDefs.Call.RIGHT and bend < -BEND
		if left or right:
			_add(slot)
	elif errands[slot] == ErrandDefs.Errand.NICE and call == CallDefs.Call.NICE:
		if leg.tick - _knocked_at <= APPLAUSE:
			_add(slot)
	elif errands[slot] == ErrandDefs.Errand.STANDSTILL and call == CallDefs.Call.STOP:
		_stop_at[slot] = leg.tick
		progress[slot] = 0


## One tick, after the leg has made it.
func watch(leg: LegSim) -> void:
	if errands.size() < leg.crew.members.size():
		fit(leg.crew.members.size())
	for event: SimEvent in leg.events:
		_read(event, leg)
	var under: bool = leg.next_bridge > _bridge
	_bridge = leg.next_bridge
	for member: CrewMember in leg.crew.members:
		_look_at(member, leg, under)
	_zones.resize(leg.cargo.crates.size())
	for crate: CrateState in leg.cargo.crates:
		_zones[crate.id] = crate.zone


func _look_at(member: CrewMember, leg: LegSim, under: bool) -> void:
	var slot: int = member.slot
	var sits: bool = member.state == CrewMember.State.SEATED
	if sits and _seated[slot] < 0:
		_seated[slot] = leg.tick
	elif not sits:
		_seated[slot] = -1
	_held[slot] = member.held
	if not has(slot) or leg.phase != LegSim.Phase.RIVER:
		return
	var stands: bool = member.state == CrewMember.State.STANDING and member.stun <= 0
	match errands[slot]:
		ErrandDefs.Errand.UNDER_BRIDGE:
			if under and member.state == CrewMember.State.SWIMMING:
				_add(slot)
		ErrandDefs.Errand.NAP:
			_time(slot, sits)
		ErrandDefs.Errand.CASTAWAY:
			_time(slot, member.state == CrewMember.State.SWIMMING)
		ErrandDefs.Errand.FIGUREHEAD:
			_time(slot, stands and CrewMotion.is_at_bow(member.position))
		ErrandDefs.Errand.CUDDLE:
			_time(slot, stands and member.held >= 0)
		ErrandDefs.Errand.STARE:
			_time(slot, stands and _stares(member, leg.crew))
		ErrandDefs.Errand.STANDSTILL:
			_time(slot, leg.tick - _stop_at[slot] < STOP_WINDOW)


## In front of a rower, close, and looking at them.
func _stares(member: CrewMember, crew: CrewSim) -> bool:
	for friend: CrewMember in crew.members:
		var way: Vector2 = friend.position - member.position
		if friend == member or friend.state != CrewMember.State.SEATED or way.length() > 1.8:
			continue
		if way.normalized().dot(member.facing_vector()) > 0.7:
			return true
	return false


func _read(event: SimEvent, leg: LegSim) -> void:
	var who: int = event.who
	match event.type:
		SimEvent.Type.CAST_OFF:
			_cast_off(leg)
		SimEvent.Type.STROKE:
			_stroke(who, event.value, leg)
		SimEvent.Type.BUMP:
			_knocked_at = leg.tick
		SimEvent.Type.HONK:
			_honk(who, leg.tick)
		SimEvent.Type.BAIL:
			if who < SimEvent.DUCK:
				_count(who, ErrandDefs.Errand.BUCKET)
		SimEvent.Type.SPLASH:
			_alone_in[who] = 1
		SimEvent.Type.RESCUE:
			_alone_in[who] = 0
		SimEvent.Type.PULL:
			_alone_in[who] = 0
			# Helpless enough for somebody to get up for it: that is all it takes.
			if has(who) and errands[who] == ErrandDefs.Errand.CASTAWAY:
				done[who] = 1
		SimEvent.Type.CLIMB:
			if _alone_in[who] == 1:
				_count(who, ErrandDefs.Errand.BATH)
		SimEvent.Type.GRAB:
			var held: int = leg.crew.members[who].held
			if held >= 0 and held < _zones.size() and _zones[held] == CrateState.Zone.WATER:
				_count(who, ErrandDefs.Errand.FISHER)
		SimEvent.Type.PLACE:
			if is_equal_approx(event.value, Incident.OVER_THE_RAIL):
				_count(who, ErrandDefs.Errand.OVERBOARD)
				if _held[who] >= 0 and ErrandDefs.is_animal(leg.cargo.crates[_held[who]].type):
					_count(who, ErrandDefs.Errand.PET_SWIM)
		SimEvent.Type.PRANK:
			_prank(event)
		SimEvent.Type.TROUBLE:
			_trouble(event, leg)
		SimEvent.Type.CATCH:
			var end: ThrowSim.End = ThrowSim.end_of(event.value)
			if end == ThrowSim.End.FRIEND or end == ThrowSim.End.HEAD:
				_count(who, ErrandDefs.Errand.PASS)
		SimEvent.Type.SIGNPOST:
			for slot: int in errands.size():
				_count(slot, ErrandDefs.Errand.SIGNPOST)
		SimEvent.Type.FINISH:
			for member: CrewMember in leg.crew.members:
				if member.state == CrewMember.State.STANDING:
					_count(member.slot, ErrandDefs.Errand.ON_FOOT)
				if leg.crew.pranks.wears_other(member.slot):
					_count(member.slot, ErrandDefs.Errand.HAT)


## The last one down, also when the boat did not wait and sat them down itself.
func _cast_off(leg: LegSim) -> void:
	var last: int = -1
	for member: CrewMember in leg.crew.members:
		if member.state != CrewMember.State.AWAY:
			last = maxi(last, _seated[member.slot] if _seated[member.slot] >= 0 else leg.tick)
	for member: CrewMember in leg.crew.members:
		var sat: int = _seated[member.slot] if _seated[member.slot] >= 0 else leg.tick
		if member.state != CrewMember.State.AWAY and sat == last:
			_count(member.slot, ErrandDefs.Errand.LAST_SEAT)


func _stroke(seat: int, way: float, leg: LegSim) -> void:
	for slot: int in errands.size():
		if errands[slot] == ErrandDefs.Errand.STANDSTILL and done[slot] == 0:
			progress[slot] = 0
	if leg.is_duck_at(seat) or leg.phase != LegSim.Phase.RIVER:
		return
	var rower: int = leg.seat_owner[seat]
	if not has(rower) or done[rower] == 1:
		return
	if errands[rower] == ErrandDefs.Errand.NAP:
		progress[rower] = 0
	elif errands[rower] == ErrandDefs.Errand.BACKWARDS:
		if way < 0.0:
			_add(rower)
		else:
			progress[rower] = 0


## Somebody honked: it may be the answer to a holder of the chorus.
func _honk(who: int, now: int) -> void:
	for slot: int in errands.size():
		if slot == who or errands[slot] != ErrandDefs.Errand.CHORUS:
			continue
		if now - _honked_at[slot] <= ANSWER:
			_honked_at[slot] = -1000
			_add(slot)
	if who >= 0 and who < _honked_at.size():
		_honked_at[who] = now


func _prank(event: SimEvent) -> void:
	var by: int = Pranks.author_of(event.value)
	match Pranks.trick_of(event.value):
		Pranks.Trick.EAR:
			_count(by, ErrandDefs.Errand.EAR)
		Pranks.Trick.HEAD:
			_count(by, ErrandDefs.Errand.HEAD)


func _trouble(event: SimEvent, leg: LegSim) -> void:
	var kind: int = Trouble.kind_of(event.value)
	var beat: Trouble.Beat = Trouble.beat_of(event.value)
	var who: int = Trouble.who_of(event.who)
	if beat == Trouble.Beat.PLEASED:
		var trouble: Trouble = leg.troubles.find(kind)
		# A song pleases as well, but it is no bribe.
		if trouble != null and trouble.now.goods >= 0:
			_count(Trouble.by_of(event.who), ErrandDefs.Errand.BRIBE)
	elif kind == TroubleDefs.Kind.TROLL and beat == Trouble.Beat.SLIP:
		_count(who, ErrandDefs.Errand.SOLO)
	elif kind == TroubleDefs.Kind.GOOSE and beat in [Trouble.Beat.HURT, Trouble.Beat.SLIP]:
		_count(who, ErrandDefs.Errand.BITTEN)


## One more when the slot has this errand.
func _count(slot: int, errand: int) -> void:
	if slot >= 0 and slot < errands.size() and errands[slot] == errand:
		_add(slot)


func _add(slot: int) -> void:
	if done[slot] == 1:
		return
	progress[slot] += 1
	if progress[slot] >= ErrandDefs.GOALS[errands[slot]]:
		done[slot] = 1


## Seconds without a break.
func _time(slot: int, goes_on: bool) -> void:
	if done[slot] == 1:
		return
	progress[slot] = progress[slot] + 1 if goes_on else 0
	if progress[slot] >= ErrandDefs.GOALS[errands[slot]] * SECOND:
		done[slot] = 1
