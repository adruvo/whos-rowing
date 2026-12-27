class_name WelcomeScreen
extends MenuModal
## Asked once, at the very first start: language, text size, motion, flashes, colors and voice, so
## nobody has to find the settings before they can read or bear the game.

const SCALES: PackedFloat32Array = [1.0, 1.15, 1.3, 1.5]

var _first: Control
var _asks_voice: bool = false


func _ready() -> void:
	name = "WelcomeScreen"
	frame("WELCOME_TITLE", 980.0)
	add_text("WELCOME_TEXT")
	var data: SettingsData = Settings.data
	var languages: PackedStringArray = ["English", "Slovenčina"]
	var codes: PackedStringArray = ["en", "sk"]
	var language: int = maxi(codes.find(Settings.current_language()), 0)
	_first = _cycle(
		"SETTINGS_LANGUAGE",
		languages,
		language,
		func(index: int) -> void: Settings.set_language(codes[index])
	)
	_first.name = "Language"
	var sizes: PackedStringArray = PackedStringArray()
	for size: float in SCALES:
		sizes.append("%d%%" % roundi(size * 100.0))
	var current: int = 0
	for index: int in SCALES.size():
		if absf(SCALES[index] - data.ui_scale) < absf(SCALES[current] - data.ui_scale):
			current = index
	var size_row: OptionCycle = _cycle("SETTINGS_UI_SCALE", sizes, current, _on_size)
	size_row.name = "Size"
	_toggle("SETTINGS_REDUCED_MOTION", data.reduced_motion, Settings.set_reduced_motion)
	_toggle("SETTINGS_FLASHES", data.flashes, Settings.set_flashes)
	_toggle("SETTINGS_COLOR_SAFE", data.color_safe_palette, Settings.set_color_safe_palette)
	if VoiceAsk.platform().is_available():
		column.add_child(VoiceAsk.new())
		_asks_voice = true
	add_text("WELCOME_LATER")
	var go: Button = add_button("WELCOME_GO", true)
	go.name = "Go"
	go.pressed.connect(close)
	finish(true)
	UiOverlay.focus(_first)


func close() -> void:
	Settings.set_welcomed()
	if _asks_voice:
		Settings.set_voice_asked()
	Settings.save()
	super()


func _cycle(title: String, names: PackedStringArray, at: int, handler: Callable) -> OptionCycle:
	var row: HBoxContainer = HBoxContainer.new()
	var label: Label = Label.new()
	label.text = title
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	var cycle: OptionCycle = OptionCycle.new()
	cycle.set_options(names, at)
	cycle.selected.connect(handler)
	row.add_child(cycle)
	column.add_child(row)
	return cycle


func _toggle(title: String, value: bool, setter: Callable) -> void:
	var toggle: CheckButton = CheckButton.new()
	toggle.text = title
	toggle.button_pressed = value
	toggle.toggled.connect(setter)
	column.add_child(toggle)


func _on_size(index: int) -> void:
	Settings.set_ui_scale(SCALES[index])
