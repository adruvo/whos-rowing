extends RefCounted
## The picture on the app icon: the captain and the duck in one boat, each sure that the other
## one is not rowing. Big flat shapes with a dark line around them, so two faces and a boat are
## still there at 16 pixels. Places are given from -1 to 1 across the tile.

const LINE: Color = Color("0d2f3f")
const WIDE: float = 0.05

var _art: Control
var _half: float = 1.0


func background(size: int) -> Node:
	var art: Control = _canvas(size)
	art.draw.connect(_draw_river)
	return art


func foreground(size: int) -> Node:
	var art: Control = _canvas(size)
	art.draw.connect(_draw_crew)
	return art


func _canvas(size: int) -> Control:
	var art: Control = Control.new()
	art.size = Vector2(size, size)
	_half = float(size) * 0.5
	art.draw.connect(func() -> void: _art = art)
	return art


func _at(x: float, y: float) -> Vector2:
	return Vector2(x + 1.0, y + 1.0) * _half


func _oval(x: float, y: float, rx: float, ry: float, turn: float = 0.0) -> PackedVector2Array:
	var points: PackedVector2Array = PackedVector2Array()
	for step: int in 96:
		var way: Vector2 = Vector2.from_angle(TAU * float(step) / 96.0) * Vector2(rx, ry)
		way = way.rotated(turn)
		points.append(_at(x + way.x, y + way.y))
	return points


func _fill(points: PackedVector2Array, color: Color, line: float = WIDE) -> void:
	if line > 0.0:
		var ring: PackedVector2Array = points.duplicate()
		ring.append(points[0])
		ring.append(points[1])
		_art.draw_polyline(ring, LINE, line * 2.0 * _half, true)
		for point: Vector2 in points:
			_art.draw_circle(point, line * _half, LINE)
	_art.draw_colored_polygon(points, color)


func _shape(corners: PackedVector2Array) -> PackedVector2Array:
	var points: PackedVector2Array = PackedVector2Array()
	for corner: Vector2 in corners:
		points.append(_at(corner.x, corner.y))
	return points


func _draw_river() -> void:
	_fill(
		_shape([Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]),
		Color("35b8dc"),
		0.0
	)
	_fill(_oval(0.0, 0.1, 1.05, 0.95), Color("7fdcec"), 0.0)
	_fill(_oval(0.0, 0.15, 0.78, 0.72), Color("c4f3f4"), 0.0)


func _draw_crew() -> void:
	_captain(-0.39, -0.06)
	_duck(0.46, 0.05)
	_boat()
	_water()


func _eye(x: float, y: float, size: float, look: float) -> void:
	_fill(_oval(x, y, size, size * 1.15), Color.WHITE, 0.028)
	_fill(_oval(x + look * size * 0.42, y + size * 0.1, size * 0.52, size * 0.62), LINE, 0.0)
	_fill(
		_oval(x + look * size * 0.42 + size * 0.16, y - size * 0.18, size * 0.18, size * 0.18),
		Color.WHITE,
		0.0
	)


func _captain(x: float, y: float) -> void:
	_fill(_oval(x, y + 0.6, 0.38, 0.4), Color("f0413f"))
	_fill(_oval(x, y, 0.44, 0.43), Color("ffcf9f"))
	_eye(x - 0.1, y - 0.02, 0.13, 0.9)
	_eye(x + 0.2, y - 0.02, 0.13, 0.9)
	# A moustache of two halves under a round nose.
	_fill(_oval(x - 0.08, y + 0.25, 0.2, 0.09, -0.22), Color("5a3422"), 0.02)
	_fill(_oval(x + 0.24, y + 0.25, 0.2, 0.09, 0.22), Color("5a3422"), 0.02)
	_fill(_oval(x + 0.09, y + 0.16, 0.09, 0.08), Color("f2a07a"), 0.02)
	# The cap.
	_fill(_oval(x - 0.02, y - 0.47, 0.5, 0.25), Color("fffaf0"))
	_fill(
		_shape(
			[
				Vector2(x - 0.42, y - 0.4),
				Vector2(x + 0.4, y - 0.4),
				Vector2(x + 0.43, y - 0.2),
				Vector2(x - 0.43, y - 0.2)
			]
		),
		Color("1d4f86"),
		0.03
	)
	_fill(_oval(x + 0.04, y - 0.31, 0.09, 0.09), Color("ffd23f"), 0.0)


func _duck(x: float, y: float) -> void:
	_fill(_oval(x + 0.04, y + 0.52, 0.44, 0.38), Color("ffcf33"))
	# A tuft of three feathers behind the head.
	for feather: int in 3:
		var turn: float = -0.5 + 0.5 * float(feather)
		_fill(_oval(x + 0.05 + turn * 0.2, y - 0.42, 0.075, 0.17, turn), Color("ffd940"), 0.04)
	_fill(_oval(x, y, 0.42, 0.4), Color("ffd940"))
	_eye(x - 0.21, y - 0.09, 0.125, -0.9)
	_eye(x + 0.09, y - 0.09, 0.125, -0.9)
	# It has an opinion about the captain.
	_brow(x - 0.36, y - 0.3, x - 0.1, y - 0.2)
	_brow(x + 0.24, y - 0.3, x - 0.02, y - 0.2)
	_fill(_oval(x - 0.13, y + 0.17, 0.27, 0.12), Color("ff8a1f"))
	_art.draw_line(_at(x - 0.36, y + 0.17), _at(x + 0.1, y + 0.17), LINE, 0.03 * _half, true)


func _brow(x1: float, y1: float, x2: float, y2: float) -> void:
	_art.draw_line(_at(x1, y1), _at(x2, y2), LINE, 0.08 * _half, true)
	_art.draw_circle(_at(x1, y1), 0.04 * _half, LINE)
	_art.draw_circle(_at(x2, y2), 0.04 * _half, LINE)


func _boat() -> void:
	var hull: PackedVector2Array = PackedVector2Array()
	for step: int in 41:
		var t: float = float(step) / 40.0
		var x: float = lerpf(-0.9, 0.9, t)
		hull.append(Vector2(x, 0.4 + 0.1 * (1.0 - pow(absf(x) / 0.9, 2.0))))
	hull.append(Vector2(0.66, 1.1))
	hull.append(Vector2(-0.66, 1.1))
	_fill(_shape(hull), Color("e4572e"))
	var rail: PackedVector2Array = PackedVector2Array()
	for step: int in 41:
		var x: float = lerpf(-0.96, 0.96, float(step) / 40.0)
		rail.append(Vector2(x, 0.36 + 0.1 * (1.0 - pow(absf(x) / 0.96, 2.0))))
	for step: int in 41:
		var x: float = lerpf(0.94, -0.94, float(step) / 40.0)
		rail.append(Vector2(x, 0.5 + 0.1 * (1.0 - pow(absf(x) / 0.94, 2.0))))
	_fill(_shape(rail), Color("fff1d0"), 0.035)


func _water() -> void:
	for band: int in 2:
		var top: float = 0.76 + 0.12 * float(band)
		var points: PackedVector2Array = PackedVector2Array()
		for step: int in 81:
			var x: float = lerpf(-1.05, 1.05, float(step) / 80.0)
			points.append(Vector2(x, top + 0.045 * sin(x * 9.0 + float(band) * 2.0)))
		points.append(Vector2(1.05, 1.05))
		points.append(Vector2(-1.05, 1.05))
		_fill(_shape(points), Color("e9fbff") if band == 0 else Color("1787b0"), 0.0)
