class_name CallWheel
extends Control
## The wheel of quick calls: open it, push the mouse, the stick or the move keys toward a
## call, let go. Nothing happens in the middle, so it can be closed without a word.

const RING: float = 212.0
const PETAL: float = 76.0

var picked: int = -1

var _mouse_from: Vector2 = Vector2.ZERO
var _labels: Array[Label] = []


func _init() -> void:
	name = "CallWheel"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for call: int in CallDefs.count():
		var label: Label = Label.new()
		label.add_theme_color_override("font_color", Color("21303f"))
		label.add_theme_font_size_override("font_size", 23)
		label.text = CallDefs.name_key(call)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(label)
		_labels.append(label)


func open() -> void:
	picked = -1
	visible = true
	_mouse_from = get_viewport().get_mouse_position()
	for call: int in _labels.size():
		var label: Label = _labels[call]
		label.reset_size()
		label.position = _place(call) + Vector2(-label.size.x * 0.5, PETAL * 0.14)
	queue_redraw()


func close() -> void:
	visible = false


## Follows the keys, the stick or the mouse. Call every frame while it is open.
func track() -> void:
	var push: Vector2 = Input.get_vector(&"move_left", &"move_right", &"move_up", &"move_down")
	if push.length() < 0.35:
		push = (get_viewport().get_mouse_position() - _mouse_from) / 90.0
	var now: int = CallDefs.at_direction(push)
	if now >= 0 and now != picked:
		picked = now
		Audio.play_ui(&"ui_hover")
		queue_redraw()


func _place(call: int) -> Vector2:
	return size * 0.5 + CallDefs.PLACES[call] * RING


func _draw() -> void:
	draw_circle(size * 0.5, RING + PETAL + 14.0, Color(Palette.BACKGROUND_DEEP, 0.42))
	for call: int in CallDefs.count():
		var at: Vector2 = _place(call)
		var chosen: bool = call == picked
		var radius: float = PETAL * (1.14 if chosen else 1.0)
		draw_circle(at, radius + 5.0, Color("1c4b63"))
		draw_circle(at, radius, Palette.ACCENT if chosen else Color("fff6e0"))
		CallIcon.draw(self, call, at - Vector2(0.0, 20.0), 50.0, color_of(call))


## Orders are strong colors, the friendly ones warm.
static func color_of(call: int) -> Color:
	match call:
		CallDefs.Call.STOP, CallDefs.Call.OOPS:
			return Color("d8412f")
		CallDefs.Call.BAIL:
			return Color("1b86c9")
		CallDefs.Call.NICE, CallDefs.Call.LOOK:
			return Color("c9741a")
	return Color("1d7a52")
