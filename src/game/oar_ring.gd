class_name OarRing
extends Control
## Shows the local player's oar: ready to pull, pulling, braking or recovering. The ring
## fills during a pull and refills during the recovery, so rhythm can be read at a glance.

var phase: int = OarSim.Phase.READY
var progress: float = 0.0
var direction: int = 1
var active: bool = true
var _time: float = 0.0


func _init() -> void:
	custom_minimum_size = Vector2(110.0, 110.0)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _draw() -> void:
	var center: Vector2 = size * 0.5
	var radius: float = minf(size.x, size.y) * 0.5 - 8.0
	var dim: float = 1.0 if active else 0.35
	draw_circle(center, radius + 6.0, Color(Palette.BACKGROUND_DEEP, 0.78 * dim), true, -1.0, true)
	var color: Color = Palette.ACCENT
	var amount: float = 1.0
	match phase:
		OarSim.Phase.READY:
			var pulse: float = 0.0 if Juice.reduced_motion else sin(_time * 7.0) * 0.5 + 0.5
			color = Palette.positive().lerp(Color.WHITE, pulse * 0.35)
		OarSim.Phase.PULL:
			color = Palette.WATER if direction > 0 else Palette.CORAL
			amount = 1.0 - progress
		OarSim.Phase.BRACE:
			color = Palette.CORAL
		OarSim.Phase.RECOVER:
			color = Color(Palette.TEXT_DIM, 0.8)
			amount = progress
	color.a *= dim
	draw_arc(center, radius, -PI * 0.5, -PI * 0.5 + TAU * amount, 48, color, 12.0, true)
	# A little oar blade in the middle.
	var blade: Color = Color(Palette.TEXT, dim)
	draw_line(center + Vector2(-16.0, 18.0), center + Vector2(10.0, -10.0), blade, 6.0, true)
	draw_circle(center + Vector2(15.0, -16.0), 11.0, blade, true, -1.0, true)
