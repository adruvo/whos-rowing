class_name PrankPoster
extends Control
## A prank on the screen itself: a big word like in a comic beside the boat, in the color of whom
## it happened to, and the photograph of it in the corner for two seconds, with the names of both.
## Nothing of the river ahead is covered and nobody's oar stops for it.

const WORD_SECONDS: float = 1.35
const PHOTO_SECONDS: float = 2.6
const FADE: float = 0.22
const WORD_SIZE: int = 52
const PICTURE: Vector2 = Vector2(320.0, 240.0)
const SPIKES: int = 13
const LONGEST_LINE: float = 330.0
const INK: Color = Color("2b2320")
## Room from the edge and below the plate of the hull.
const CORNER: Vector2 = Vector2(48.0, 116.0)
const TILT: float = 0.035

var _word: String = ""
var _lines: PackedStringArray = PackedStringArray()
var _word_at: Vector2 = Vector2.ZERO
var _word_color: Color = Color.WHITE
var _word_age: float = INF
var _card: PanelContainer
var _view: TextureRect = TextureRect.new()
var _by: Label
var _whom: Label
var _card_age: float = INF


func _ready() -> void:
	name = "PrankPoster"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card = PanelContainer.new()
	_card.name = "Photo"
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var paper: StyleBoxFlat = StyleBoxFlat.new()
	paper.bg_color = CourtPanel.PAPER
	paper.set_corner_radius_all(4)
	paper.set_content_margin_all(12.0)
	paper.shadow_color = Color(0.0, 0.0, 0.0, 0.35)
	paper.shadow_size = 10
	_card.add_theme_stylebox_override("panel", paper)
	add_child(_card)
	var rows: VBoxContainer = VBoxContainer.new()
	rows.add_theme_constant_override("separation", 8)
	_card.add_child(rows)
	_view.custom_minimum_size = PICTURE
	_view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_view.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	rows.add_child(_view)
	var names: HBoxContainer = HBoxContainer.new()
	names.alignment = BoxContainer.ALIGNMENT_CENTER
	names.add_theme_constant_override("separation", 10)
	rows.add_child(names)
	_by = _plate(names)
	var arrow: Label = Label.new()
	arrow.text = ">"
	arrow.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	arrow.add_theme_color_override("font_color", INK)
	names.add_child(arrow)
	_whom = _plate(names)
	_card.visible = false


## text beside the crew, on the side (-1 or 1) of whom it happened to.
func shout(text: String, crew: Rect2, side: float, color: Color) -> void:
	_word = text
	_lines = _fold(text)
	_word_color = color
	_word_age = 0.0
	var half: float = _word_size().x * 0.5 + 60.0
	var beside: float = crew.end.x if side > 0.0 else crew.position.x
	var x: float = clampf(beside + side * (half + 20.0), half + 20.0, size.x - half - 20.0)
	_word_at = Vector2(x, clampf(crew.position.y + 70.0, 300.0, size.y - 380.0))
	queue_redraw()


func word() -> String:
	return _word if _word_age < INF else ""


## who and by: slots, for the colors.
func hang(picture: Texture2D, by: int, by_name: String, who: int, who_name: String) -> void:
	_view.texture = picture
	_name(_by, by_name, by)
	_name(_whom, who_name, who)
	_card.reset_size()
	_card_age = 0.0
	_card.visible = true
	_place_card()


func is_hanging() -> bool:
	return _card.visible


func _process(delta: float) -> void:
	if _word_age < INF:
		_word_age += delta
		if _word_age > WORD_SECONDS:
			_word_age = INF
		queue_redraw()
	if _card_age < INF:
		_card_age += delta
		if _card_age > PHOTO_SECONDS:
			_card_age = INF
			_card.visible = false
			_view.texture = null
		else:
			_place_card()


func _place_card() -> void:
	var come: float = clampf(_card_age / 0.16, 0.0, 1.0)
	var go: float = clampf((PHOTO_SECONDS - _card_age) / FADE, 0.0, 1.0)
	_card.pivot_offset = _card.size * 0.5
	_card.position = Vector2(size.x - CORNER.x - _card.size.x, CORNER.y)
	_card.modulate.a = minf(come, go)
	_card.rotation = TILT
	if Juice.reduced_motion:
		return
	var left: float = 1.0 - come
	_card.position.y -= 46.0 * left * left
	_card.rotation = TILT + 0.12 * left
	_card.scale = Vector2.ONE * (1.0 + 0.25 * left)


func _draw() -> void:
	if _word_age == INF:
		return
	var come: float = clampf(_word_age / 0.13, 0.0, 1.0)
	var grown: float = 1.0
	if not Juice.reduced_motion:
		grown = 0.4 + 0.6 * come + 0.14 * sin(come * PI)
	var seen: float = clampf((WORD_SECONDS - _word_age) / FADE, 0.0, 1.0)
	draw_set_transform(_word_at, -0.07, Vector2.ONE * grown)
	var half: Vector2 = _word_size() * Vector2(0.5, 0.5) + Vector2(44.0, 34.0)
	draw_colored_polygon(_spikes(half + Vector2(9.0, 9.0)), Color(INK, seen))
	draw_colored_polygon(_spikes(half), Color(_word_color, seen))
	var font: Font = get_theme_font("font", "PopLabel")
	var width: float = _word_size().x
	for index: int in _lines.size():
		var middle: float = float(index) - 0.5 * float(_lines.size() - 1)
		var base: Vector2 = Vector2(-width * 0.5, (middle + 0.29) * _line_height())
		var line: String = _lines[index]
		var center: HorizontalAlignment = HORIZONTAL_ALIGNMENT_CENTER
		draw_string_outline(font, base, line, center, width, WORD_SIZE, 14, Color(INK, seen))
		draw_string(font, base, line, center, width, WORD_SIZE, Color(1.0, 1.0, 1.0, seen))


## A long word goes on two lines, or it would lie across the boat.
func _fold(text: String) -> PackedStringArray:
	if _width_of(text) <= LONGEST_LINE or not " " in text:
		return PackedStringArray([text])
	var best: PackedStringArray = PackedStringArray([text])
	var least: float = INF
	var words: PackedStringArray = text.split(" ")
	for cut: int in range(1, words.size()):
		var first: String = " ".join(words.slice(0, cut))
		var second: String = " ".join(words.slice(cut))
		var width: float = maxf(_width_of(first), _width_of(second))
		if width < least:
			least = width
			best = PackedStringArray([first, second])
	return best


func _width_of(text: String) -> float:
	var font: Font = get_theme_font("font", "PopLabel")
	return font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, WORD_SIZE).x


func _line_height() -> float:
	return float(WORD_SIZE) * 1.12


func _word_size() -> Vector2:
	var width: float = 0.0
	for line: String in _lines:
		width = maxf(width, _width_of(line))
	return Vector2(width, _line_height() * float(_lines.size()))


## A burst like around the words in a comic, no two spikes alike.
static func _spikes(half: Vector2) -> PackedVector2Array:
	var points: PackedVector2Array = PackedVector2Array()
	for corner: int in SPIKES * 2:
		var angle: float = TAU * float(corner) / float(SPIKES * 2)
		var reach: float = 1.0
		if corner % 2 == 0:
			reach = 1.28 + 0.14 * sin(float(corner) * 2.7)
		points.append(Vector2(cos(angle) * half.x, sin(angle) * half.y) * reach)
	return points


func _plate(parent: Control) -> Label:
	var label: Label = Label.new()
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	label.add_theme_color_override("font_color", Color.WHITE)
	label.add_theme_color_override("font_outline_color", INK)
	label.add_theme_constant_override("outline_size", 8)
	parent.add_child(label)
	return label


func _name(label: Label, text: String, slot: int) -> void:
	label.text = text
	var back: StyleBoxFlat = StyleBoxFlat.new()
	back.bg_color = CharacterModel.shirt_of(slot)
	back.set_corner_radius_all(8)
	back.content_margin_left = 12.0
	back.content_margin_right = 12.0
	back.content_margin_top = 2.0
	back.content_margin_bottom = 2.0
	label.add_theme_stylebox_override("normal", back)
