class_name OarRing
extends Control
## The local player's oar as a button next to the real one: which key, which way a stroke
## turns the boat, and when the next stroke may start. The ring empties during a pull and
## fills again while the blade comes back, green means now.

const RADIUS: float = 46.0
## The key shows until the player has got the hang of it, and again after a rest.
const LESSON_STROKES: int = 14
const IDLE_SECONDS: float = 4.0

var phase: int = OarSim.Phase.READY:
	set(value):
		if value == OarSim.Phase.PULL and phase != value:
			_strokes += 1
			_idle = 0.0
		phase = value
var progress: float = 0.0
var direction: int = 1
## -1 for an oar on the left, 1 on the right.
var side: int = -1

var _time: float = 0.0
var _idle: float = 0.0
## 1 on the frame of a stroke, gone a fifth of a second later.
var _kick: float = 0.0
var _strokes: int = 0
var _cap: GlyphCap = GlyphCap.new()


func _init() -> void:
	size = Vector2(120.0, 168.0)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cap.tall = 50.0
	_cap.position.y = 112.0
	add_child(_cap)


func _process(delta: float) -> void:
	_time += delta
	_idle += delta
	_kick = move_toward(_kick, 0.0, delta * 5.0)
	var glyph: String = InputHints.glyph(&"action_primary")
	_cap.visible = is_teaching() and not glyph.is_empty()
	_cap.text = glyph
	_cap.position.x = (size.x - _cap.size.x) * 0.5
	queue_redraw()


func kick() -> void:
	_kick = 1.0


func is_teaching() -> bool:
	return _strokes < LESSON_STROKES or _idle > IDLE_SECONDS


## Puts the middle of the ring at a place on the screen, never under the panels and never in front
## of the crew: a rower in the bow of a turned boat has the others beside the own blade.
func place(at: Vector2, area: Vector2, crew: Rect2 = Rect2()) -> void:
	var middle: Vector2 = at
	var room: float = RADIUS + 14.0
	if crew.has_area() and at.y > crew.position.y - room:
		if side < 0:
			middle.x = minf(at.x, crew.position.x - room)
		else:
			middle.x = maxf(at.x, crew.end.x + room)
	var corner: Vector2 = middle - Vector2(size.x * 0.5, 54.0)
	position = corner.clamp(Vector2(44.0, 190.0), area - size - Vector2(44.0, 120.0))


func _draw() -> void:
	var center: Vector2 = Vector2(size.x * 0.5, 54.0)
	draw_circle(center, RADIUS + 6.0, Color(Palette.BACKGROUND_DEEP, 0.6), true, -1.0, true)
	var color: Color = Palette.positive()
	var amount: float = 1.0
	match phase:
		OarSim.Phase.READY:
			var pulse: float = 0.0 if Juice.reduced_motion else sin(_time * 7.0) * 0.5 + 0.5
			color = color.lerp(Color.WHITE, pulse * 0.35)
		OarSim.Phase.PULL:
			color = Palette.WATER if direction > 0 else Palette.CORAL
			amount = 1.0 - progress
		OarSim.Phase.BRACE:
			color = Palette.CORAL
		OarSim.Phase.RECOVER:
			color = Color(Palette.TEXT_DIM, 0.8)
			amount = progress
	if _kick > 0.0 and not Juice.reduced_motion:
		var wide: float = RADIUS + 10.0 + 22.0 * (1.0 - _kick)
		draw_arc(
			center, wide, 0.0, TAU, 40, Color(Color.WHITE, _kick * 0.7), 3.0 + 6.0 * _kick, true
		)
	draw_arc(center, RADIUS, -PI * 0.5, -PI * 0.5 + TAU * amount, 48, color, 11.0, true)
	_draw_turn(center, Palette.TEXT if phase != OarSim.Phase.RECOVER else Palette.TEXT_DIM)


## A bent arrow: a stroke on the left turns the boat to the right, a back stroke undoes it.
func _draw_turn(center: Vector2, color: Color) -> void:
	var way: float = -float(side)
	if phase == OarSim.Phase.PULL and direction < 0:
		way = -way
	var bend: PackedVector2Array = PackedVector2Array()
	for step: int in 9:
		var part: float = float(step) / 8.0
		bend.append(
			center + Vector2((-13.0 + 22.0 * part * part) * way, 20.0 - 30.0 * sin(part * PI * 0.5))
		)
	draw_polyline(bend, color, 7.0, true)
	var tip: Vector2 = center + Vector2(26.0 * way, -10.0)
	var head: PackedVector2Array = [
		tip, tip + Vector2(-17.0 * way, -14.0), tip + Vector2(-17.0 * way, 14.0)
	]
	draw_colored_polygon(head, color)
