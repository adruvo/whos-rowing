class_name OwnInput
extends RefCounted
## What the player at this screen does: keyboard, mouse, gamepad, or a script in
## automated playtests. Held buttons are read once per tick, presses are counted.

## With hold_to_row: ticks the blade pulls and ticks it comes back, a calm and even stroke.
const HOLD_PULL: int = OarSim.PULL_TICKS + 2
const HOLD_REST: int = OarSim.RECOVER_TICKS + 2

var input: PlayerInput = PlayerInput.new()

## The slot of this player, -1 before there is one: a hand at a station holds the button for as long
## as it is down, only an oar goes in and out.
var slot: int = -1

## Ticks an oar button has been down, 0 when none is.
var _held: int = 0

var _source: Callable = Callable()
var _urgent: Callable = Callable()


func set_source(source: Callable, urgent: Callable) -> void:
	_source = source
	_urgent = urgent


func is_scripted() -> bool:
	return _source.is_valid()


## A button event. Returns true when it was one of the press actions.
func press(event: InputEvent) -> bool:
	if event.is_action_pressed(&"interact"):
		input.press_interact()
	elif event.is_action_pressed(&"grab"):
		input.press_grab()
	elif event.is_action_pressed(&"honk"):
		input.press_honk()
	else:
		return false
	return true


## True when an oar button went down since the last tick. A guest then does not wait for
## the next tick, its own oar moves on this frame.
func is_stroke_waiting(blocked: bool) -> bool:
	if is_scripted():
		var waiting: bool = _urgent.is_valid() and _urgent.call()
		return waiting
	if blocked:
		return false
	var limit: float = OarSim.HOLD_THRESHOLD
	if Settings.data.hold_to_row and _held > 0:
		return false
	if input.row <= limit and Input.get_action_strength(&"action_primary") > limit:
		return true
	return input.back <= limit and Input.get_action_strength(&"action_secondary") > limit


## Once per tick. blocked: a panel is open. still: the move keys choose something else.
func read(snapshot: LegSnapshot, blocked: bool, still: bool) -> void:
	if is_scripted():
		var scripted: PlayerInput = _source.call(snapshot)
		input.copy_from(scripted)
		return
	input.row = 0.0 if blocked else Input.get_action_strength(&"action_primary")
	input.back = 0.0 if blocked else Input.get_action_strength(&"action_secondary")
	if Settings.data.hold_to_row and _has_oar(snapshot):
		pace(maxf(input.row, input.back) > OarSim.HOLD_THRESHOLD)
	input.move = (
		Vector2.ZERO
		if blocked or still
		else Input.get_vector(&"move_left", &"move_right", &"move_up", &"move_down")
	)


func _has_oar(snapshot: LegSnapshot) -> bool:
	if snapshot == null or slot < 0 or slot >= snapshot.player_state.size():
		return true
	return snapshot.player_state[slot] == CrewMember.State.SEATED


## Lets the oar go in between for a hand that keeps the button down, once per tick.
func pace(is_down: bool) -> void:
	if not is_down:
		_held = 0
		return
	if _held % (HOLD_PULL + HOLD_REST) >= HOLD_PULL:
		input.row = 0.0
		input.back = 0.0
	_held += 1
