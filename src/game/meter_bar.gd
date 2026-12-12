class_name MeterBar
extends Control
## A chunky rounded bar for the HUD: hull, river progress, crew sync.

var value: float = 0.0:
	set(new_value):
		value = clampf(new_value, 0.0, 1.0)
		queue_redraw()
var fill: Color = Palette.ACCENT:
	set(new_fill):
		fill = new_fill
		queue_redraw()
## Draws a round knob at the end of the fill (the boat on the river bar).
var knob: bool = false
## Positions 0..1 of small marks on the bar (bridges and waterfalls).
var marks: PackedFloat32Array = PackedFloat32Array()


func _init() -> void:
	custom_minimum_size = Vector2(220.0, 22.0)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var radius: float = size.y * 0.5
	var back: StyleBoxFlat = StyleBoxFlat.new()
	back.bg_color = Color(Palette.BACKGROUND_DEEP, 0.85)
	back.set_corner_radius_all(int(radius))
	back.border_color = Color(Palette.TEXT, 0.35)
	back.set_border_width_all(2)
	draw_style_box(back, Rect2(Vector2.ZERO, size))
	var width: float = maxf((size.x - 8.0) * value, size.y - 8.0 if value > 0.0 else 0.0)
	if width > 0.0:
		var front: StyleBoxFlat = StyleBoxFlat.new()
		front.bg_color = fill
		front.set_corner_radius_all(int(radius - 4.0))
		draw_style_box(front, Rect2(Vector2(4.0, 4.0), Vector2(width, size.y - 8.0)))
	for mark: float in marks:
		var x: float = 4.0 + (size.x - 8.0) * clampf(mark, 0.0, 1.0)
		draw_rect(
			Rect2(Vector2(x - 2.0, 2.0), Vector2(4.0, size.y - 4.0)), Color(Palette.CORAL, 0.9)
		)
	if knob:
		var at: Vector2 = Vector2(4.0 + (size.x - 8.0) * value, radius)
		draw_circle(at, radius + 5.0, Palette.BACKGROUND_DEEP, true, -1.0, true)
		draw_circle(at, radius + 1.0, Palette.TEXT, true, -1.0, true)
