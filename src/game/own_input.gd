class_name OwnInput
extends RefCounted
## What the player at this screen does: keyboard, mouse, gamepad, or a script in
## automated playtests. Held buttons are read once per tick, presses are counted.

var input: PlayerInput = PlayerInput.new()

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
	input.move = (
		Vector2.ZERO
		if blocked or still
		else Input.get_vector(&"move_left", &"move_right", &"move_up", &"move_down")
	)
