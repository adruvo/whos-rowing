extends Node
## Tracks which input device the player used last so hints can show the right glyphs.

## Stands for all four walking actions in a list of hints: "WASD", "LS".
const MOVE: StringName = &"move"

var device: int = InputGlyphs.Device.KEYBOARD


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if DisplayServer.is_touchscreen_available() and OS.has_feature("mobile"):
		device = InputGlyphs.Device.TOUCH


func _input(event: InputEvent) -> void:
	var seen: int = InputGlyphs.device_for_event(event)
	if seen < 0:
		return
	if seen == InputGlyphs.Device.GAMEPAD:
		var on_deck: bool = OS.get_environment("SteamDeck") == "1"
		var style: InputGlyphs.PadStyle = InputGlyphs.style_for(
			Input.get_joy_name(event.device), on_deck
		)
		if style != InputGlyphs.pad_style:
			InputGlyphs.pad_style = style
			Events.input_device_changed.emit(device)
	set_device(seen)


func set_device(new_device: int) -> void:
	if new_device == device:
		return
	device = new_device
	Events.input_device_changed.emit(device)


## Glyph text for an action on the current device, for example "Enter" or "A".
func glyph(action: StringName) -> String:
	if action == MOVE:
		return InputGlyphs.move_text(device)
	return InputGlyphs.action_text(action, device)
