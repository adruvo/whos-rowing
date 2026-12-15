class_name CrewInputs
extends RefCounted
## The host's side of the guests' input: one queue per guest that is here. Takes care that
## a guest who joins or comes back in the middle of a leg does not press buttons by
## accident, and that a dropped one lets go of everything.

var _queues: Dictionary[int, InputQueue] = {}


## One input per player slot, no more.
static func fit(inputs: Array[PlayerInput], players: int) -> void:
	while inputs.size() < players:
		inputs.append(PlayerInput.new())
	while inputs.size() > players:
		inputs.pop_back()


func clear() -> void:
	_queues.clear()


func has_guest(slot: int) -> bool:
	return _queues.has(slot)


## A numbered input arrived. leg may be null between legs.
func push(
	slot: int, number: int, input: PlayerInput, inputs: Array[PlayerInput], leg: LegSim
) -> void:
	if slot <= 0 or slot >= inputs.size():
		return
	if not _queues.has(slot):
		_queues[slot] = InputQueue.new()
		inputs[slot].copy_from(input)
		if leg != null:
			leg.adopt_input(slot, input)
	_queues[slot].push(number, input)


## Moves the next input of every guest into the list for this tick.
func pull(inputs: Array[PlayerInput]) -> void:
	for slot: int in _queues:
		if slot < inputs.size():
			inputs[slot].copy_from(_queues[slot].pop())


## Writes down which input of each guest the snapshot contains.
func acknowledge(snapshot: LegSnapshot) -> void:
	for slot: int in _queues:
		if slot < snapshot.player_ack.size():
			snapshot.player_ack[slot] = _queues[slot].acked


## The guest is gone. The press counters stay, so nothing looks like a new press.
func drop(slot: int, inputs: Array[PlayerInput]) -> void:
	_queues.erase(slot)
	if slot >= 0 and slot < inputs.size():
		inputs[slot].row = 0.0
		inputs[slot].back = 0.0
		inputs[slot].move = Vector2.ZERO
