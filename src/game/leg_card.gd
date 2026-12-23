class_name LegCard
extends VBoxContainer
## The name of a leg on the picture itself, for a few seconds after the crew cast off: what to look
## out for, and what to call this leg tomorrow. No plate, no pictures, gone before the first rock.

## It waits until the shout of the departure is over (s), stays and goes.
const WAIT: float = 1.1
const STAY: float = 2.6
const FADE: float = 0.45
const TOP: float = 206.0

var _small: Label = Label.new()
var _big: Label = Label.new()
var _tween: Tween


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	alignment = BoxContainer.ALIGNMENT_CENTER
	add_theme_constant_override("separation", -4)
	for label: Label in [_small, _big]:
		label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.theme_type_variation = &"PopLabel"
		add_child(label)
	_small.add_theme_font_size_override("font_size", 30)
	_big.add_theme_font_size_override("font_size", 76)
	_big.add_theme_color_override("font_color", Color("fff6df"))
	_small.add_theme_color_override("font_color", Palette.ACCENT)
	visible = false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	offset_top = TOP


## The line of the first lesson hangs where the name would be: then it goes under it. bottom: the
## lower edge of that line, 0 without one.
func make_room(bottom: float) -> void:
	offset_top = maxf(TOP, bottom + 10.0)


## small: the river and which of its legs this is.
func announce(title: String, small: String) -> void:
	_big.text = title
	_small.text = small
	if _tween != null:
		_tween.kill()
	visible = true
	modulate.a = 0.0
	_tween = create_tween()
	_tween.tween_interval(WAIT)
	_tween.tween_property(self, "modulate:a", 1.0, FADE)
	_tween.tween_interval(STAY)
	_tween.tween_property(self, "modulate:a", 0.0, FADE)
	_tween.tween_callback(hide)


## The leg is over before the name was gone: panels come now.
func leave() -> void:
	if _tween != null:
		_tween.kill()
	hide()


func text() -> String:
	return _big.text
