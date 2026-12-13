class_name CallBubble
extends Control
## A speech bubble over somebody who called something. Pops up, holds and fades.

const HOLD: float = 1.5
const FADE: float = 0.3
const HEIGHT: float = 58.0
const TAIL: float = 16.0

## Who speaks: a player slot, or a seat plus SimEvent.DUCK.
var who: int = -1

var _call: int = 0
var _text: String = ""
var _color: Color = Color.WHITE
var _age: float = 99.0
var _box: StyleBoxFlat = StyleBoxFlat.new()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	_box.set_corner_radius_all(22)
	_box.set_border_width_all(5)
	_box.bg_color = Color("fff9ec")


func is_active() -> bool:
	return _age < HOLD + FADE


## color: of the speaker, so it is clear who it was when the boat is a mess.
func say(speaker: int, call: int, color: Color) -> void:
	who = speaker
	_call = call
	_text = tr(CallDefs.name_key(call))
	_color = color
	_age = 0.0
	_box.border_color = color
	var font: Font = get_theme_font(&"font", &"BigLabel")
	var wide: float = font.get_string_size(_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x
	size = Vector2(wide + 92.0, HEIGHT + TAIL)
	pivot_offset = Vector2(size.x * 0.5, size.y)
	visible = true
	modulate.a = 1.0
	if not Juice.reduced_motion:
		scale = Vector2.ONE * 0.5
		var tween: Tween = create_tween()
		tween.tween_property(self, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(
			Tween.EASE_OUT
		)
	queue_redraw()


## at: the point on the screen the tail points to.
func follow(at: Vector2, area: Vector2, delta: float) -> void:
	_age += delta
	if not is_active():
		visible = false
		return
	modulate.a = clampf((HOLD + FADE - _age) / FADE, 0.0, 1.0)
	var corner: Vector2 = at - Vector2(size.x * 0.5, size.y)
	position = corner.clamp(Vector2(16.0, 110.0), area - size - Vector2(16.0, 110.0))


func _draw() -> void:
	var middle: float = size.x * 0.5
	var tail: PackedVector2Array = [
		Vector2(middle - 15.0, HEIGHT - 4.0),
		Vector2(middle + 15.0, HEIGHT - 4.0),
		Vector2(middle, HEIGHT + TAIL),
	]
	draw_colored_polygon(tail, _color)
	draw_style_box(_box, Rect2(0.0, 0.0, size.x, HEIGHT))
	CallIcon.draw(self, _call, Vector2(38.0, HEIGHT * 0.5), 32.0, CallWheel.color_of(_call))
	var font: Font = get_theme_font(&"font", &"BigLabel")
	draw_string(
		font,
		Vector2(64.0, HEIGHT * 0.5 + 11.0),
		_text,
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		30,
		Color("21303f")
	)
