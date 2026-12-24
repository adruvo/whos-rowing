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
		ErrandDefs.Errand.ON_FOOT:
			plays = leg.river.finish_y() - at < GET_UP
		ErrandDefs.Errand.UNDER_BRIDGE:
			var next: int = leg.next_bridge
			plays = next < leg.river.bridges.size() and leg.river.bridges[next] - at < GET_UP
		ErrandDefs.Errand.HAT:
			plays = plays and not leg.crew.pranks.wears_other(slot)
		ErrandDefs.Errand.LIFEGUARD:
			plays = _friend_in(leg, CrewMember.State.SWIMMING) >= 0
		ErrandDefs.Errand.DELIVERY:
			plays = _friend_in(leg, CrewMember.State.STANDING) >= 0
		ErrandDefs.Errand.BUCKET:
			plays = plays and leg.bilge.level > 0.0
	return plays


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
		_:
			if me.state == CrewMember.State.SEATED:
				_press_interact(leg)
			else:
				_play_on_foot(leg, me)


func _play_on_foot(leg: LegSim, me: CrewMember) -> void:
	match errand:
		ErrandDefs.Errand.HAT, ErrandDefs.Errand.EAR, ErrandDefs.Errand.STARE:
			_go_to_friend(leg, me, _friend_in(leg, CrewMember.State.SEATED))
		ErrandDefs.Errand.DELIVERY:
			_go_to_friend(leg, me, _friend_in(leg, CrewMember.State.STANDING))
		ErrandDefs.Errand.HEAD:
			if me.held < 0:
				_fetch(leg, me, false)
			else:
				_go_to_friend(leg, me, _friend_in(leg, CrewMember.State.SEATED))
		ErrandDefs.Errand.LIFEGUARD:
			var friend: CrewMember = leg.crew.members[_friend_in(leg, CrewMember.State.SWIMMING)]
			var way: Vector2 = leg.boat.to_local(friend.position)
			if way.distance_to(me.position) < CrewSim.PULL_REACH:
				_press_grab(leg)
			elif absf(me.position.x) < 0.9 and absf(me.position.y) < 2.6:
				_walk_aboard(leg, way - me.position)
		ErrandDefs.Errand.OVERBOARD, ErrandDefs.Errand.PET_SWIM, ErrandDefs.Errand.FISHER:
			if me.held < 0 and leg.cargo.count_in(CrateState.Zone.WATER) == 0:
				_fetch(leg, me, errand == ErrandDefs.Errand.PET_SWIM)
			elif me.held < 0 or me.position.x > 0.75 and me.facing_vector().x > 0.6:
				_press_grab(leg)
			else:
				_walk_aboard(leg, Vector2(1.2, me.position.y) - me.position)
		ErrandDefs.Errand.CUDDLE:
			if me.held < 0:
				_fetch(leg, me, false)
		ErrandDefs.Errand.BATH:
			_walk_aboard(leg, Vector2(2.0, 0.0))
		ErrandDefs.Errand.FIGUREHEAD:
			if not CrewMotion.is_at_bow(me.position):
				_walk_aboard(leg, Vector2(0.0, 2.8) - me.position)
		ErrandDefs.Errand.BUCKET:
			input.row = 1.0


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
