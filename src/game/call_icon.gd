class_name CallIcon
extends RefCounted
## Draws the sign of a quick call with plain shapes, so it reads at a glance in any
## language. Used by the wheel and by the bubbles over the crew.


static func draw(canvas: CanvasItem, call: int, at: Vector2, size: float, color: Color) -> void:
	match call:
		CallDefs.Call.LEFT:
			_arrow(canvas, at, size, Vector2.LEFT, color)
		CallDefs.Call.RIGHT:
			_arrow(canvas, at, size, Vector2.RIGHT, color)
		CallDefs.Call.ROW:
			for row: int in 2:
				var tip: Vector2 = at + Vector2(0.0, size * (-0.42 + 0.46 * float(row)))
				var points: PackedVector2Array = [
					tip + Vector2(-0.44, 0.4) * size, tip, tip + Vector2(0.44, 0.4) * size
				]
				canvas.draw_polyline(points, color, size * 0.2, true)
		CallDefs.Call.STOP:
			_polygon(canvas, at, size * 0.5, 8, PI / 8.0, color)
			canvas.draw_line(
				at + Vector2(-0.24, 0.0) * size,
				at + Vector2(0.24, 0.0) * size,
				Color(1.0, 1.0, 1.0, 0.95),
				size * 0.16
			)
		CallDefs.Call.BAIL:
			_shape(canvas, at, size, [-0.4, -0.16, 0.4, -0.16, 0.28, 0.48, -0.28, 0.48], color)
			canvas.draw_arc(at + Vector2(0.0, -0.14) * size, size * 0.3, PI, TAU, 12, color, 3.0)
		CallDefs.Call.LOOK:
			canvas.draw_circle(at + Vector2(0.0, -0.1) * size, size * 0.34, color)
			_shape(canvas, at, size, [-0.28, 0.08, 0.28, 0.08, 0.0, 0.54], color)
			canvas.draw_circle(
				at + Vector2(0.0, -0.1) * size, size * 0.14, Color(1.0, 1.0, 1.0, 0.95)
			)
		CallDefs.Call.NICE:
			var star: PackedVector2Array = PackedVector2Array()
			for point: int in 10:
				var reach: float = 0.52 if point % 2 == 0 else 0.23
				star.append(at + Vector2.UP.rotated(TAU * float(point) / 10.0) * reach * size)
			canvas.draw_colored_polygon(star, color)
		_:
			_shape(canvas, at, size, [-0.13, -0.5, 0.13, -0.5, 0.07, 0.16, -0.07, 0.16], color)
			canvas.draw_circle(at + Vector2(0.0, 0.38) * size, size * 0.11, color)


static func _arrow(
	canvas: CanvasItem, at: Vector2, size: float, way: Vector2, color: Color
) -> void:
	var across: Vector2 = way.orthogonal()
	var head: PackedVector2Array = [
		at + way * size * 0.52,
		at + across * size * 0.46 - way * size * 0.02,
		at - across * size * 0.46 - way * size * 0.02,
	]
	canvas.draw_colored_polygon(head, color)
	canvas.draw_line(at, at - way * size * 0.48, color, size * 0.32)


static func _polygon(
	canvas: CanvasItem, at: Vector2, radius: float, corners: int, turn: float, color: Color
) -> void:
	var points: PackedVector2Array = PackedVector2Array()
	for corner: int in corners:
		points.append(at + Vector2.RIGHT.rotated(turn + TAU * float(corner) / corners) * radius)
	canvas.draw_colored_polygon(points, color)


## flat: x and y of every corner, in parts of size around the middle.
static func _shape(
	canvas: CanvasItem, at: Vector2, size: float, flat: PackedFloat32Array, color: Color
) -> void:
	var points: PackedVector2Array = PackedVector2Array()
	for index: int in range(0, flat.size(), 2):
		points.append(at + Vector2(flat[index], flat[index + 1]) * size)
	canvas.draw_colored_polygon(points, color)
