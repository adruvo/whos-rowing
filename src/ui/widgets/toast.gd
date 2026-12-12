class_name Toast
extends Control
## Short message at the top of the screen. Shown through Events.toast_requested.

const VISIBLE_SECONDS: float = 2.6
const TOP_MARGIN: float = 56.0

var _panel: PanelContainer
var _label: Label
var _tween: Tween


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel = PanelContainer.new()
	_panel.theme_type_variation = &"ToastPanel"
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.visible = false
	add_child(_panel)
	_label = Label.new()
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_panel.add_child(_label)


func current_text() -> String:
	return _label.text if _panel.visible else ""


## text is a translation key or plain text.
func show_message(text: String) -> void:
	_label.text = text
	_panel.visible = true
	_panel.modulate.a = 0.0
	_panel.reset_size()
	var width: float = _panel.get_combined_minimum_size().x
	var rest: Vector2 = Vector2((size.x - width) * 0.5, TOP_MARGIN)
	var slide: float = 0.0 if Juice.reduced_motion else 40.0
	_panel.position = rest - Vector2(0.0, slide)
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = create_tween()
	_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_tween.set_parallel(true)
	_tween.tween_property(_panel, "modulate:a", 1.0, 0.18)
	_tween.tween_property(_panel, "position", rest, 0.24).set_trans(Tween.TRANS_CUBIC).set_ease(
		Tween.EASE_OUT
	)
	_tween.set_parallel(false)
	_tween.tween_interval(VISIBLE_SECONDS)
	_tween.tween_property(_panel, "modulate:a", 0.0, 0.3)
	_tween.tween_callback(_panel.hide)
