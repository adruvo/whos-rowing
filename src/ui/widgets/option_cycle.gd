class_name OptionCycle
extends HBoxContainer
## One-of-many selector: "< Value >". Left / right changes it with keyboard or gamepad,
## the arrows work with mouse and touch. Friendlier on a gamepad than a dropdown.

signal selected(index: int)

const LABEL_WIDTH: float = 300.0

var index: int = 0

var _options: PackedStringArray = PackedStringArray()
var _label: Label
var _previous: Button
var _next: Button


func _init() -> void:
	focus_mode = Control.FOCUS_ALL
	add_theme_constant_override("separation", 8)
	_previous = _arrow("<", -1)
	_label = Label.new()
	_label.custom_minimum_size = Vector2(LABEL_WIDTH, 0.0)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_label)
	_next = _arrow(">", 1)
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)


## Room for the longest value, less than LABEL_WIDTH in a narrow row.
func set_value_width(width: float) -> void:
	_label.custom_minimum_size.x = width


## options are translation keys or plain text.
func set_options(options: PackedStringArray, current: int) -> void:
	_options = options
	index = clampi(current, 0, maxi(options.size() - 1, 0))
	_refresh()


## Shows another value without telling anybody.
func show_option(current: int) -> void:
	index = clampi(current, 0, maxi(_options.size() - 1, 0))
	_refresh()


func current_text() -> String:
	return _label.text


func step(direction: int) -> void:
	if _options.is_empty():
		return
	index = posmod(index + direction, _options.size())
	_refresh()
	Audio.play_ui(&"ui_click")
	selected.emit(index)


func _gui_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_left", true):
		step(-1)
		accept_event()
	elif event.is_action_pressed(&"ui_right", true) or event.is_action_pressed(&"ui_accept"):
		step(1)
		accept_event()


func _draw() -> void:
	if has_focus():
		var ring: StyleBox = get_theme_stylebox(&"focus", &"SmallButton")
		draw_style_box(ring, Rect2(Vector2.ZERO, size))


func _arrow(text: String, direction: int) -> Button:
	var button: Button = Button.new()
	button.theme_type_variation = &"SmallButton"
	button.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(56.0, 52.0)
	button.pressed.connect(step.bind(direction))
	add_child(button)
	return button


func _refresh() -> void:
	_label.text = _options[index] if index < _options.size() else ""
