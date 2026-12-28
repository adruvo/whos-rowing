class_name AutoPilot
extends RefCounted
## Plays one player slot by the rules, through the same PlayerInput a human uses: loads
## crates at the dock, sits down, rows along the safe lane, swims back after a fall.
## Used by the balance test, the scripted playtests and the menu background.

enum Task { FETCH, CARRY, PLACE, SEAT }
## How the pilot rows. NORMAL: on its own, along the safe lane. TOGETHER: on one shared
## beat, steering with power. CHAOS: own rhythm, hardly looks where the boat goes.
## MASH: hammers the button and never steers, like somebody who was told nothing.
enum Style { NORMAL, TOGETHER, CHAOS, MASH }

const ARRIVE: float = 0.2
const LOAD_LIMIT: int = 8
const HURRY_TICKS: int = 9 * LegSim.TICKS_PER_SECOND
const REST_TICKS: int = OarSim.RECOVER_TICKS + 3
## Ticks from one stroke to the next at the dock.
const REST_TICKS_AT_DOCK: int = OarSim.PULL_TICKS + REST_TICKS
const BACK_STEER: float = 0.5
const REST_STEER: float = 0.18
## Waiting at a floe door: slower than this (m/s downstream) the boat counts as held.
## How much a rower must want the bow to turn to its side to steer with a back stroke at a door.
const DOOR_TURN: float = 0.25
const DOOR_STILL: float = 0.5
## A pilot who can see in the fog says so this often. A heard call counts for CALL_VALID.
const CALL_TICKS: int = 40
const CALL_VALID: int = 50
const CALL_STEER: float = 0.75
## Water level at which somebody asks a duck to take the bucket.
const BAIL_FROM: float = 0.38
## Everybody to the bow: where this rower goes, and how long it takes to understand (ticks).
const BOW_SPOT: Vector2 = Vector2(0.5, 2.7)
const WITS: int = 12
## So often a rower takes the hat of whoever sits beside them (ticks).
const HAT_EVERY: int = 1500
const NO_WITS: int = 110
const BEAT: int = OarSim.PULL_TICKS + OarSim.RECOVER_TICKS + 6

var slot: int = 0
## Chance per stroke to dawdle, 0 = a perfect machine.
var sloppy: float = 0.0
var style: Style = Style.NORMAL
## False for a crew that never says a word, to measure what talking is worth.
var talks: bool = true
## True for somebody who sits down at the dock at once and hoists the crates aboard by rowing.
var hoists: bool = false
var input: PlayerInput = PlayerInput.new()
## What this one does at the pole, the pump, the tiller and the cargo.
var places: StationPilot

## What this one does about trouble (TroublePilot).
var trouble: TroublePilot
## And about islands and piers.
var arms: ArmPilot

var _rng: SimRng
var _task: Task = Task.FETCH
var _target_slot: int = -1
var _hold: int = 0
var _rest: int = 0
var _back: bool = false
var _wait: int = 0
var _power: float = 1.0
var _call_in: int = 0
var _stopped: bool = false
var _hanging: int = 0
## Ticks since there was something only the whole crew can do.
var _puzzled: int = 0


func _init(new_slot: int = 0, seed_value: int = 1, new_sloppy: float = 0.0) -> void:
	slot = new_slot
	sloppy = new_sloppy
	_rng = SimRng.new(seed_value + new_slot * 7919)
	places = StationPilot.new(new_slot, input)
	trouble = TroublePilot.new(new_slot, input)
	arms = ArmPilot.new(new_slot, input, seed_value)


## Reads the leg and returns this tick's input for the slot.
func step(leg: LegSim) -> PlayerInput:
	input.row = 0.0
	input.back = 0.0
	input.move = Vector2.ZERO
	if leg.tick <= 1:
		_task = Task.FETCH
		_hold = 0
		_rest = 0
		_wait = 0
		_call_in = 0
		_stopped = false
		places.clear()
	if talks and leg.phase == LegSim.Phase.RIVER:
		_speak(leg)
	if _wait > 0:
		_wait -= 1
		return input
	var me: CrewMember = leg.crew.members[slot]
	if leg.deeds.hanging:
		_go_to_the_bow(me)
		return input
	_hanging = 0
	places.is_clueless = _is_clueless()
	if trouble.act(leg, me) or arms.act(leg, me) or places.act(leg, me):
		_hold = 0
		_rest = 0
		return input
	match me.state:
		CrewMember.State.SEATED:
			if leg.phase == LegSim.Phase.RIVER:
				_row(leg, me)
				if leg.river_ticks % HAT_EVERY == 60 + slot * 90:
					input.press_grab()
			elif leg.cargo.aboard_count() < DockHand.ENOUGH:
				_hoist(leg.tick)
		CrewMember.State.STANDING:
			if leg.phase == LegSim.Phase.DOCK:
				_load(leg, me)
			else:
				_go_sit(leg, me)
		CrewMember.State.SWIMMING:
			_walk_world(leg.boat.position - me.position)
	return input


## Says what a person would say: where the gap is, and that the boat is full of water.
func _speak(leg: LegSim) -> void:
	_call_in = maxi(_call_in - 1, 0)
	if _call_in > 0:
		return
	var wait: bool = LegHazards.floe_wait(leg)
	if wait and leg.last_call != CallDefs.Call.STOP:
		leg.hear(slot, CallDefs.Call.STOP)
		_stopped = true
		_call_in = CALL_TICKS / 2
	elif not wait and _stopped:
		leg.hear(slot, CallDefs.Call.ROW)
		_stopped = false
		_call_in = CALL_TICKS / 2
	elif leg.bilge.level > BAIL_FROM and _has_idle_duck(leg):
		leg.hear(slot, CallDefs.Call.BAIL)
		_call_in = CALL_TICKS
	elif leg.is_foggy() and leg.wisp_seat == leg.crew.members[slot].seat:
		var ahead: float = leg.boat.position.y + LegSim.QUACK_LOOK
		var way: float = leg.boat.to_local(Vector2(leg.river.lane_x_at(ahead), ahead)).x
		if absf(way) > LegSim.QUACK_OFFSET:
			leg.hear(slot, CallDefs.Call.RIGHT if way > 0.0 else CallDefs.Call.LEFT)
			_call_in = CALL_TICKS
		elif leg.last_call != CallDefs.Call.ROW:
			leg.hear(slot, CallDefs.Call.ROW)
			_call_in = CALL_TICKS / 2


## A duck that is not already at the bucket.
func _has_idle_duck(leg: LegSim) -> bool:
	var found: bool = false
	for seat: int in leg.seat_owner.size():
		if leg.seat_owner[seat] < 0:
			if leg.is_duck_bailing(seat):
				return false
			found = true
	return found


## Where this rower thinks the boat should turn: what it sees, else what it was told.
func _steer(leg: LegSim, me: CrewMember) -> float:
	# A friend has the tiller, or both oars are in these hands: then the boat is steered by leaning.
	if leg.boat.helm != 0.0 or DoubleOar.is_double(leg, me.seat):
		return 0.0
	return _course(leg, me)


func _course(leg: LegSim, me: CrewMember) -> float:
	if leg.sees(me.seat):
		return leg.steer_hint()
	if leg.tick - leg.last_call_tick < CALL_VALID:
		if leg.last_call == CallDefs.Call.LEFT:
			return -CALL_STEER
		if leg.last_call == CallDefs.Call.RIGHT:
			return CALL_STEER
	return 0.0


func _row(leg: LegSim, me: CrewMember) -> void:
	if leg.boat.helm == 0.0 and not _is_clueless() and DoubleOar.is_double(leg, me.seat):
		input.move.x = _course(leg, me)
	if _hold > 0:
		_hold -= 1
		if _back:
			input.back = _power
		else:
			input.row = _power
		return
	if _rest > 0:
		_rest -= 1
		return
	if _is_clueless() and _has_understood(leg):
		if not leg.oars[me.seat].is_busy():
			_row_together(leg, me)
		return
	if style == Style.CHAOS:
		_row_in_chaos(leg, me)
		return
	if style == Style.MASH:
		_back = false
		_power = 1.0
		_hold = _rng.range_int(3, 14)
		_rest = _rng.range_int(3, 12)
		return
	if not leg.oars[me.seat].is_busy():
		_row_free(leg, me)


func _is_clueless() -> bool:
	return style == Style.CHAOS or style == Style.MASH


## A crew that was told nothing goes on as before for a while, then somebody has read the line.
func _has_understood(leg: LegSim) -> bool:
	if not wants_one_beat(leg):
		_puzzled = 0
		return false
	_puzzled += 1
	return _puzzled > NO_WITS / 2 + slot * 9


## The boat hangs over a waterfall: off the seat and forward. A crew that was told nothing looks at
## it for a while.
func _go_to_the_bow(me: CrewMember) -> void:
	_hanging += 1
	_hold = 0
	if _hanging < (NO_WITS if _is_clueless() else WITS) + slot * 7:
		return
	if me.state == CrewMember.State.SEATED and me.position.y < DeedSim.BOW_LINE:
		input.press_interact()
		_wait = 4
	elif me.state == CrewMember.State.STANDING:
		var side: float = float(BoatSpec.seat_side(slot))
		_walk_local(BOW_SPOT * Vector2(side, 1.0) - me.position)


## True where only one beat helps: at a jam.
static func wants_one_beat(leg: LegSim) -> bool:
	var next: int = DeedSim.next_of(leg.river, leg.deeds.packed(), leg.boat.position.y)
	if next < 0:
		return false
	var deed: Vector3 = leg.river.deeds[next]
	var is_jam: bool = Deeds.kind_of(deed) == Deeds.Kind.JAM
	return is_jam and DeedSim.jam_gap(leg.boat, deed) < DeedSim.JAM_REACH


## The blade is out of the water: wait for a floe door, row on the beat or steer.
func _row_free(leg: LegSim, me: CrewMember) -> void:
	if LegHazards.floe_wait(leg) or leg.on_floe:
		_hold_at_door(leg, me)
		return
	if style == Style.TOGETHER or leg.spec.has_drum or wants_one_beat(leg):
		_row_together(leg, me)
		return
	if sloppy > 0.0 and _rng.chance(sloppy):
		_rest = _rng.range_int(4, 14)
		return
	# Positive when the boat should turn toward this rower's own side.
	var want: float = _steer(leg, me) * float(BoatSpec.seat_side(me.seat))
	var alone: bool = leg.player_count() == 1
	_back = want > BACK_STEER
	if not _back and not alone and want > REST_STEER:
		_rest = 6
		return
	# Not what is left of rowing on one beat, or every stroke after a jam is a weak one.
	_power = 1.0
	_hold = OarSim.PULL_TICKS + 1
	_rest = REST_TICKS
	if sloppy > 0.0:
		_rest += _rng.range_int(0, roundi(sloppy * 24.0))


## The floe door ahead will be shut, or the boat leans on the ice: back away from the ice,
## brake with back strokes on both sides while the boat moves and use the wait to line the
## bow up with the gap (a back stroke turns the boat toward the rower's own side).
func _hold_at_door(leg: LegSim, me: CrewMember) -> void:
	var want: float = _steer(leg, me) * float(BoatSpec.seat_side(me.seat))
	if leg.on_floe or want > DOOR_TURN:
		_back = true
		_power = 1.0 if leg.on_floe else 0.6
		_hold = OarSim.PULL_TICKS + 1
		_rest = REST_TICKS
		return
	if leg.boat.velocity.y <= DOOR_STILL:
		_rest = 6
		return
	_back = true
	_power = 0.8
	_hold = OarSim.PULL_TICKS + 1
	_rest = REST_TICKS


## Everybody pulls on the same beat; the side that should not push eases off.
## With a drum aboard everybody follows the drum instead.
func _row_together(leg: LegSim, me: CrewMember) -> void:
	var beat: int = RowBot.DRUM_BEAT if leg.spec.has_drum else BEAT
	if leg.tick % beat != 0:
		return
	var want: float = _steer(leg, me) * float(BoatSpec.seat_side(me.seat))
	_back = false
	_power = clampf(0.8 - want * 0.7, OarSim.MIN_DEPTH, 1.0)
	_hold = OarSim.PULL_TICKS + 1


## Pulls whenever, sometimes brakes, sometimes backwards, sometimes before the blade is
## out. Only a boat that is about to turn around gets some attention.
func _row_in_chaos(leg: LegSim, me: CrewMember) -> void:
	var want: float = _steer(leg, me) * float(BoatSpec.seat_side(me.seat))
	_power = _rng.range_float(0.6, 1.0)
	_back = want > 0.9 and _rng.chance(0.5) or _rng.chance(0.06)
	_hold = _rng.range_int(9, OarSim.PULL_TICKS + 6)
	_rest = _rng.range_int(5, 34)


func _load(leg: LegSim, me: CrewMember) -> void:
	var cargo: CargoSim = leg.cargo
	var hurry: bool = leg.dock_ticks_left < HURRY_TICKS
	if me.held < 0 and _task != Task.SEAT and _task != Task.FETCH:
		_task = Task.FETCH
	match _task:
		Task.FETCH:
			var crate: CrateState = cargo.nearest(CrateState.Zone.DOCK, me.position, 100.0)
			var enough: bool = cargo.aboard_count() >= mini(cargo.from_dock(), LOAD_LIMIT)
			if crate == null or enough or hurry or hoists:
				_task = Task.SEAT
			elif _walk_local(crate.position + Vector2(0.9, 0.0) - me.position):
				input.press_grab()
				_target_slot = cargo.count_in(CrateState.Zone.DECK) + slot
				_task = Task.CARRY
				_wait = 3
		Task.CARRY:
			var approach: Vector2 = CargoSim.deck_slot(_target_slot) - Vector2(1.6, 0.0)
			if _walk_local(approach - me.position):
				_task = Task.PLACE
		Task.PLACE:
			var drop: Vector2 = (
				CargoSim.deck_slot(_target_slot) - Vector2(CrewSim.PLACE_DISTANCE, 0.0)
			)
			if _walk_local(drop - me.position):
				input.press_grab()
				_task = Task.FETCH
				_wait = 3
		Task.SEAT:
			if me.held >= 0:
				input.press_grab()
				_wait = 3
			else:
				_go_sit(leg, me)


func _hoist(tick: int) -> void:
	if hoists:
		input.row = 1.0 if tick % REST_TICKS_AT_DOCK < OarSim.PULL_TICKS else 0.0


func _go_sit(leg: LegSim, me: CrewMember) -> void:
	if me.held >= 0:
		input.press_grab()
		_wait = 3
		return
	var seat_at: Vector2 = BoatSpec.seat_position(me.seat)
	var offset: Vector2 = seat_at - me.position
	if offset.length() < CrewSim.SIT_REACH * 0.6:
		input.press_interact()
		_wait = 4
		return
	_walk_world(leg.boat.right() * offset.x + leg.boat.forward() * offset.y)


## Walks along an offset given in boat axes while the boat is moored (heading 0).
## Returns true on arrival.
func _walk_local(offset: Vector2) -> bool:
	if offset.length() < ARRIVE:
		return true
	_walk_world(offset)
	return false


func _walk_world(offset: Vector2) -> void:
	var direction: Vector2 = offset.limit_length(1.0)
	if offset.length() > 0.5:
		direction = offset.normalized()
	input.move = Vector2(direction.x, -direction.y)
