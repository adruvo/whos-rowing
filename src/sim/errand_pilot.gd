class_name ErrandPilot
extends AutoPilot
## An AutoPilot with a secret: it does its errand somewhere on the leg and rows like the others in
## between. For automated playtests, films and measuring how often an errand can be done. It also
## honks back, lifts its oar when somebody calls stop, and points at somebody in the court.

## Where the errand begins, as a share of the river.
const EARLIEST: float = 0.12
const LATEST: float = 0.5
## Nobody plays about longer than this at a time (ticks), then the oar calls.
const PATIENCE: int = 900
const BREAK: int = 150
## Metres before a bridge or the finish to get up.
const GET_UP: float = 9.0
## Nobody leaves the oar with white water this close ahead (m), nor waits for calm water for ever.
const LOOK_AHEAD: float = 24.0
const LATE: float = 0.75

var errand: int = ErrandSim.NONE
var is_done: bool = false
## Calls something (call): the voyage hears it like the call of a player.
var say: Callable = Callable()

var _dice: SimRng
var _start: float = 0.0
var _busy: int = 0
var _pause: int = 0
var _called: int = 0
var _honk_in: int = -1
var _honk_wait: int = 0
var _heeds: bool = true
var _pressed_at: int = -1000
## Ticks until this one gets up for a friend in the water, -1 with nobody in it.
var _pity: int = -1


func _init(new_slot: int = 0, seed_value: int = 1, new_sloppy: float = 0.0) -> void:
	super(new_slot, seed_value, new_sloppy)
	_dice = SimRng.new(seed_value * 31 + new_slot * 977 + 5)


## A new leg with what the letter says.
func take(new_errand: int) -> void:
	errand = new_errand
	is_done = false
	_start = _dice.range_float(EARLIEST, LATEST)
	_busy = 0
	_pause = 0


func step(leg: LegSim) -> PlayerInput:
	_answer_honks(leg)
	if _helps(leg) or _waits_in_water(leg):
		return input
	if errand == ErrandSim.NONE or is_done or not _plays(leg):
		super.step(leg)
		if leg.phase == LegSim.Phase.RIVER and _hears_stop(leg):
			input.row = 0.0
			input.back = 0.0
		return input
	input.row = 0.0
	input.back = 0.0
	input.move = Vector2.ZERO
	var me: CrewMember = leg.crew.members[slot]
	if leg.phase == LegSim.Phase.DOCK:
		return input
	_busy += 1
	if _busy > PATIENCE:
		_busy = 0
		_pause = BREAK
	_play(leg, me)
	return input


## A friend in the water: most of the time somebody gets up and pulls them out.
func _helps(leg: LegSim) -> bool:
	var friend: int = _friend_in(leg, CrewMember.State.SWIMMING)
	if friend < 0 or leg.phase != LegSim.Phase.RIVER:
		_pity = -1
		return false
	if _pity < 0:
		_pity = _dice.range_int(20, 60) if _dice.chance(0.6) else 100000
	_pity -= 1
	var me: CrewMember = leg.crew.members[slot]
	var there: Vector2 = leg.crew.members[friend].position
	var near: bool = there.distance_to(leg.boat.position) < CrewSim.PULL_REACH + 3.0
	if _pity > 0 or not near or me.state > CrewMember.State.STANDING:
		return false
	_pity = 1
	input.row = 0.0
	input.back = 0.0
	input.move = Vector2.ZERO
	if me.state == CrewMember.State.SEATED:
		_press_interact(leg)
	elif there.distance_to(leg.boat.to_world(me.position)) < CrewSim.PULL_REACH:
		_press_grab(leg)
	return true


## The castaway keeps close to the boat and does not climb in.
func _waits_in_water(leg: LegSim) -> bool:
	var me: CrewMember = leg.crew.members[slot]
	if errand != ErrandDefs.Errand.CASTAWAY or is_done or me.state != CrewMember.State.SWIMMING:
		return false
	input.row = 0.0
	input.move = Vector2.ZERO
	var local: Vector2 = leg.boat.to_local(me.position)
	if CrewMotion.is_at_hull(local * 0.9):
		_walk_world(-leg.boat.forward())
	elif local.length() > 5.4:
		_walk_world(leg.boat.position - me.position)
	return true


## At whom a bot points in the court: rather at whoever did it, sometimes at the wrong one. state:
## CourtSim.to_state(), the same a guest sees.
static func suspect_of(state: Dictionary, me: int, dice: SimRng) -> int:
	var here: Array = state.get("away", [])
	var weights: PackedFloat32Array = PackedFloat32Array()
	var suspects: PackedInt32Array = PackedInt32Array()
	for slot: int in here.size():
		if slot != me and not VoyageState.is_set(state, "away", slot):
			suspects.append(slot)
			weights.append(0.4)
	suspects.append(CourtSim.DUCK)
	weights.append(0.35)
	for picture: Array in state.get("pictures", []):
		var who: int = picture[1]
		var by: int = picture[2]
		for index: int in suspects.size():
			weights[index] += 1.0 if suspects[index] == who else 0.0
			weights[index] += 2.0 if suspects[index] == by else 0.0
	return suspects[dice.weighted_index(weights)]


## True while the errand comes before the oar.
func _plays(leg: LegSim) -> bool:
	var me: CrewMember = leg.crew.members[slot]
	if leg.phase == LegSim.Phase.DOCK:
		return errand == ErrandDefs.Errand.LAST_SEAT and _waits_at_dock(leg, me)
	if leg.phase != LegSim.Phase.RIVER or me.state > CrewMember.State.STANDING:
		return false
	if _pause > 0:
		_pause -= 1
		return false
	var at: float = leg.boat.position.y
	var plays: bool = leg.progress() > _start and (_busy > 0 or _is_calm(leg))
	match errand:
		ErrandDefs.Errand.LAST_SEAT:
			plays = false
		ErrandDefs.Errand.NICE:
			# Not a stroke is lost for it.
			_praise(leg)
			plays = false
		ErrandDefs.Errand.ON_FOOT:
			plays = leg.river.finish_y() - at < GET_UP
		ErrandDefs.Errand.UNDER_BRIDGE:
			var next: int = leg.next_bridge
			plays = next < leg.river.bridges.size() and leg.river.bridges[next] - at < GET_UP
		ErrandDefs.Errand.HAT:
			plays = plays and not leg.crew.pranks.wears_other(slot)
		ErrandDefs.Errand.BRIBE:
			plays = _guest(leg, TroubleDefs.Kind.NONE) != null
		ErrandDefs.Errand.SOLO:
			plays = _guest(leg, TroubleDefs.Kind.TROLL) != null
		ErrandDefs.Errand.SIGNPOST:
			_argue(leg)
			plays = false
		ErrandDefs.Errand.BITTEN:
			plays = _guest(leg, TroubleDefs.Kind.GOOSE) != null
	return plays


## Somebody who makes trouble right now, of any kind for NONE.
func _guest(leg: LegSim, kind: int) -> TroubleRecord:
	for trouble: Trouble in leg.troubles.active:
		var is_wanted: bool = kind == TroubleDefs.Kind.NONE or trouble.now.kind == kind
		if is_wanted and trouble.now.phase == TroubleRecord.Phase.HERE:
			return trouble.now
	return null


## People look where they are going before they play the fool.
func _is_calm(leg: LegSim) -> bool:
	if leg.progress() > LATE:
		return true
	var river: River = leg.river
	var here: float = leg.boat.position.y
	for step: int in 7:
		var kind: int = river.kind_at(here + LOOK_AHEAD * float(step) / 6.0)
		if not kind in [RiverDefs.Seg.CALM, RiverDefs.Seg.FOG, RiverDefs.Seg.BRIDGE]:
			return false
	return true


func _waits_at_dock(leg: LegSim, me: CrewMember) -> bool:
	if me.state != CrewMember.State.STANDING or me.held >= 0 or leg.dock_ticks_left < 60:
		return false
	if leg.cargo.aboard_count() < DockHand.ENOUGH and leg.cargo.count_in(CrateState.Zone.DOCK) > 0:
		return false
	return _friend_in(leg, CrewMember.State.STANDING) >= 0


func _friend_in(leg: LegSim, state: CrewMember.State) -> int:
	for friend: CrewMember in leg.crew.members:
		if friend.slot != slot and friend.state == state:
			return friend.slot
	return -1


func _play(leg: LegSim, me: CrewMember) -> void:
	match errand:
		ErrandDefs.Errand.NAP:
			return
		ErrandDefs.Errand.BACKWARDS:
			_row_backwards(leg, me)
		ErrandDefs.Errand.WRONG_WAY:
			_call_wrong(leg)
		ErrandDefs.Errand.STANDSTILL:
			_call_stop()
		ErrandDefs.Errand.CHORUS:
			_honk_wait -= 1
			if _honk_wait <= 0:
				input.press_honk()
				_honk_wait = 70
		ErrandDefs.Errand.SOLO:
			_honk_wait -= 1
			var turn: int = _guest(leg, TroubleDefs.Kind.TROLL).who
			if _honk_wait <= 0 and turn >= 0 and turn != slot:
				input.press_honk()
				_honk_wait = 40
		_:
			if me.state == CrewMember.State.SEATED:
				_press_interact(leg)
			else:
				_play_on_foot(leg, me)


func _play_on_foot(leg: LegSim, me: CrewMember) -> void:
	match errand:
		ErrandDefs.Errand.HAT, ErrandDefs.Errand.EAR, ErrandDefs.Errand.STARE:
			_go_to_friend(leg, me, _friend_in(leg, CrewMember.State.SEATED))
		ErrandDefs.Errand.HEAD:
			if me.held < 0:
				_fetch(leg, me, false)
			else:
				_go_to_friend(leg, me, _friend_in(leg, CrewMember.State.SEATED))
		ErrandDefs.Errand.PASS:
			if me.held < 0:
				_fetch(leg, me, false)
			else:
				_throw_to(leg, me, _friend_in(leg, CrewMember.State.SEATED))
		ErrandDefs.Errand.BITTEN:
			var lady: TroubleRecord = _guest(leg, TroubleDefs.Kind.GOOSE)
			var before: Vector2 = lady.place + Vector2(sin(lady.way), cos(lady.way))
			if before.distance_to(me.position) > 0.25:
				_walk_aboard(leg, before - me.position)
		ErrandDefs.Errand.BRIBE:
			_drop_one(leg, me)
		ErrandDefs.Errand.OVERBOARD, ErrandDefs.Errand.PET_SWIM, ErrandDefs.Errand.FISHER:
			_drop_one(leg, me)
		ErrandDefs.Errand.CUDDLE:
			if me.held < 0:
				_fetch(leg, me, false)
		ErrandDefs.Errand.CASTAWAY:
			# Over the side the boat is within reach again at once.
			_walk_aboard(leg, Vector2(-me.position.x * 0.5, -1.0))
		ErrandDefs.Errand.BATH:
			_walk_aboard(leg, Vector2(2.0, 0.0))
		ErrandDefs.Errand.FIGUREHEAD:
			if not CrewMotion.is_at_bow(me.position):
				_walk_aboard(leg, Vector2(0.0, 2.8) - me.position)
		ErrandDefs.Errand.BUCKET:
			input.row = 1.0


## A crate over the rail, and for the fisherman out again.
func _drop_one(leg: LegSim, me: CrewMember) -> void:
	if me.held < 0 and leg.cargo.count_in(CrateState.Zone.WATER) == 0:
		_fetch(leg, me, errand == ErrandDefs.Errand.PET_SWIM)
	elif me.held < 0 or me.position.x > 0.75 and me.facing_vector().x > 0.6:
		_press_grab(leg)
	else:
		_walk_aboard(leg, Vector2(1.2, me.position.y) - me.position)


## Up to a friend, face to face, and then whatever the errand is.
func _go_to_friend(leg: LegSim, me: CrewMember, friend: int) -> void:
	if friend < 0:
		return
	var way: Vector2 = leg.crew.members[friend].position - me.position
	var looks: bool = way.normalized().dot(me.facing_vector()) > 0.75
	if way.length() > 1.15 or not looks:
		_walk_aboard(leg, way)
	elif errand == ErrandDefs.Errand.EAR:
		if leg.tick - _pressed_at > 20:
			_pressed_at = leg.tick
			input.press_honk()
	elif errand != ErrandDefs.Errand.STARE:
		_press_grab(leg)


## A crate for a friend, whether they look or not.
func _throw_to(leg: LegSim, me: CrewMember, friend: int) -> void:
	if friend < 0:
		return
	var way: Vector2 = leg.crew.members[friend].position - me.position
	if way.length() < ThrowAim.NEAR and me.charge == 0:
		_walk_aboard(leg, Vector2(0.0, -signf(way.y + 0.01)))
		return
	_walk_aboard(leg, way * 0.2)
	if me.charge < ThrowAim.charge_for(way.length()):
		input.row = 1.0


## Always the other side: a crew that cannot agree meets the signpost.
func _argue(leg: LegSim) -> void:
	_called = maxi(_called - 1, 0)
	var fork: RiverFork = leg.river.fork_ahead(leg.boat.position.y, 26.0)
	if fork == null or _called > 0 or not say.is_valid():
		return
	var out: float = leg.boat.position.x - ForkGen.tip_of(leg.river, fork).x
	_called = 40
	say.call(CallDefs.Call.LEFT if out > 0.0 else CallDefs.Call.RIGHT)


func _fetch(leg: LegSim, me: CrewMember, is_animal: bool) -> void:
	var best: CrateState = null
	for crate: CrateState in leg.cargo.crates:
		if (
			crate.zone != CrateState.Zone.DECK
			or (is_animal and not ErrandDefs.is_animal(crate.type))
		):
			continue
		if (
			best == null
			or (crate.position.distance_to(me.position) < best.position.distance_to(me.position))
		):
			best = crate
	if best == null:
		return
	var way: Vector2 = best.position - me.position
	if way.length() > 0.9:
		_walk_aboard(leg, way)
	else:
		_press_grab(leg)


func _row_backwards(leg: LegSim, me: CrewMember) -> void:
	if me.state != CrewMember.State.SEATED:
		_press_interact(leg)
		return
	var beat: int = leg.tick % (OarSim.PULL_TICKS + OarSim.RECOVER_TICKS + 4)
	input.back = 1.0 if beat < OarSim.PULL_TICKS else 0.0


func _call_wrong(leg: LegSim) -> void:
	_called = maxi(_called - 1, 0)
	var bend: float = leg.steer_hint()
	if _called > 0 or absf(bend) < 0.45 or not say.is_valid():
		return
	_called = 60
	say.call(CallDefs.Call.LEFT if bend > 0.0 else CallDefs.Call.RIGHT)


## A person needs a moment to see that this was the joke.
func _praise(leg: LegSim) -> void:
	_called -= 1
	if _called == 0 and say.is_valid():
		say.call(CallDefs.Call.NICE)
	for event: SimEvent in leg.events:
		if event.type == SimEvent.Type.BUMP and _called <= 0:
			_called = _dice.range_int(15, 70)


func _call_stop() -> void:
	_called = maxi(_called - 1, 0)
	if _called > 0 or not say.is_valid():
		return
	_called = 330
	say.call(CallDefs.Call.STOP)


## Most of the time somebody who hears "stop" stops for a while.
func _hears_stop(leg: LegSim) -> bool:
	if leg.last_call != CallDefs.Call.STOP:
		_heeds = _dice.chance(0.8)
		return false
	return _heeds and leg.tick - leg.last_call_tick < 130


func _answer_honks(leg: LegSim) -> void:
	for event: SimEvent in leg.events:
		if event.type == SimEvent.Type.HONK and event.who != slot and _dice.chance(0.35):
			_honk_in = _dice.range_int(10, 45)
	_honk_in -= 1
	if _honk_in == 0:
		input.press_honk()


## A key goes down once and then waits until the sim has seen it.
func _press_grab(leg: LegSim) -> void:
	if leg.tick - _pressed_at > 8:
		_pressed_at = leg.tick
		input.press_grab()


func _press_interact(leg: LegSim) -> void:
	if leg.tick - _pressed_at > 8:
		_pressed_at = leg.tick
		input.press_interact()


func _walk_aboard(leg: LegSim, way: Vector2) -> void:
	_walk_world(leg.boat.right() * way.x + leg.boat.forward() * way.y)
