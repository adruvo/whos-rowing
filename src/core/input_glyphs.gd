class_name InputGlyphs
extends RefCounted
## Text glyphs for input hints, chosen by the device the player used last.
## Replace the text with icon textures per game if wanted; the lookup stays the same.

enum Device { KEYBOARD, GAMEPAD, TOUCH }

const STICK_DEADZONE: float = 0.5
const PAD_BUTTONS: Dictionary[int, String] = {
	JOY_BUTTON_A: "A",
	JOY_BUTTON_B: "B",
	JOY_BUTTON_X: "X",
	JOY_BUTTON_Y: "Y",
	JOY_BUTTON_BACK: "Back",
	JOY_BUTTON_START: "Start",
	JOY_BUTTON_LEFT_SHOULDER: "LB",
	JOY_BUTTON_RIGHT_SHOULDER: "RB",
	JOY_BUTTON_LEFT_STICK: "LS",
	JOY_BUTTON_RIGHT_STICK: "RS",
	JOY_BUTTON_DPAD_UP: "D-Up",
	JOY_BUTTON_DPAD_DOWN: "D-Down",
	JOY_BUTTON_DPAD_LEFT: "D-Left",
	JOY_BUTTON_DPAD_RIGHT: "D-Right",
}


## Device an event belongs to, or -1 when the event should not switch hints (mouse motion,
## stick noise).
static func device_for_event(event: InputEvent) -> int:
	if event is InputEventKey:
		return Device.KEYBOARD
	if event is InputEventJoypadButton:
		return Device.GAMEPAD
	if event is InputEventJoypadMotion:
		var motion: InputEventJoypadMotion = event
		return Device.GAMEPAD if absf(motion.axis_value) >= STICK_DEADZONE else -1
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		return Device.TOUCH
	if event is InputEventMouseButton:
		return Device.KEYBOARD
	return -1


## Short label for one event, for example "Space", "A" or "LS Left".
static func event_text(event: InputEvent) -> String:
	if event is InputEventKey:
		var key: InputEventKey = event
		var code: Key = key.physical_keycode if key.physical_keycode != KEY_NONE else key.keycode
		return OS.get_keycode_string(code)
	if event is InputEventJoypadButton:
		var button: InputEventJoypadButton = event
		var fallback: String = "Btn %d" % button.button_index
		return PAD_BUTTONS.get(button.button_index, fallback)
	if event is InputEventJoypadMotion:
		var motion: InputEventJoypadMotion = event
		var stick: String = "LS" if motion.axis <= JOY_AXIS_LEFT_Y else "RS"
		if motion.axis == JOY_AXIS_TRIGGER_LEFT:
			return "LT"
		if motion.axis == JOY_AXIS_TRIGGER_RIGHT:
			return "RT"
		var horizontal: bool = motion.axis == JOY_AXIS_LEFT_X or motion.axis == JOY_AXIS_RIGHT_X
		if horizontal:
			return stick + (" Left" if motion.axis_value < 0.0 else " Right")
		return stick + (" Up" if motion.axis_value < 0.0 else " Down")
	if event is InputEventMouseButton:
		var mouse: InputEventMouseButton = event
		return "Mouse %d" % mouse.button_index
	return ""


## The four walking keys as one glyph: "WASD", on a gamepad the stick.
static func move_text(device: int) -> String:
	if device == Device.GAMEPAD:
		return "LS"
	var text: String = ""
	for action: StringName in [&"move_up", &"move_left", &"move_down", &"move_right"]:
		var one: String = action_text(action, device)
		text += one if one.length() <= 1 else " " + one
	return text.strip_edges()


## Glyph of the first binding of an action that matches the device. Empty for touch or
## when nothing is bound.
static func action_text(action: StringName, device: int) -> String:
	if device == Device.TOUCH or not InputMap.has_action(action):
		return ""
	for event: InputEvent in InputMap.action_get_events(action):
		var is_pad: bool = event is InputEventJoypadButton or event is InputEventJoypadMotion
		if device == Device.GAMEPAD and is_pad:
			return event_text(event)
		if device == Device.KEYBOARD and event is InputEventKey:
			return event_text(event)
	return ""
