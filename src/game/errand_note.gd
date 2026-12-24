class_name ErrandNote
extends Control
## The secret letter in the corner: a folded envelope for everybody, also for those whose letter is
## empty, so that a look at somebody's screen tells nothing. It opens only while the key is held, or
## a finger, and never by itself: somebody may be watching.

const FOLDED: Vector2 = Vector2(92.0, 62.0)
const SHEET: float = 500.0
const PAPER: Color = Color("fbf3df")
const PAPER_SHADE: Color = Color("e4d3ae")
const INK: Color = Color("4a3a2a")
const WAX: Color = Color("c8372d")
const WAX_DONE: Color = Color("3f9a5c")
## Seconds the key stays beside the envelope on a new leg.
const LESSON: float = 9.0

var _letter: SecretLetter = SecretLetter.new()
var _sheet: PanelContainer = PanelContainer.new()
var _title: Label = Label.new()
var _text: Label = Label.new()
var _more: Label = Label.new()
var _cap: GlyphCap = GlyphCap.new()
var _lesson: float = 0.0
var _touched: bool = false
var _pulse: float = 0.0


func _init() -> void:
	name = "ErrandNote"
	visible = false
	custom_minimum_size = FOLDED
	size = FOLDED
	mouse_filter = Control.MOUSE_FILTER_STOP


func _ready() -> void:
	_cap.tall = 34.0
	_cap.position = Vector2(FOLDED.x + 12.0, 14.0)
	add_child(_cap)
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = PAPER
	box.border_color = PAPER_SHADE
	box.set_border_width_all(4)
	box.set_corner_radius_all(10)
	box.set_content_margin_all(26.0)
	box.shadow_color = Color(0.0, 0.0, 0.0, 0.35)
	box.shadow_size = 10
	_sheet.add_theme_stylebox_override("panel", box)
	_sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sheet.custom_minimum_size = Vector2(SHEET, 0.0)
	_sheet.visible = false
	add_child(_sheet)
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	_sheet.add_child(column)
	_title.theme_type_variation = &"SectionLabel"
	_title.text = "LETTER_TITLE"
	_title.add_theme_color_override("font_color", WAX)
	column.add_child(_title)
	for label: Label in [_text, _more]:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		# A wrapped text without a width asks for a line per letter.
		label.custom_minimum_size.x = SHEET - 52.0
		label.add_theme_constant_override("outline_size", 0)
		label.add_theme_color_override("font_color", INK)
		label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		column.add_child(label)
	_text.theme_type_variation = &"BigLabel"


## A letter came: a new leg, or something about the errand has changed.
func take(letter: SecretLetter) -> void:
	var was_done: bool = _letter.is_done and _letter.leg == letter.leg
	var is_new: bool = letter.leg != _letter.leg or not visible
	_letter = letter
	if letter.is_done and not was_done and not letter.is_empty():
		# Only this player hears it.
		Audio.play_ui(&"ui_confirm")
		_pulse = 1.0
	if is_new:
		_lesson = LESSON
	_write()


func letter() -> SecretLetter:
	return _letter


## on: there is a leg with letters. can_read: nothing else has the keys.
func show_on_leg(on: bool, can_read: bool, delta: float) -> void:
	if on and not visible:
		visible = true
		Juice.pop(self, 0.3, 0.5)
	elif not on:
		visible = false
		_touched = false
	if not visible:
		return
	_lesson = maxf(_lesson - delta, 0.0)
	_cap.visible = _lesson > 0.0 and InputHints.device != InputGlyphs.Device.TOUCH
	var opens: bool = can_read and (Input.is_action_pressed(&"letter") or _touched)
	if opens != _sheet.visible:
		_sheet.visible = opens
		_sheet.reset_size.call_deferred()
		Audio.play_ui(&"ui_hover")
	if _cap.visible:
		_cap.text = InputHints.glyph(&"letter")
		_cap.visible = not opens
	if _pulse > 0.0:
		_pulse = maxf(_pulse - delta * 2.0, 0.0)
		queue_redraw()


func is_open() -> bool:
	return visible and _sheet.visible


func shown_text() -> String:
	return _text.text


func _write() -> void:
	if not is_node_ready():
		return
	var keys: Array[String] = []
	if _letter.is_void:
		_text.text = tr("LETTER_VOID")
	elif _letter.is_empty():
		_text.text = tr("LETTER_EMPTY")
	else:
		_text.text = tr(ErrandDefs.text_key(_letter.errand))
		var goal: int = ErrandDefs.GOALS[_letter.errand]
		if _letter.is_done:
			keys.append(tr("LETTER_DONE"))
		elif goal > 1 and not ErrandDefs.is_timed(_letter.errand):
			keys.append(tr("LETTER_STEPS").format({"now": _letter.steps, "goal": goal}))
		keys.append(tr("LETTER_NOTE"))
	_more.text = "\n".join(keys)
	_more.visible = not keys.is_empty()
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	var button: InputEventMouseButton = event as InputEventMouseButton
	if button != null and button.button_index == MOUSE_BUTTON_LEFT:
		_touched = button.pressed
		accept_event()


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED:
		_write()
	elif what == NOTIFICATION_MOUSE_EXIT:
		_touched = false


func _draw() -> void:
	var box: Rect2 = Rect2(Vector2.ZERO, FOLDED)
	var plate: StyleBoxFlat = StyleBoxFlat.new()
	plate.bg_color = PAPER
	plate.border_color = PAPER_SHADE
	plate.set_border_width_all(3)
	plate.set_corner_radius_all(7)
	plate.shadow_color = Color(0.0, 0.0, 0.0, 0.3)
	plate.shadow_size = 5
	draw_style_box(plate, box)
	var middle: Vector2 = Vector2(box.size.x * 0.5, box.size.y * 0.56)
	for corner: Vector2 in [Vector2(4.0, 4.0), Vector2(box.size.x - 4.0, 4.0)]:
		draw_line(corner, middle, PAPER_SHADE.darkened(0.12), 3.0, true)
	# The seal: red while there may be something to do, green when it is done. An empty letter
	# looks like any other.
	var wax: Color = WAX_DONE if _letter.is_done else WAX
	var radius: float = 13.0 + 6.0 * _pulse
	draw_circle(middle, radius, wax.darkened(0.25), true, -1.0, true)
	draw_circle(middle, radius - 3.0, wax, true, -1.0, true)
	if _letter.is_done:
		var tick: PackedVector2Array = [
			middle + Vector2(-5.0, 0.0), middle + Vector2(-1.0, 4.0), middle + Vector2(6.0, -5.0)
		]
		draw_polyline(tick, PAPER, 3.0, true)
