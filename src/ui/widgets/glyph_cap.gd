class_name GlyphCap
extends Control
## One input prompt, drawn: a round pad button in its color, a stick, a d-pad, a shoulder
## button or trigger, or keycaps with the letters or an arrow on them. text is what
## InputHints.glyph gives, so screen readers and tests keep the words.

enum Shape { KEYS, FACE, STICK, DPAD, SHOULDER, TRIGGER, SMALL }

const FACE_COLORS: Dictionary[String, Color] = {
	"A": Color("6cc24a"),
	"B": Color("e2574c"),
	"X": Color("3f8fdc"),
	"Y": Color("f2b632"),
	"Cross": Color("7fa8e8"),
	"Circle": Color("f0706c"),
	"Square": Color("e08ac4"),
	"Triangle": Color("5fc9a4"),
}
const ARROWS: Dictionary[String, Vector2] = {
	"Left": Vector2.LEFT, "Right": Vector2.RIGHT, "Up": Vector2.UP, "Down": Vector2.DOWN
}
const INK: Color = Color("16242c")
const CAP: Color = Color("fbf3df")
const CAP_SIDE: Color = Color("b9a67e")
const METAL: Color = Color("e9edf0")
const GAP: float = 4.0
## Width of a cap of the W A S D cross, as part of the height.
const WASD: float = 0.8

## Height of a cap in pixels.
var tall: float = 42.0:
	set(value):
		tall = value
		_measure()
var text: String = "":
	set(value):
		if text != value:
			text = value
			_measure()

var _parts: PackedStringArray = PackedStringArray()
var _shape: Shape = Shape.KEYS


func _init(glyph: String = "") -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	text = glyph


func _notification(what: int) -> void:
	if what == NOTIFICATION_THEME_CHANGED:
		_measure()


static func shape_of(glyph: String, on_pad: bool) -> Shape:
	if not on_pad:
		return Shape.KEYS
	if glyph.begins_with("LS") or glyph.begins_with("RS") or glyph in ["L3", "R3"]:
		return Shape.STICK
	if glyph.begins_with("D-"):
		return Shape.DPAD
	if FACE_COLORS.has(glyph):
		return Shape.FACE
	if glyph in ["LB", "RB", "L1", "R1", "L", "R"]:
		return Shape.SHOULDER
	if glyph in ["LT", "RT", "L2", "R2", "ZL", "ZR"]:
		return Shape.TRIGGER
	return Shape.SMALL


## The caps of a keyboard prompt: "WASD" and "Left Right" are more than one key.
static func keys_of(glyph: String) -> PackedStringArray:
	if glyph == "WASD":
		return PackedStringArray(["W", "A", "S", "D"])
	var words: PackedStringArray = glyph.split(" ", false)
	for word: String in words:
		if not ARROWS.has(word) and word.length() > 1:
			return PackedStringArray([glyph])
	return words


func _measure() -> void:
	_shape = shape_of(text, InputHints.device == InputGlyphs.Device.GAMEPAD)
	_parts = keys_of(text) if _shape == Shape.KEYS else PackedStringArray([text])
	var wide: float = tall
	match _shape:
		Shape.KEYS:
			wide = -GAP
			for part: String in _parts:
				wide += _key_width(part) + GAP
			if text == "WASD":
				wide = tall * WASD * 3.0 + GAP
		Shape.SHOULDER, Shape.TRIGGER:
			wide = tall * 1.4
		Shape.SMALL:
			wide = maxf(tall, _wide(text, _letters()) + tall * 0.6)
	custom_minimum_size = Vector2(wide, tall)
	size = custom_minimum_size
	queue_redraw()


func _letters() -> int:
	return roundi(tall * 0.54)


func _font() -> Font:
	return get_theme_font(&"font", &"BigLabel")


func _wide(word: String, letters: int) -> float:
	return _font().get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, letters).x


func _key_width(key: String) -> float:
	if ARROWS.has(key) or key.length() <= 1:
		return tall
	return maxf(tall, _wide(key, _letters()) + tall * 0.62)


func _draw() -> void:
	var middle: Vector2 = Vector2(size.x * 0.5, tall * 0.5)
	match _shape:
		Shape.FACE:
			_face(middle)
		Shape.STICK:
			_stick(middle)
		Shape.DPAD:
			_dpad(middle)
		Shape.SHOULDER:
			_shoulder(Rect2(0.0, tall * 0.14, size.x, tall * 0.72), tall * 0.3)
		Shape.TRIGGER:
			_shoulder(Rect2(0.0, tall * 0.02, size.x, tall * 0.94), tall * 0.46)
		Shape.SMALL:
			_shoulder(Rect2(0.0, tall * 0.16, size.x, tall * 0.68), tall * 0.34)
		Shape.KEYS:
			_keys()


func _keys() -> void:
	if text == "WASD":
		# The cross of a keyboard: one above, three below, small.
		var side: float = tall * WASD
		var row: float = tall * 0.46
		_key("W", Rect2(side + GAP * 0.5, -tall * 0.14, side, row + tall * 0.1))
		for index: int in 3:
			var at: Vector2 = Vector2((side + GAP * 0.5) * float(index), row)
			_key("ASD"[index], Rect2(at, Vector2(side, row + tall * 0.18)))
		return
	var x: float = 0.0
	for part: String in _parts:
		var wide: float = _key_width(part)
		_key(part, Rect2(x, 0.0, wide, tall))
		x += wide + GAP


## A keycap seen a little from above: a light top on a darker side.
func _key(key: String, box: Rect2) -> void:
	var round_by: int = roundi(box.size.y * 0.24)
	_plate(box, CAP_SIDE, round_by)
	var top: Rect2 = Rect2(box.position, box.size - Vector2(0.0, box.size.y * 0.15))
	_plate(top, CAP, round_by)
	_plate(top.grow_individual(-3.0, -3.0, -3.0, -4.0), Color.WHITE.lerp(CAP, 0.35), round_by - 2)
	if ARROWS.has(key):
		_arrow(top.get_center(), ARROWS[key], box.size.y * 0.24, INK)
	else:
		_word(key, top.get_center(), mini(_letters(), roundi(box.size.y * 0.72)), INK)


func _face(middle: Vector2) -> void:
	var radius: float = tall * 0.48
	var tint: Color = FACE_COLORS[text]
	draw_circle(middle + Vector2(0.0, 2.0), radius, Color(0.0, 0.0, 0.0, 0.4), true, -1.0, true)
	draw_circle(middle, radius, INK, true, -1.0, true)
	var signs: bool = text.length() > 1
	draw_circle(middle, radius - 2.5, INK.lightened(0.12) if signs else tint, true, -1.0, true)
	draw_arc(middle, radius - 5.5, PI * 1.15, PI * 1.85, 16, Color(1.0, 1.0, 1.0, 0.45), 2.5, true)
	var arm: float = tall * 0.2
	match text:
		"Cross":
			draw_line(middle - Vector2(arm, arm), middle + Vector2(arm, arm), tint, 4.5, true)
			draw_line(middle - Vector2(arm, -arm), middle + Vector2(arm, -arm), tint, 4.5, true)
		"Circle":
			draw_arc(middle, arm * 1.15, 0.0, TAU, 28, tint, 4.5, true)
		"Square":
			draw_rect(Rect2(middle - Vector2(arm, arm), Vector2(arm, arm) * 2.0), tint, false, 4.5)
		"Triangle":
			var points: PackedVector2Array = [
				middle + Vector2(0.0, -arm * 1.25),
				middle + Vector2(arm * 1.2, arm * 0.85),
				middle + Vector2(-arm * 1.2, arm * 0.85),
				middle + Vector2(0.0, -arm * 1.25)
			]
			draw_polyline(points, tint, 4.5, true)
		_:
			_word(text, middle, roundi(tall * 0.6), Color.WHITE, 5)


func _stick(middle: Vector2) -> void:
	var radius: float = tall * 0.48
	draw_circle(middle, radius, INK, true, -1.0, true)
	draw_arc(middle, radius - 2.0, 0.0, TAU, 32, METAL, 2.5, true)
	draw_circle(middle, radius * 0.62, METAL, true, -1.0, true)
	_word(text.left(1), middle, roundi(tall * 0.42), INK)
	var pressed: bool = text.ends_with("3")
	for way: String in ARROWS:
		if text.length() > 2 and not text.ends_with(way) or pressed:
			continue
		var at: Vector2 = middle + ARROWS[way] * radius * 0.82
		_arrow(at, ARROWS[way], tall * 0.075, METAL)


func _dpad(middle: Vector2) -> void:
	var arm: float = tall * 0.46
	var wide: float = tall * 0.32
	var across: Rect2 = Rect2(middle - Vector2(arm, wide * 0.5), Vector2(arm * 2.0, wide))
	var down: Rect2 = Rect2(middle - Vector2(wide * 0.5, arm), Vector2(wide, arm * 2.0))
	for box: Rect2 in [across, down]:
		_plate(box.grow(2.0), INK, 6)
	for box: Rect2 in [across, down]:
		_plate(box, METAL, 5)
	for way: String in ARROWS:
		var asked: bool = text == "D-" + way
		if text == "D-pad":
			asked = way == "Left" or way == "Right"
		var ink: Color = Color("e2574c") if asked else Color(INK, 0.35)
		_arrow(middle + ARROWS[way] * arm * 0.66, ARROWS[way], tall * 0.09, ink)


func _shoulder(box: Rect2, round_by: float) -> void:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = METAL
	style.border_color = INK
	style.set_border_width_all(3)
	style.corner_radius_top_left = roundi(round_by)
	style.corner_radius_top_right = roundi(round_by)
	style.corner_radius_bottom_left = roundi(round_by if _shape == Shape.SMALL else 7.0)
	style.corner_radius_bottom_right = style.corner_radius_bottom_left
	draw_style_box(style, box)
	_word(text, box.get_center(), roundi(tall * 0.46), INK)


func _plate(box: Rect2, fill: Color, round_by: int) -> void:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = fill
	style.set_corner_radius_all(maxi(round_by, 1))
	draw_style_box(style, box)


func _arrow(at: Vector2, way: Vector2, arm: float, ink: Color) -> void:
	var across: Vector2 = way.orthogonal()
	draw_colored_polygon(
		PackedVector2Array(
			[
				at + way * arm,
				at - way * arm * 0.7 + across * arm,
				at - way * arm * 0.7 - across * arm
			]
		),
		ink
	)


func _word(word: String, middle: Vector2, letters: int, ink: Color, outline: int = 0) -> void:
	var font: Font = _font()
	var wide: float = _wide(word, letters)
	var at: Vector2 = middle + Vector2(-wide * 0.5, font.get_ascent(letters) * 0.5 - letters * 0.09)
	if outline > 0:
		draw_string_outline(
			font, at, word, HORIZONTAL_ALIGNMENT_LEFT, -1, letters, outline, Color(INK, 0.7)
		)
	draw_string(font, at, word, HORIZONTAL_ALIGNMENT_LEFT, -1, letters, ink)
