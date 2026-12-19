class_name SettingsScreen
extends Control
## Settings overlay used from the main menu and the pause menu. Every change applies at
## once; the file is written when the screen closes.

signal closed

const UI_SCALES: Array[float] = [0.8, 0.9, 1.0, 1.1, 1.25, 1.5]
const LANGUAGE_CODES: PackedStringArray = ["", "en", "sk"]
const LANGUAGE_NAMES: PackedStringArray = ["SETTINGS_LANGUAGE_SYSTEM", "English", "Slovenčina"]
const WINDOW_MODES: PackedStringArray = [
	"SETTINGS_WINDOW_WINDOWED", "SETTINGS_WINDOW_BORDERLESS", "SETTINGS_WINDOW_FULLSCREEN"
]
const VOICE_MODES: PackedStringArray = [
	"SETTINGS_VOICE_OFF", "SETTINGS_VOICE_PUSH", "SETTINGS_VOICE_OPEN"
]

var _first_control: Control
var _listening_action: StringName = &""
var _listening_button: Button
var _bind_buttons: Dictionary[StringName, Button] = {}
var _closing: bool = false

@onready var _content: MarginContainer = %Content
@onready var _rows: VBoxContainer = %Rows
@onready var _hints: HintBar = %Hints
@onready var _reset: Button = %Reset
@onready var _back: Button = %Back


func _ready() -> void:
	_build_rows()
	_back.pressed.connect(close)
	_reset.pressed.connect(_on_reset)
	_hints.set_hints(
		[&"ui_left", &"ui_accept", &"ui_cancel"], ["HINT_CHANGE", "HINT_SELECT", "HINT_BACK"]
	)
	Events.input_device_changed.connect(_on_device_changed)
	UiOverlay.focus(_first_control)
	Juice.fade_in(self, 0.16)
	Juice.slide_in(_content, Vector2(0.0, 40.0), 0.3)


func _input(event: InputEvent) -> void:
	if _listening_action == &"":
		return
	var is_key: bool = event is InputEventKey
	var is_pad: bool = event is InputEventJoypadButton
	if not (is_key or is_pad) or not event.is_pressed() or event.is_echo():
		return
	get_viewport().set_input_as_handled()
	var action: StringName = _listening_action
	_listening_action = &""
	if not event.is_action(&"ui_cancel"):
		var swapped: StringName = Settings.rebind(action, _clean_event(event))
		Audio.play_ui(&"ui_confirm")
		if swapped != &"":
			Events.toast_requested.emit(
				tr("TOAST_CONTROLS_SWAPPED").format(
					{"key": InputGlyphs.event_text(event), "action": tr(_action_key(swapped))}
				)
			)
	_refresh_bindings()


func _unhandled_input(event: InputEvent) -> void:
	if _content.focus_behavior_recursive == Control.FOCUS_BEHAVIOR_DISABLED:
		return
	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		Audio.play_ui(&"ui_back")
		close()


func close() -> void:
	if _closing:
		return
	_closing = true
	Settings.save()
	UiOverlay.close(self)
	closed.emit()


func is_listening() -> bool:
	return _listening_action != &""


func _build_rows() -> void:
	var data: SettingsData = Settings.data
	_section("SETTINGS_AUDIO")
	_first_control = _slider("SETTINGS_MASTER", data.master_volume, Settings.set_master_volume)
	_slider("SETTINGS_MUSIC", data.music_volume, Settings.set_music_volume)
	_slider("SETTINGS_SFX", data.sfx_volume, Settings.set_sfx_volume)
	_cycle("SETTINGS_VOICE", VOICE_MODES, int(data.voice_mode), _on_voice_mode)
	_slider("SETTINGS_VOICE_VOLUME", data.voice_volume, Settings.set_voice_volume)

	_section("SETTINGS_DISPLAY")
	_cycle("SETTINGS_WINDOW_MODE", WINDOW_MODES, int(data.window_mode), _on_window_mode)
	_switch("SETTINGS_VSYNC", data.vsync, Settings.set_vsync)
	var scales: PackedStringArray = PackedStringArray()
	for scale_option: float in UI_SCALES:
		scales.append("%d%%" % roundi(scale_option * 100.0))
	_cycle("SETTINGS_UI_SCALE", scales, _nearest_scale(data.ui_scale), _on_ui_scale)

	_section("SETTINGS_ACCESSIBILITY")
	var language: int = maxi(LANGUAGE_CODES.find(data.language), 0)
	_cycle("SETTINGS_LANGUAGE", LANGUAGE_NAMES, language, _on_language)
	_switch("SETTINGS_REDUCED_MOTION", data.reduced_motion, Settings.set_reduced_motion)
	_slider("SETTINGS_SCREEN_SHAKE", data.screen_shake, Settings.set_screen_shake)
	_switch("SETTINGS_COLOR_SAFE", data.color_safe_palette, Settings.set_color_safe_palette)
	_switch("SETTINGS_FLASHES", data.flashes, Settings.set_flashes)

	_section("SETTINGS_CONTROLS")
	for action: StringName in Settings.REMAPPABLE_ACTIONS:
		_binding(action)
	var reset_controls: Button = Button.new()
	reset_controls.theme_type_variation = &"SmallButton"
	reset_controls.text = "SETTINGS_RESET_CONTROLS"
	reset_controls.pressed.connect(_on_reset_controls)
	_row("", reset_controls)
	_refresh_bindings()


func _section(title: String) -> void:
	var label: Label = Label.new()
	label.theme_type_variation = &"SectionLabel"
	label.text = title
	label.uppercase = true
	var holder: MarginContainer = MarginContainer.new()
	holder.add_theme_constant_override("margin_top", 18 if _rows.get_child_count() > 0 else 0)
	holder.add_theme_constant_override("margin_left", 8)
	holder.add_child(label)
	_rows.add_child(holder)


func _row(title: String, control: Control) -> void:
	var panel: PanelContainer = PanelContainer.new()
	panel.theme_type_variation = &"RowPanel"
	var box: HBoxContainer = HBoxContainer.new()
	box.custom_minimum_size = Vector2(0.0, 60.0)
	panel.add_child(box)
	var label: Label = Label.new()
	label.text = title
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_child(label)
	control.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	box.add_child(control)
	_rows.add_child(panel)


func _slider(title: String, value: float, setter: Callable) -> HSlider:
	var holder: HBoxContainer = HBoxContainer.new()
	holder.add_theme_constant_override("separation", 20)
	var slider: HSlider = HSlider.new()
	slider.min_value = 0.0
	slider.max_value = 1.0
	slider.step = 0.05
	slider.value = value
	slider.custom_minimum_size = Vector2(380.0, 44.0)
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	holder.add_child(slider)
	var percent: Label = Label.new()
	percent.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	percent.custom_minimum_size = Vector2(96.0, 0.0)
	percent.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	percent.text = "%d%%" % roundi(value * 100.0)
	holder.add_child(percent)
	slider.value_changed.connect(_on_slider_changed.bind(percent, setter))
	_row(title, holder)
	return slider


func _on_slider_changed(value: float, percent: Label, setter: Callable) -> void:
	percent.text = "%d%%" % roundi(value * 100.0)
	setter.call(value)
	Audio.play_ui(&"ui_hover")


func _switch(title: String, value: bool, setter: Callable) -> CheckButton:
	var toggle: CheckButton = CheckButton.new()
	toggle.button_pressed = value
	toggle.toggled.connect(setter)
	_row(title, toggle)
	return toggle


func _cycle(title: String, options: PackedStringArray, current: int, handler: Callable) -> void:
	var cycle: OptionCycle = OptionCycle.new()
	cycle.set_options(options, current)
	cycle.selected.connect(handler)
	_row(title, cycle)


func _binding(action: StringName) -> void:
	var button: Button = Button.new()
	button.theme_type_variation = &"SmallButton"
	button.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	button.custom_minimum_size = Vector2(300.0, 52.0)
	button.pressed.connect(_on_bind_pressed.bind(action, button))
	_bind_buttons[action] = button
	_row(_action_key(action), button)


static func _action_key(action: StringName) -> String:
	return "ACTION_" + String(action).to_upper()


func _refresh_bindings() -> void:
	for action: StringName in _bind_buttons:
		var button: Button = _bind_buttons[action]
		if action == _listening_action:
			button.text = tr("SETTINGS_PRESS_KEY")
			continue
		var device: int = InputHints.device
		if device == InputGlyphs.Device.TOUCH:
			device = InputGlyphs.Device.KEYBOARD
		var glyph: String = InputGlyphs.action_text(action, device)
		button.text = glyph if not glyph.is_empty() else "-"


func _on_bind_pressed(action: StringName, button: Button) -> void:
	_listening_action = action
	_listening_button = button
	_refresh_bindings()


func _on_device_changed(_device: int) -> void:
	if not is_listening():
		_refresh_bindings()


func _on_voice_mode(index: int) -> void:
	Settings.set_voice_mode(index as SettingsData.VoiceMode)


func _on_window_mode(index: int) -> void:
	Settings.set_window_mode(index as SettingsData.WindowMode)


func _on_ui_scale(index: int) -> void:
	Settings.set_ui_scale(UI_SCALES[index])


func _on_language(index: int) -> void:
	Settings.set_language(LANGUAGE_CODES[index])
	_refresh_bindings()


func _on_reset_controls() -> void:
	Settings.reset_bindings()
	_refresh_bindings()
	Events.toast_requested.emit("TOAST_CONTROLS_RESET")


func _on_reset() -> void:
	var dialog: ConfirmDialog = ConfirmDialog.create(
		"SETTINGS_RESET_TITLE", "SETTINGS_RESET_TEXT", "SETTINGS_RESET_CONFIRM"
	)
	UiOverlay.open(_content, dialog, self)
	dialog.finished.connect(_on_reset_answer)


func _on_reset_answer(confirmed: bool) -> void:
	if not confirmed:
		return
	Settings.reset_to_defaults()
	for child: Node in _rows.get_children():
		_rows.remove_child(child)
		child.queue_free()
	_bind_buttons.clear()
	_build_rows()
	UiOverlay.focus(_first_control)
	Events.toast_requested.emit("TOAST_SETTINGS_RESET")


static func _nearest_scale(value: float) -> int:
	var best: int = 0
	for index: int in UI_SCALES.size():
		if absf(UI_SCALES[index] - value) < absf(UI_SCALES[best] - value):
			best = index
	return best


## Copy with only what identifies the binding, so the saved file stays small and stable.
static func _clean_event(event: InputEvent) -> InputEvent:
	if event is InputEventKey:
		var source: InputEventKey = event
		var key: InputEventKey = InputEventKey.new()
		key.physical_keycode = source.physical_keycode
		if key.physical_keycode == KEY_NONE:
			key.keycode = source.keycode
		return key
	if event is InputEventJoypadButton:
		var pad_source: InputEventJoypadButton = event
		var pad: InputEventJoypadButton = InputEventJoypadButton.new()
		pad.button_index = pad_source.button_index
		return pad
	return event
