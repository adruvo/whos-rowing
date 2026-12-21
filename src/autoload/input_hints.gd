extends Node
## Tracks which input device the player used last so hints can show the right glyphs.

## Stands for all four walking actions in a list of hints: "WASD", "LS".
const MOVE: StringName = &"move"
## Stands for left and right in a menu: "Left Right", "D-pad".
const SIDEWAYS: StringName = &"sideways"

var device: int = InputGlyphs.Device.KEYBOARD
## The second pad was explained in this run.
var _told_one_rower: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if DisplayServer.is_touchscreen_available() and OS.has_feature("mobile"):
		device = InputGlyphs.Device.TOUCH
	Input.joy_connection_changed.connect(_on_joy_connection_changed)


## A pad plugged in beside another looks like couch co-op. There is none, so the player hears
## it once. Pads already there at the start are not counted (Steam may show the Deck twice).
func _on_joy_connection_changed(_pad: int, connected: bool) -> void:
	var pads: int = Input.get_connected_joypads().size()
	if connected and InputGlyphs.tells_one_rower(pads, _told_one_rower):
		_told_one_rower = true
		Events.toast_requested.emit("PADS_ONE_ROWER")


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
	if action == SIDEWAYS:
		return InputGlyphs.sideways_text(device)
	return InputGlyphs.action_text(action, device)
