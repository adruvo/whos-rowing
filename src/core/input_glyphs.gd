class_name InputGlyphs
extends RefCounted
## Text glyphs for input hints, chosen by the device the player used last.
## Replace the text with icon textures per game if wanted; the lookup stays the same.

enum Device { KEYBOARD, GAMEPAD, TOUCH }
## Button names differ by the pad in the hand. Godot reports buttons by position (A is the
## bottom face button everywhere), so only the names change.
enum PadStyle { XBOX, PLAYSTATION, NINTENDO, DECK }

const STICK_DEADZONE: float = 0.5
## Per style: bottom, right, left, top face button, back, start, left and right shoulder,
## left and right trigger, left and right stick press. One flat list, PAD_NAMES_PER entries
## per style.
const PAD_NAMES_PER: int = 12
const PAD_NAMES: PackedStringArray = [
	"A",
	"B",
	"X",
	"Y",
	"View",
	"Menu",
	"LB",
	"RB",
	"LT",
	"RT",
	"LS",
	"RS",
	"Cross",
	"Circle",
	"Square",
	"Triangle",
	"Create",
	"Options",
	"L1",
	"R1",
	"L2",
	"R2",
	"L3",
	"R3",
	"B",
	"A",
	"Y",
	"X",
	"-",
	"+",
	"L",
	"R",
	"ZL",
	"ZR",
	"LS",
	"RS",
	"A",
	"B",
	"X",
	"Y",
	"View",
	"Menu",
	"L1",
	"R1",
	"L2",
	"R2",
	"L3",
	"R3",
]
const PAD_ORDER: Array[JoyButton] = [
	JOY_BUTTON_A,
	JOY_BUTTON_B,
	JOY_BUTTON_X,
	JOY_BUTTON_Y,
	JOY_BUTTON_BACK,
	JOY_BUTTON_START,
	JOY_BUTTON_LEFT_SHOULDER,
	JOY_BUTTON_RIGHT_SHOULDER,
]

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

## The sticks when they are moved, the same on every pad. "L3" names a press of the stick on
## a PlayStation pad and the Deck, and "L3 Walk" sent players clicking the stick.
const LEFT_STICK: String = "LS"
const RIGHT_STICK: String = "RS"
## A trigger or a stick has to be pushed so far to be meant.
const BIND_PUSH: float = 0.6
const WHEEL: Array[MouseButton] = [
	MOUSE_BUTTON_WHEEL_UP,
	MOUSE_BUTTON_WHEEL_DOWN,
	MOUSE_BUTTON_WHEEL_LEFT,
	MOUSE_BUTTON_WHEEL_RIGHT
]

## The style of the pad used last, set by InputHints.
static var pad_style: PadStyle = PadStyle.XBOX


## True when a pad was just plugged in beside another and nobody was told yet that the game
## has no couch co-op: every pad moves the one rower of this machine.
static func tells_one_rower(pads: int, told: bool) -> bool:
	return pads >= 2 and not told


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


## What a player pressed to bind it to something: a key, a mouse button, a pad button, a trigger or
## a stick pushed far. Only what tells it apart is kept, so the saved file stays small. Null for
## everything else (a moving mouse, a stick at rest, the wheel).
static func binding_of(event: InputEvent) -> InputEvent:
	if event is InputEventJoypadMotion:
		var push: InputEventJoypadMotion = event
		if absf(push.axis_value) < BIND_PUSH:
			return null
		var motion: InputEventJoypadMotion = InputEventJoypadMotion.new()
		motion.axis = push.axis
		motion.axis_value = signf(push.axis_value)
		return motion
	if not event.is_pressed() or event.is_echo():
		return null
	if event is InputEventKey:
		var source: InputEventKey = event
		var key: InputEventKey = InputEventKey.new()
		key.physical_keycode = source.physical_keycode
		if key.physical_keycode == KEY_NONE:
			key.keycode = source.keycode
		return key
	if event is InputEventMouseButton:
		var click: InputEventMouseButton = event
		if click.button_index in WHEEL:
			return null
		var mouse: InputEventMouseButton = InputEventMouseButton.new()
		mouse.button_index = click.button_index
		return mouse
	if event is InputEventJoypadButton:
		var pad_source: InputEventJoypadButton = event
		var pad: InputEventJoypadButton = InputEventJoypadButton.new()
		pad.button_index = pad_source.button_index
		return pad
	return null


## True when two bindings are the same key or the same pad button. A key bound by its
## physical place and one bound by its label count as the same when the codes agree.
static func same_input(a: InputEvent, b: InputEvent) -> bool:
	if a is InputEventKey and b is InputEventKey:
		var left: InputEventKey = a
		var right: InputEventKey = b
		var left_code: Key = (
			left.physical_keycode if left.physical_keycode != KEY_NONE else left.keycode
		)
		var right_code: Key = (
			right.physical_keycode if right.physical_keycode != KEY_NONE else right.keycode
		)
		return left_code != KEY_NONE and left_code == right_code
	if a is InputEventJoypadButton and b is InputEventJoypadButton:
		var first: InputEventJoypadButton = a
		var second: InputEventJoypadButton = b
		return first.button_index == second.button_index
	if a is InputEventMouseButton and b is InputEventMouseButton:
		var click: InputEventMouseButton = a
		var other_click: InputEventMouseButton = b
		return click.button_index == other_click.button_index
	if a is InputEventJoypadMotion and b is InputEventJoypadMotion:
		var push: InputEventJoypadMotion = a
		var other_push: InputEventJoypadMotion = b
		return push.axis == other_push.axis and push.axis_value * other_push.axis_value > 0.0
	return false


## Short label for one event, for example "Space", "A" or "LS Left".
static func event_text(event: InputEvent) -> String:
	if event is InputEventKey:
		var key: InputEventKey = event
		var code: Key = key.physical_keycode if key.physical_keycode != KEY_NONE else key.keycode
		return OS.get_keycode_string(code)
	if event is InputEventJoypadButton:
		var button: InputEventJoypadButton = event
		return button_text(button.button_index, pad_style)
	if event is InputEventJoypadMotion:
		var motion: InputEventJoypadMotion = event
		var stick: String = LEFT_STICK if motion.axis <= JOY_AXIS_LEFT_Y else RIGHT_STICK
		if motion.axis == JOY_AXIS_TRIGGER_LEFT:
			return _pad_name(8)
		if motion.axis == JOY_AXIS_TRIGGER_RIGHT:
			return _pad_name(9)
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
		return LEFT_STICK
	var text: String = ""
	for action: StringName in [&"move_up", &"move_left", &"move_down", &"move_right"]:
		var one: String = action_text(action, device)
		text += one if one.length() <= 1 else " " + one
	return text.strip_edges()


## Left and right in a menu as one glyph: "Left Right", on a gamepad the d-pad. One side
## alone ("D-Left") read as if only that side changed a value.
static func sideways_text(device: int) -> String:
	if device == Device.GAMEPAD:
		return "D-pad"
	if device == Device.TOUCH:
		return ""
	return "%s %s" % [action_text(&"ui_left", device), action_text(&"ui_right", device)]


## Glyph of the first binding of an action that matches the device. Empty for touch or
## when nothing is bound.
static func action_text(action: StringName, device: int) -> String:
	if device == Device.TOUCH or not InputMap.has_action(action):
		return ""
	for event: InputEvent in InputMap.action_get_events(action):
		var is_pad: bool = event is InputEventJoypadButton or event is InputEventJoypadMotion
		if device == Device.GAMEPAD and is_pad:
			return event_text(event)
		if device == Device.KEYBOARD and (event is InputEventKey or event is InputEventMouseButton):
			return event_text(event)
	return ""


## Name of a pad button for a style, for example "Cross" for the bottom button of a
## PlayStation pad. Sticks presses and the d-pad have no style of their own.
static func button_text(button: int, style: PadStyle) -> String:
	var at: int = PAD_ORDER.find(button)
	if at >= 0:
		return PAD_NAMES[int(style) * PAD_NAMES_PER + at]
	if button == JOY_BUTTON_LEFT_STICK:
		return PAD_NAMES[int(style) * PAD_NAMES_PER + 10]
	if button == JOY_BUTTON_RIGHT_STICK:
		return PAD_NAMES[int(style) * PAD_NAMES_PER + 11]
	return PAD_BUTTONS.get(button, "Btn %d" % button)


## Style from the name the system gives a pad, and whether the game runs on a Steam Deck.
static func style_for(joy_name: String, on_deck: bool = false) -> PadStyle:
	var name: String = joy_name.to_lower()
	if on_deck and (name.contains("steam") or name.contains("deck") or name.is_empty()):
		return PadStyle.DECK
	for word: String in ["playstation", "dualsense", "dualshock", "ps4", "ps5", "sony"]:
		if name.contains(word):
			return PadStyle.PLAYSTATION
	for word: String in ["nintendo", "switch", "joy-con", "pro controller"]:
		if name.contains(word):
			return PadStyle.NINTENDO
	if name.contains("steam deck"):
		return PadStyle.DECK
	return PadStyle.XBOX


static func _pad_name(index: int) -> String:
	return PAD_NAMES[int(pad_style) * PAD_NAMES_PER + index]
