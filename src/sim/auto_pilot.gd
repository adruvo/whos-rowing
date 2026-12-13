class_name AutoPilot
extends RefCounted
## Plays one player slot by the rules, through the same PlayerInput a human uses: loads
## crates at the dock, sits down, rows along the safe lane, swims back after a fall.
## Used by the balance test, the scripted playtests and the menu background.

enum Task { FETCH, CARRY, PLACE, SEAT }
## How the pilot rows. NORMAL: on its own, along the safe lane. TOGETHER: on one shared
## beat, steering with power. CHAOS: own rhythm, hardly looks where the boat goes.
enum Style { NORMAL, TOGETHER, CHAOS }

const ARRIVE: float = 0.2
const LOAD_LIMIT: int = 8
const HURRY_TICKS: int = 9 * LegSim.TICKS_PER_SECOND
const REST_TICKS: int = OarSim.RECOVER_TICKS + 3
const BACK_STEER: float = 0.5
const REST_STEER: float = 0.18
const BEAT: int = OarSim.PULL_TICKS + OarSim.RECOVER_TICKS + 6

var slot: int = 0
## Chance per stroke to dawdle, 0 = a perfect machine.
var sloppy: float = 0.0
var style: Style = Style.NORMAL
var input: PlayerInput = PlayerInput.new()

var _rng: SimRng
var _task: Task = Task.FETCH
var _target_slot: int = -1
var _hold: int = 0
var _rest: int = 0
var _back: bool = false
var _wait: int = 0
var _power: float = 1.0


func _init(new_slot: int = 0, seed_value: int = 1, new_sloppy: float = 0.0) -> void:
	slot = new_slot
	sloppy = new_sloppy
	_rng = SimRng.new(seed_value + new_slot * 7919)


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
	if _wait > 0:
		_wait -= 1
		return input
	var me: CrewMember = leg.crew.members[slot]
	match me.state:
		CrewMember.State.SEATED:
			if leg.phase == LegSim.Phase.RIVER:
				_row(leg, me)
		CrewMember.State.STANDING:
			if leg.phase == LegSim.Phase.DOCK:
				_load(leg, me)
			else:
				_go_sit(leg, me)
		CrewMember.State.SWIMMING:
			_walk_world(leg.boat.position - me.position)
	return input


func _row(leg: LegSim, me: CrewMember) -> void:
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
	if style == Style.CHAOS:
		_row_in_chaos(leg, me)
		return
	if leg.oars[me.seat].is_busy():
		return
	if style == Style.TOGETHER:
		_row_together(leg, me)
		return
	if sloppy > 0.0 and _rng.chance(sloppy):
		_rest = _rng.range_int(4, 14)
		return
	# Positive when the boat should turn toward this rower's own side.
	var want: float = leg.steer_hint() * float(BoatSpec.seat_side(me.seat))
	var alone: bool = leg.player_count() == 1
	_back = want > BACK_STEER
	if not _back and not alone and want > REST_STEER:
		_rest = 6
		return
	_hold = OarSim.PULL_TICKS + 1
	_rest = REST_TICKS
	if sloppy > 0.0:
		_rest += _rng.range_int(0, roundi(sloppy * 24.0))


## Everybody pulls on the same beat; the side that should not push eases off.
func _row_together(leg: LegSim, me: CrewMember) -> void:
	if leg.tick % BEAT != 0:
		return
	var want: float = leg.steer_hint() * float(BoatSpec.seat_side(me.seat))
	_back = false
	_power = clampf(0.8 - want * 0.7, OarSim.MIN_DEPTH, 1.0)
	_hold = OarSim.PULL_TICKS + 1


## Pulls whenever, sometimes brakes, sometimes backwards, sometimes before the blade is
## out. Only a boat that is about to turn around gets some attention.
func _row_in_chaos(leg: LegSim, me: CrewMember) -> void:
	var want: float = leg.steer_hint() * float(BoatSpec.seat_side(me.seat))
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
			var enough: bool = cargo.aboard_count() >= mini(cargo.crates.size(), LOAD_LIMIT)
			if crate == null or enough or hurry:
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
