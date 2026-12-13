class_name InputQueue
extends RefCounted
## The inputs of one guest on the host, one per tick. Packets repeat the last few inputs,
## so a lost one rarely matters; the queue sorts out repeats, waits out short gaps with
## the last input and catches up slowly when the guest is ahead.

## More than this many waiting inputs are thrown away at once.
const MAX_WAITING: int = 6
## An extra input that waits this many ticks in a row is merged into the next one.
const CATCH_UP_TICKS: int = 12
## With nothing new for this long the rower lets go of the oar.
const SILENT_TICKS: int = 30

## Number of the last input that was used. Sent back so the guest can compare.
var acked: int = 0

var _waiting: Array[PlayerInput] = []
var _numbers: PackedInt32Array = PackedInt32Array()
var _newest: int = 0
var _current: PlayerInput = PlayerInput.new()
var _silent: int = 0
var _crowded: int = 0


func push(number: int, input: PlayerInput) -> void:
	if number <= _newest:
		return
	_newest = number
	var copy: PlayerInput = PlayerInput.new()
	copy.copy_from(input)
	_waiting.append(copy)
	_numbers.append(number)
	while _waiting.size() > MAX_WAITING:
		_take()


## The input for this tick.
func pop() -> PlayerInput:
	if _waiting.is_empty():
		_silent += 1
		_crowded = 0
		if _silent > SILENT_TICKS:
			_current.row = 0.0
			_current.back = 0.0
			_current.move = Vector2.ZERO
		return _current
	_silent = 0
	_crowded = _crowded + 1 if _waiting.size() > 2 else 0
	_take()
	# Only skip an input that says the same about the oar, so no stroke gets lost.
	if _crowded >= CATCH_UP_TICKS and _same_grip(_current, _waiting[0]):
		_take()
		_crowded = 0
	return _current


func waiting() -> int:
	return _waiting.size()


func _take() -> void:
	_current = _waiting.pop_front()
	acked = _numbers[0]
	_numbers.remove_at(0)


static func _same_grip(a: PlayerInput, b: PlayerInput) -> bool:
	var row: bool = (a.row > OarSim.HOLD_THRESHOLD) == (b.row > OarSim.HOLD_THRESHOLD)
	return row and (a.back > OarSim.HOLD_THRESHOLD) == (b.back > OarSim.HOLD_THRESHOLD)
