class_name GuestPredictor
extends RefCounted
## Runs a guest's own oar and character ahead of the host, so input shows at once. Every
## input is numbered; each snapshot tells which one the host used last. The predictor
## then starts again from the host's state, replays the inputs the host has not seen and
## lets the remaining difference fade out instead of jumping.

const MEMORY: int = 90
## How far the own stroke may run ahead of or behind the host's without being corrected.
const OAR_SLACK: int = 3
const FADE_PER_SECOND: float = 9.0
const SNAP_DISTANCE: float = 3.0
## Feedback of these events is played from the prediction, not from the host.
const OWN_EVENTS: PackedInt32Array = [
	SimEvent.Type.STROKE,
	SimEvent.Type.CRAB,
	SimEvent.Type.SIT,
	SimEvent.Type.STAND,
	SimEvent.Type.HONK,
]

var slot: int = 1
var river: River
var member: CrewMember = CrewMember.new()
var oar: OarSim = OarSim.new()
## What happened to the own character on the last step.
var events: Array[SimEvent] = []
var has_horn: bool = false
## Turns the boat on screen with the own hand on the tiller.
var tiller: TillerLead = TillerLead.new()
## For reports: how often the host disagreed and the largest jump it caused.
var oar_corrections: int = 0
var worst_error: float = 0.0

var _numbers: PackedInt32Array = PackedInt32Array()
var _inputs: Array[PlayerInput] = []
var _oar_phases: PackedInt32Array = PackedInt32Array()
var _oar_ticks: PackedInt32Array = PackedInt32Array()
var _base: LegSnapshot
## Ticks predicted on top of the base snapshot.
var _ahead: int = 0
var _last_position: Vector2 = Vector2.ZERO
var _error: Vector2 = Vector2.ZERO
var _idle: PlayerInput = PlayerInput.new()
var _honks: int = 0
## The press counters of the next input are where counting starts, not presses.
var _adopt: bool = true


func clear(new_slot: int, new_river: River) -> void:
	slot = new_slot
	river = new_river
	member = CrewMember.new()
	member.slot = slot
	member.seat = slot
	oar = OarSim.new()
	tiller.clear()
	_numbers.clear()
	_inputs.clear()
	_oar_phases.clear()
	_oar_ticks.clear()
	_base = null
	_adopt = true
	_error = Vector2.ZERO
	events.clear()


func is_ready() -> bool:
	return _base != null and river != null and _base.phase != LegSim.Phase.DONE


## One local tick with the input that was just sent under this number.
func step(number: int, input: PlayerInput) -> void:
	events.clear()
	if not is_ready():
		return
	var copy: PlayerInput = PlayerInput.new()
	copy.copy_from(input)
	if _adopt:
		_adopt = false
		member.last_interact = input.interact
		_honks = input.honk
	_last_position = member.position
	_ahead += 1
	if input.honk != _honks:
		_honks = input.honk
		_emit(SimEvent.Type.HONK, slot, 1.0 if has_horn else 0.0)
	_step_oar(copy, true)
	_step_member(copy, true)
	var hand: float = copy.move.x if member.job == Station.Job.TILLER else 0.0
	tiller.step(number, hand, _way())
	_numbers.append(number)
	_inputs.append(copy)
	_oar_phases.append(oar.phase)
	_oar_ticks.append(oar.ticks)
	if _numbers.size() > MEMORY:
		_forget(1)


## Takes the host's word for the moment of snapshot and predicts forward from there.
func reconcile(snapshot: LegSnapshot) -> void:
	if slot >= snapshot.player_state.size() or slot >= snapshot.oar_phase.size():
		return
	var first: bool = _base == null
	var acked: int = snapshot.player_ack[slot]
	var old_state: CrewMember.State = member.state
	var old_relative: Vector2 = _relative(member.position)
	var old_last: Vector2 = _last_position
	var old_position: Vector2 = member.position
	_base = snapshot
	var oar_agrees: bool = _oar_agrees(snapshot, acked)
	var seen: int = 0
	while seen < _numbers.size() and _numbers[seen] < acked - OAR_SLACK:
		seen += 1
	_forget(seen)
	_reset_member(snapshot, acked)
	if not oar_agrees or first:
		oar_corrections += 0 if first else 1
		_reset_oar(snapshot, acked)
	_ahead = 0
	for index: int in _numbers.size():
		if _numbers[index] <= acked:
			continue
		_ahead += 1
		_last_position = member.position
		_step_member(_inputs[index], false)
		if not oar_agrees or first:
			_step_oar(_inputs[index], false)
			_oar_phases[index] = oar.phase
			_oar_ticks[index] = oar.ticks
	if first:
		_last_position = member.position
		return
	if member.state != old_state:
		_error = Vector2.ZERO
		return
	var jump: Vector2 = old_relative - _relative(member.position)
	worst_error = maxf(worst_error, jump.length())
	_error += jump
	_last_position = member.position + old_last - old_position
	if _error.length() > SNAP_DISTANCE:
		_error = Vector2.ZERO


## Puts the prediction into the snapshot that is about to be drawn. alpha is the share of
## the next tick that has already passed.
func apply(shown: LegSnapshot, alpha: float, delta: float) -> void:
	_error *= exp(-FADE_PER_SECOND * delta)
	if not is_ready() or slot >= shown.player_state.size() or slot >= shown.oar_phase.size():
		return
	var at: Vector2 = _last_position.lerp(member.position, alpha)
	if member.position.distance_to(_last_position) > 1.0:
		at = member.position
	shown.player_state[slot] = member.state
	shown.player_position[slot] = _relative(at) + _error
	shown.player_facing[slot] = member.facing
	shown.player_stun[slot] = member.stun
	shown.player_job[slot] = member.job
	shown.player_charge[slot] = member.charge
	shown.oar_phase[slot] = oar.phase
	shown.oar_direction[slot] = oar.direction
	shown.oar_progress[slot] = _smooth_progress(alpha)
	_show_both_oars(shown)
	if shown.phase == LegSim.Phase.RIVER:
		shown.boat_heading += tiller.lead(float(shown.player_ack[slot]), alpha)


## True for an event of the host that the prediction has already played.
func is_own_event(event: SimEvent) -> bool:
	return is_ready() and event.who == slot and OWN_EVENTS.has(event.type)


## With both oars in the hands the second one goes along with the own.
func _show_both_oars(shown: LegSnapshot) -> void:
	var mate: int = DoubleOar.mate_of(slot)
	if member.state != CrewMember.State.SEATED or not DoubleOar.is_shown(shown, slot):
		return
	var steer: float = _inputs[-1].move.x if not _inputs.is_empty() else 0.0
	var is_eased: bool = DoubleOar.eased(1.0, BoatSpec.seat_side(mate), steer) < 0.2
	shown.oar_phase[mate] = OarSim.Phase.READY if is_eased else shown.oar_phase[slot]
	shown.oar_direction[mate] = shown.oar_direction[slot]
	shown.oar_progress[mate] = 0.0 if is_eased else shown.oar_progress[slot]


## How fast the boat goes through the water.
func _way() -> float:
	if _base.phase != LegSim.Phase.RIVER:
		return 0.0
	var through: Vector2 = _base.boat_velocity - river.water_velocity(_base.boat_position)
	return through.dot(_base.boat_forward())


func _smooth_progress(alpha: float) -> float:
	match oar.phase:
		OarSim.Phase.PULL:
			return clampf((float(oar.ticks) + alpha) / float(OarSim.PULL_TICKS), 0.0, 1.0)
		OarSim.Phase.RECOVER:
			return clampf((float(oar.ticks) + alpha) / float(oar.recover_length), 0.0, 1.0)
	return 0.0


func _step_oar(input: PlayerInput, loud: bool) -> void:
	# At the dock the same strokes hoist crates (DockHand).
	if _base.phase != LegSim.Phase.RIVER and _base.phase != LegSim.Phase.DOCK:
		return
	var rowing: bool = member.state == CrewMember.State.SEATED and _base.air_ticks <= _ahead
	var used: PlayerInput = input if rowing else _idle
	var ease: float = 1.0
	if rowing and DoubleOar.is_shown(_base, slot):
		ease = DoubleOar.eased(1.0, BoatSpec.seat_side(slot), used.move.x)
	var change: OarSim.Change = oar.step(used.row * ease, used.back * ease)
	if not loud:
		return
	if change == OarSim.Change.STARTED:
		_emit(SimEvent.Type.STROKE, slot, float(oar.direction))
	elif change == OarSim.Change.CRAB:
		_emit(SimEvent.Type.CRAB, slot, 0.0)


func _step_member(input: PlayerInput, loud: bool) -> void:
	var interact: bool = input.interact != member.last_interact
	member.last_interact = input.interact
	var docked: bool = _base.phase == LegSim.Phase.DOCK
	if member.state != CrewMember.State.STANDING:
		member.job = Station.Job.NONE
	match member.state:
		CrewMember.State.SEATED:
			if interact:
				member.state = CrewMember.State.STANDING
				# A crate on the head falls off (Pranks).
				member.held = -1
				member.position = CrewMotion.stand_spot(member.seat)
				if loud:
					_emit(SimEvent.Type.STAND, slot, 0.0)
		CrewMember.State.STANDING:
			if not docked and CrewMotion.swing(member, input.row) > 0:
				# It flies. Who catches it is up to the captain.
				member.held = -1
			member.job = Station.Job.NONE
			if not docked:
				var crates: PackedVector2Array = Station.crates_in(_base)
				member.job = Station.job_of(member, input.row, input.back, crates)
			if member.job == Station.Job.NONE:
				CrewMotion.walk(member, input.move, _heading(), docked)
			if not docked and CrewMotion.is_off_deck(member.position):
				var push: Vector2 = member.position.normalized() * 0.8
				member.state = CrewMember.State.SWIMMING
				member.position = _boat_to_world(member.position + push)
				member.stun = 0
			elif (
				interact and CrewMotion.can_sit(member, docked) and not _base.is_taken(member.seat)
			):
				member.state = CrewMember.State.SEATED
				member.position = BoatSpec.seat_position(member.seat)
				member.facing = 0.0
				if loud:
					_emit(SimEvent.Type.SIT, slot, 0.0)
		CrewMember.State.SWIMMING:
			CrewMotion.swim(member, input.move, _heading(), river)
			var offset: Vector2 = member.position - _boat_position()
			var local: Vector2 = CrewMotion.turn_to_local(offset, _heading())
			if CrewMotion.is_at_hull(local) and _base.air_ticks == 0:
				# The host decides when the climb is over.
				member.state = CrewMember.State.CLIMBING
				member.position = CrewMotion.climb_spot(local)


func _reset_member(snapshot: LegSnapshot, acked: int) -> void:
	var slide: Vector2 = member.slide
	member.state = snapshot.player_state[slot] as CrewMember.State
	member.position = snapshot.player_position[slot]
	if member.state == CrewMember.State.SWIMMING:
		member.position += snapshot.boat_position
	member.facing = snapshot.player_facing[slot]
	member.held = snapshot.player_held[slot]
	member.charge = snapshot.player_charge[slot]
	member.stun = snapshot.player_stun[slot]
	# The slide of a knocked down character is not sent: it stays where the host says.
	member.slide = slide if member.stun > 0 else Vector2.ZERO
	for index: int in _numbers.size():
		if _numbers[index] <= acked:
			member.last_interact = _inputs[index].interact
			member.last_honk = _inputs[index].honk


func _reset_oar(snapshot: LegSnapshot, acked: int) -> void:
	var held: bool = false
	for index: int in _numbers.size():
		if _numbers[index] == acked:
			var input: PlayerInput = _inputs[index]
			held = maxf(input.row, input.back) > OarSim.HOLD_THRESHOLD
	oar.restore(
		snapshot.oar_phase[slot] as OarSim.Phase,
		snapshot.oar_progress[slot],
		snapshot.oar_direction[slot],
		held
	)


## The own oar did what the host says, give or take a few ticks of network unevenness.
func _oar_agrees(snapshot: LegSnapshot, acked: int) -> bool:
	if acked <= 0 or _numbers.is_empty():
		return false
	var phase: int = snapshot.oar_phase[slot]
	var known: bool = false
	for index: int in _numbers.size():
		if absi(_numbers[index] - acked) <= OAR_SLACK:
			known = true
			if _oar_phases[index] == phase:
				return true
	return not known


func _forget(count: int) -> void:
	if count <= 0:
		return
	_numbers = _numbers.slice(count)
	_inputs = _inputs.slice(count)
	_oar_phases = _oar_phases.slice(count)
	_oar_ticks = _oar_ticks.slice(count)


## The boat where the host probably has it by now.
func _boat_position() -> Vector2:
	if _base == null or _base.phase != LegSim.Phase.RIVER:
		return _base.boat_position if _base != null else Vector2.ZERO
	return _base.boat_position + _base.boat_velocity * float(_ahead) * BoatSim.DT


func _heading() -> float:
	if _base.phase != LegSim.Phase.RIVER:
		return _base.boat_heading
	return _base.boat_heading + _base.boat_turn * float(_ahead) * BoatSim.DT


func _boat_to_world(local: Vector2) -> Vector2:
	return (
		_boat_position()
		+ Vector2(cos(_heading()), -sin(_heading())) * local.x
		+ Vector2(sin(_heading()), cos(_heading())) * local.y
	)


## Snapshots keep swimmers as an offset from the boat, everyone else in boat axes.
func _relative(at: Vector2) -> Vector2:
	return at - _boat_position() if member.state == CrewMember.State.SWIMMING else at


func _emit(type: SimEvent.Type, who: int, value: float) -> void:
	var at: Vector2 = _boat_position()
	if member.state != CrewMember.State.SWIMMING:
		at = _boat_to_world(member.position)
	events.append(SimEvent.create(type, who, value, at))
