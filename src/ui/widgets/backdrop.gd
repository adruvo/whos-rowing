class_name Backdrop
extends Control
## Animated menu background: soft gradient, drifting glow orbs and a faint grid.
## Purely decorative. Stops moving when reduced motion is on.

const ORB_COUNT: int = 7
const GRID_STEP: float = 96.0

var _time: float = 0.0
var _orbs: Array[Vector3] = []
var _glow: GradientTexture2D


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 2026
	for index: int in ORB_COUNT:
		_orbs.append(Vector3(rng.randf(), rng.randf(), rng.randf_range(0.5, 1.0)))
	var gradient: Gradient = Gradient.new()
	gradient.set_color(0, Color(1.0, 1.0, 1.0, 1.0))
	gradient.set_color(1, Color(1.0, 1.0, 1.0, 0.0))
	_glow = GradientTexture2D.new()
	_glow.gradient = gradient
	_glow.fill = GradientTexture2D.FILL_RADIAL
	_glow.fill_from = Vector2(0.5, 0.5)
	_glow.fill_to = Vector2(1.0, 0.5)
	_glow.width = 256
	_glow.height = 256


func _process(delta: float) -> void:
	if Juice.reduced_motion:
		return
	_time += delta
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Palette.BACKGROUND)
	var big: float = maxf(size.x, size.y)
	_draw_glow(Vector2(size.x * 0.78, size.y * 0.3), big * 0.6, Color(Palette.BACKGROUND_GLOW, 0.9))
	_draw_glow(Vector2(size.x * 0.1, size.y * 1.0), big * 0.45, Color(Palette.ACCENT, 0.07))
	var grid_color: Color = Color(Palette.OUTLINE, 0.16)
	var x: float = fmod(size.x * 0.5, GRID_STEP)
	while x < size.x:
		draw_line(Vector2(x, 0.0), Vector2(x, size.y), grid_color, 1.0)
		x += GRID_STEP
	var y: float = fmod(size.y * 0.5, GRID_STEP)
	while y < size.y:
		draw_line(Vector2(0.0, y), Vector2(size.x, y), grid_color, 1.0)
		y += GRID_STEP
	for index: int in _orbs.size():
		var orb: Vector3 = _orbs[index]
		var phase: float = _time * 0.12 * orb.z + float(index) * 1.7
		var center: Vector2 = Vector2(
			(0.42 + orb.x * 0.6 + sin(phase) * 0.03) * size.x,
			(orb.y + cos(phase * 0.8) * 0.05) * size.y
		)
		var color: Color = Palette.ACCENT if index % 3 == 0 else Palette.pickup()
		_draw_glow(center, 60.0 + orb.z * 150.0, Color(color, 0.1))
		draw_circle(center, 3.0 + orb.z * 5.0, Color(color, 0.55), true, -1.0, true)


func _draw_glow(center: Vector2, radius: float, color: Color) -> void:
	var rect: Rect2 = Rect2(center - Vector2(radius, radius), Vector2(radius, radius) * 2.0)
	draw_texture_rect(_glow, rect, false, color)
