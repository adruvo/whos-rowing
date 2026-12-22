class_name MedalBadge
extends Control
## The medal of a logbook entry: gold with a ribbon when it is earned, otherwise a dark disc
## with a ring that fills up on the way there.

const EXTENT: Vector2 = Vector2(64.0, 74.0)
const GOLD: Color = Color("f2b632")
const GOLD_LIGHT: Color = Color("ffe08a")
const GOLD_DARK: Color = Color("a86a14")
const RIBBONS: PackedColorArray = [
	Color("e4572e"), Color("2f9e8f"), Color("3f7fd0"), Color("8a5cc8"), Color("d8528a")
]

## 0 to 1.
var part: float = 0.0
var ribbon: Color = RIBBONS[0]


static func create(progress: float, index: int) -> MedalBadge:
	var badge: MedalBadge = MedalBadge.new()
	badge.name = "Medal"
	badge.part = clampf(progress, 0.0, 1.0)
	badge.ribbon = RIBBONS[posmod(index, RIBBONS.size())]
	badge.custom_minimum_size = EXTENT
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return badge


func is_earned() -> bool:
	return part >= 1.0


func _draw() -> void:
	var middle: Vector2 = Vector2(EXTENT.x * 0.5, 30.0)
	if not is_earned():
		draw_circle(middle, 25.0, Palette.BACKGROUND_DEEP, true, -1.0, true)
		draw_arc(middle, 25.0, 0.0, TAU, 40, Color(Palette.OUTLINE_BRIGHT, 0.35), 3.0, true)
		if part > 0.0:
			draw_arc(
				middle,
				25.0,
				-PI * 0.5,
				-PI * 0.5 + TAU * part,
				maxi(int(40.0 * part), 4),
				Palette.OUTLINE_BRIGHT,
				5.0,
				true
			)
		_star(middle, 11.0, Color(Palette.OUTLINE_BRIGHT, 0.3))
		return
	for side: float in [-1.0, 1.0]:
		var tail: PackedVector2Array = [
			middle + Vector2(side * 2.0, 12.0),
			middle + Vector2(side * 19.0, 12.0),
			middle + Vector2(side * 22.0, 43.0),
			middle + Vector2(side * 14.0, 36.0),
			middle + Vector2(side * 6.0, 43.0)
		]
		draw_colored_polygon(tail, ribbon if side < 0.0 else ribbon.darkened(0.2))
	# A milled edge, a rim, the face.
	var edge: PackedVector2Array = PackedVector2Array()
	for step: int in 48:
		var far: float = 28.0 if step % 2 == 0 else 25.5
		edge.append(middle + Vector2.from_angle(TAU * float(step) / 48.0) * far)
	draw_colored_polygon(edge, GOLD_DARK)
	draw_circle(middle, 24.5, GOLD, true, -1.0, true)
	draw_circle(middle, 19.0, GOLD.darkened(0.12), true, -1.0, true)
	draw_arc(middle, 21.8, PI * 1.05, PI * 1.6, 16, GOLD_LIGHT, 3.0, true)
	_star(middle + Vector2(0.0, 1.5), 13.0, GOLD_DARK)
	_star(middle, 13.0, GOLD_LIGHT)


func _star(at: Vector2, far: float, color: Color) -> void:
	var points: PackedVector2Array = PackedVector2Array()
	for step: int in 10:
		var away: float = far if step % 2 == 0 else far * 0.45
		points.append(at + Vector2.from_angle(-PI * 0.5 + TAU * float(step) / 10.0) * away)
	draw_colored_polygon(points, color)
