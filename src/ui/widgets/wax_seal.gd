class_name WaxSeal
extends Control
## One of the three seals of a stage (docs/season.md): an empty ring until it is earned, then red
## wax with its sign. An anchor for the arrival, a letter for the client's wish, a rubber duck for
## the crew's folly.

const WAX: Color = Color("d2413a")
const FOLLY_WAX: Color = Color("3f8f6b")
const WISH_WAX: Color = Color("3d74b8")
const EXTENT: Vector2 = Vector2(46.0, 46.0)

var seal: int = StageDefs.ARRIVED
var is_earned: bool = false


static func create(which: int, earned: bool) -> WaxSeal:
	var made: WaxSeal = WaxSeal.new()
	made.seal = which
	made.is_earned = earned
	made.custom_minimum_size = EXTENT
	made.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	made.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return made


func _draw() -> void:
	paint(self, size * 0.5, 20.0, seal, is_earned)


static func color_of(which: int) -> Color:
	match which:
		StageDefs.WISH:
			return WISH_WAX
		StageDefs.FOLLY:
			return FOLLY_WAX
	return WAX


## Draws a seal on any canvas item. The signs are left out where it is too small to read them.
static func paint(on: CanvasItem, at: Vector2, far: float, which: int, earned: bool) -> void:
	if not earned:
		on.draw_circle(at, far * 0.86, Color(Palette.BACKGROUND_DEEP, 0.75), true, -1.0, true)
		on.draw_arc(
			at, far * 0.86, 0.0, TAU, 28, Color(Palette.OUTLINE_BRIGHT, 0.7), far * 0.12, true
		)
		if far > 12.0:
			_sign(on, at, far * 0.5, which, Color(Palette.OUTLINE_BRIGHT, 0.55))
		return
	var wax: Color = color_of(which)
	var blob: PackedVector2Array = PackedVector2Array()
	for step: int in 36:
		var turn: float = TAU * float(step) / 36.0
		var away: float = (
			far * (1.0 + 0.07 * sin(turn * 5.0 + float(which)) + 0.04 * sin(turn * 9.0))
		)
		blob.append(at + Vector2.from_angle(turn) * away)
	on.draw_colored_polygon(blob, wax.darkened(0.18))
	on.draw_circle(at, far * 0.74, wax, true, -1.0, true)
	on.draw_arc(at, far * 0.8, PI * 1.05, PI * 1.6, 12, wax.lightened(0.4), far * 0.1, true)
	if far > 8.0:
		_sign(on, at, far * 0.5, which, Palette.TEXT)


static func _sign(on: CanvasItem, at: Vector2, far: float, which: int, ink: Color) -> void:
	var wide: float = maxf(far * 0.24, 1.5)
	match which:
		StageDefs.WISH:
			var box: Rect2 = Rect2(at - Vector2(far, far * 0.7), Vector2(far * 2.0, far * 1.4))
			on.draw_rect(box, ink, false, wide)
			on.draw_polyline(
				[
					box.position,
					at + Vector2(0.0, far * 0.2),
					box.position + Vector2(far * 2.0, 0.0)
				],
				ink,
				wide,
				true
			)
		StageDefs.FOLLY:
			on.draw_circle(at + Vector2(-far * 0.1, far * 0.3), far * 0.62, ink, true, -1.0, true)
			on.draw_circle(at + Vector2(far * 0.3, -far * 0.5), far * 0.42, ink, true, -1.0, true)
			on.draw_colored_polygon(
				[
					at + Vector2(far * 0.6, -far * 0.62),
					at + Vector2(far * 1.15, -far * 0.4),
					at + Vector2(far * 0.6, -far * 0.25)
				],
				ink
			)
			on.draw_colored_polygon(
				[
					at + Vector2(-far * 0.4, far * 0.1),
					at + Vector2(-far * 1.1, -far * 0.25),
					at + Vector2(-far * 0.6, far * 0.6)
				],
				ink
			)
		_:
			on.draw_arc(at + Vector2(0.0, -far * 0.75), far * 0.24, 0.0, TAU, 14, ink, wide, true)
			on.draw_line(at + Vector2(0.0, -far * 0.5), at + Vector2(0.0, far), ink, wide, true)
			on.draw_line(
				at + Vector2(-far * 0.45, -far * 0.2),
				at + Vector2(far * 0.45, -far * 0.2),
				ink,
				wide,
				true
			)
			on.draw_arc(
				at + Vector2(0.0, far * 0.1), far * 0.85, 0.3, PI - 0.3, 14, ink, wide, true
			)
