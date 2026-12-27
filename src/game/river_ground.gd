class_name RiverGround
extends Node3D
## The land of a leg: the bed of the river, the banks, the meadow behind and the hills that
## close the picture. One height for every thing that stands on it (height).

const SHADER: Shader = preload("res://src/game/ground.gdshader")
## Pieces along the river: what is behind the boat or far ahead is not drawn.
const PARTS: int = 10
## Meters between two rows.
const ROW: float = 2.0
## Distances from the water's edge (m), denser where the camera looks.
const COLUMNS: PackedFloat32Array = [
	-14.0,
	-8.0,
	-4.5,
	-2.6,
	-1.6,
	-0.8,
	-0.2,
	0.2,
	0.7,
	1.3,
	2.0,
	2.9,
	4.0,
	5.4,
	7.0,
	9.2,
	12.0,
	16.0,
	22.0,
	30.0,
	42.0,
	58.0,
	80.0,
	110.0,
	150.0
]
## The hills start here and stand highest at the last column.
const HILLS: Vector2 = Vector2(20.0, 120.0)
## Highest hills per river (m): meadows, marsh, canyon, mountains, ice, autumn.
const HILL_TOPS: PackedFloat32Array = [26.0, 9.0, 46.0, 58.0, 48.0, 34.0]
## Meters from the edge where the turf begins.
const TURF: PackedFloat32Array = [1.5, 0.7, 2.6, 1.3, 1.1, 1.5]

static var _noise: FastNoiseLite
static var _woven: Dictionary[Vector2i, PackedInt32Array] = {}

var _river: River
var _rows: int = 0
## Heights per side, row by row. Filled part by part before anything stands on them.
var _heights: Array[PackedFloat32Array] = [PackedFloat32Array(), PackedFloat32Array()]
var _material: ShaderMaterial


func steps(river: River, palette: PackedColorArray) -> Array[Callable]:
	_river = river
	_rows = int((river.length + RiverScenery.LEAD_IN + RiverScenery.LEAD_OUT) / ROW) + 1
	if _noise == null:
		_noise = FastNoiseLite.new()
		_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		_noise.frequency = 1.0
		_noise.fractal_octaves = 3
	for side: int in 2:
		_heights[side].resize(_rows * COLUMNS.size())
	_material = Look.paint(SHADER)
	_material.set_shader_parameter("grain_map", Look.GRAIN)
	_material.set_shader_parameter("foam_map", Look.FOAM)
	_material.set_shader_parameter("sand", palette[2])
	_material.set_shader_parameter("grass", palette[3])
	_material.set_shader_parameter("dark", palette[4])
	_material.set_shader_parameter("cliff", palette[5])
	var index: int = clampi(river.river_index, 0, TURF.size() - 1)
	_material.set_shader_parameter("turf", TURF[index])
	_material.set_shader_parameter("snow", 1.0 if RiverDefs.IDS[index] == "floes" else 0.0)
	var list: Array[Callable] = []
	for side: int in 2:
		for part: int in PARTS:
			list.append(_raise.bind(side, part))
	for side: int in 2:
		for part: int in PARTS:
			list.append(_lay.bind(side, part))
	return list


## The look of the land, for the islands.
func paint() -> ShaderMaterial:
	return _material


## Height of the ground at a distance from the water's edge. side: -1 left, 1 right.
func height(side: float, offset: float, y: float) -> float:
	var row: float = clampf((y + RiverScenery.LEAD_IN) / ROW, 0.0, float(_rows - 1) - 0.001)
	var low: int = int(row)
	var column: int = COLUMNS.size() - 2
	for index: int in range(1, COLUMNS.size()):
		if offset <= COLUMNS[index]:
			column = index - 1
			break
	var across: float = clampf(inverse_lerp(COLUMNS[column], COLUMNS[column + 1], offset), 0.0, 1.0)
	var heights: PackedFloat32Array = _heights[0 if side < 0.0 else 1]
	var at: int = low * COLUMNS.size() + column
	var near: float = lerpf(heights[at], heights[at + 1], across)
	at += COLUMNS.size()
	return lerpf(near, lerpf(heights[at], heights[at + 1], across), row - float(low))


func _part(part: int) -> Vector2i:
	return Vector2i((_rows - 1) * part / PARTS, (_rows - 1) * (part + 1) / PARTS)


func _raise(side: int, part: int) -> void:
	var rows: Vector2i = _part(part)
	var way: float = -1.0 if side == 0 else 1.0
	var top: float = HILL_TOPS[clampi(_river.river_index, 0, HILL_TOPS.size() - 1)]
	var last: int = rows.y + (1 if part == PARTS - 1 else 0)
	var soft: float = RiverScenery.softness(_river)
	for row: int in range(rows.x, last):
		var y: float = -RiverScenery.LEAD_IN + float(row) * ROW
		var water: float = RiverScenery.surface_height(_river, y)
		var gorge: float = RiverScenery.gorge(_river, y)
		var edge: float = _river.center_at(y) + way * _river.half_width_at(y)
		for column: int in COLUMNS.size():
			var offset: float = COLUMNS[column]
			var lift: float = RiverScenery.bank_profile(offset, gorge, soft)
			# In a gorge the rock of GorgeWalls stands before the slope.
			lift -= (
				0.9
				* gorge
				* (1.0 - soft)
				* smoothstep(0.4, 1.3, offset)
				* (1.0 - smoothstep(9.0, 12.0, offset))
			)
			if offset > 0.5:
				var x: float = edge + way * offset
				var rough: float = clampf(offset * 0.09, 0.05, 0.45)
				lift += _noise.get_noise_2d(x * 0.11, y * 0.11) * rough
				var hill: float = smoothstep(HILLS.x, HILLS.y, offset)
				if hill > 0.0:
					var shape: float = 0.5 + 0.5 * _noise.get_noise_2d(x * 0.011 + 9.0, y * 0.011)
					lift += hill * top * (0.15 + shape * shape * 1.5)
			_heights[side][row * COLUMNS.size() + column] = water + lift


## A gorge or a valley shades the river.
func _has_walls(rows: Vector2i) -> bool:
	for row: int in range(rows.x, rows.y + 1):
		if RiverScenery.gorge(_river, -RiverScenery.LEAD_IN + float(row) * ROW) > 0.05:
			return true
	return false


## The bank line wanders a little, so it never looks cut with a ruler. Only away from the
## water: the edge itself is where the boat stops.
func _wander(side: int, amount: float, y: float, column: int) -> float:
	var offset: float = COLUMNS[column]
	if amount <= 0.0 or offset < 0.5 or offset > 12.0:
		return 0.0
	return amount * (0.5 + 0.5 * _noise.get_noise_2d(y * 0.35, float(column) * 3.1 + float(side)))


## The triangles of a piece: the same for every piece of a side with as many rows.
static func _weave(side: int, rows: int) -> PackedInt32Array:
	var key: Vector2i = Vector2i(side, rows)
	if _woven.has(key):
		return _woven[key]
	var wide: int = COLUMNS.size()
	var indices: PackedInt32Array = PackedInt32Array()
	for row: int in rows:
		for column: int in wide - 1:
			var a: int = row * wide + column
			var b: int = a + wide
			if side == 0:
				indices.append_array([a, a + 1, b, a + 1, b + 1, b])
			else:
				indices.append_array([a, b, a + 1, a + 1, b, b + 1])
	_woven[key] = indices
	return indices


func _lay(side: int, part: int) -> void:
	var rows: Vector2i = _part(part)
	var way: float = -1.0 if side == 0 else 1.0
	var wide: int = COLUMNS.size()
	var points: PackedVector3Array = PackedVector3Array()
	var normals: PackedVector3Array = PackedVector3Array()
	var out: PackedVector2Array = PackedVector2Array()
	var over: PackedVector2Array = PackedVector2Array()
	var heights: PackedFloat32Array = _heights[side]
	var soft: float = RiverScenery.softness(_river)
	for row: int in range(rows.x, rows.y + 1):
		var y: float = -RiverScenery.LEAD_IN + float(row) * ROW
		var water: float = RiverScenery.surface_height(_river, y)
		var gorge: float = RiverScenery.gorge(_river, y)
		var edge: float = _river.center_at(y) + way * _river.half_width_at(y)
		var middle: float = _river.half_width_at(y)
		var wander: float = 0.7 * gorge * (1.0 - soft)
		var before: int = maxi(row - 1, 0) * wide
		var after: int = mini(row + 1, _rows - 1) * wide
		for column: int in wide:
			# The bed of both sides meets in the middle of the river.
			var offset: float = maxf(COLUMNS[column], -middle)
			var lift: float = heights[row * wide + column]
			points.append(
				Vector3(edge + way * (offset + _wander(side, wander, y, column)), lift, -y)
			)
			var inner: int = maxi(column - 1, 0)
			var outer: int = mini(column + 1, wide - 1)
			var slope_x: float = (
				(heights[row * wide + outer] - heights[row * wide + inner])
				/ (COLUMNS[outer] - COLUMNS[inner])
			)
			var slope_y: float = (heights[after + column] - heights[before + column]) / (ROW * 2.0)
			normals.append(Vector3(-slope_x * way, 1.0, slope_y).normalized())
			out.append(Vector2(COLUMNS[column], y))
			over.append(Vector2(lift - water, gorge))
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = out
	arrays[Mesh.ARRAY_TEX_UV2] = over
	arrays[Mesh.ARRAY_INDEX] = _weave(side, rows.y - rows.x)
	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var node: MeshInstance3D = MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = _material
	# Gorge walls shade the river; the open land has nothing to throw a shadow with.
	node.cast_shadow = (
		GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
		if _has_walls(rows)
		else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	)
	add_child(node)
