class_name RiverWater
extends Node3D
## The surface of the river: a ribbon that follows the banks and a disc with the shape of a
## funnel for every whirlpool. The look is in water.gdshader, the waves also in WaterShape.

const SHADER: Shader = preload("res://src/game/water.gdshader")
const PARTS: int = 10
## Meters between two rows and the columns from bank to bank.
const ROW: float = 1.0
const COLUMNS: int = 18
const COLUMNS_LOW: int = 12
## A river with an island in it is wider.
const COLUMNS_FORK: int = 30
## The ribbon runs this far under the banks.
const OVERLAP: float = 1.5
## The disc of a whirlpool is this much wider than the hole in the ribbon.
const DISC: float = 1.06
const MOST_WHIRLS: int = 8
## Per river: murk (how fast the bed fades with depth) and how strong the sun glitters.
const CLARITY: Array[Vector2] = [
	Vector2(0.55, 1.0),
	Vector2(1.1, 0.5),
	Vector2(0.7, 1.0),
	Vector2(0.6, 0.6),
	Vector2(0.5, 0.8),
	Vector2(0.62, 1.1),
]

var material: ShaderMaterial

var _river: River


func steps(river: River, palette: PackedColorArray) -> Array[Callable]:
	_river = river
	material = Look.paint(SHADER)
	# First of everything see-through: splashes, wakes and fog lie over it.
	material.render_priority = -40
	material.set_shader_parameter("wave_map", Look.WAVES)
	material.set_shader_parameter("foam_map", Look.FOAM)
	material.set_shader_parameter("deep_color", palette[0])
	material.set_shader_parameter("shallow_color", palette[1])
	material.set_shader_parameter("bed_color", palette[2])
	var clarity: Vector2 = CLARITY[clampi(river.river_index, 0, CLARITY.size() - 1)]
	material.set_shader_parameter("murk", clarity.x)
	material.set_shader_parameter("glints", clarity.y)
	# The marsh is nearly still.
	var still: bool = RiverDefs.IDS[river.river_index] == "murmur"
	material.set_shader_parameter("liveliness", 0.6 if still else 1.0)
	material.set_shader_parameter("dip", WaterShape.DIP)
	material.set_shader_parameter("night", RiverAir.light_of(river)["stars"])
	var holes: Array[Vector4] = []
	for index: int in MOST_WHIRLS:
		var hole: Vector4 = Vector4.ZERO
		if index < river.whirls.size():
			var whirl: Vector4 = river.whirls[index]
			hole = Vector4(whirl.x, -whirl.y, whirl.z, whirl.w)
		holes.append(hole)
	material.set_shader_parameter("holes", holes)
	var list: Array[Callable] = []
	for part: int in PARTS:
		list.append(_ribbon.bind(part))
	for index: int in mini(river.whirls.size(), MOST_WHIRLS):
		list.append(_disc.bind(river.whirls[index]))
	return list


## The map of what happens on the water, see WaterMarks.
func set_marks(map: Texture2D) -> void:
	for node: Node in get_children():
		var paint: ShaderMaterial = (node as MeshInstance3D).material_override
		paint.set_shader_parameter("marks_map", map)


func set_motion(amount: float) -> void:
	for node: Node in get_children():
		var paint: ShaderMaterial = (node as MeshInstance3D).material_override
		paint.set_shader_parameter("motion", amount)


func _ribbon(part: int) -> void:
	var total: int = int((_river.length + RiverScenery.LEAD_IN + RiverScenery.LEAD_OUT) / ROW)
	var from: int = total * part / PARTS
	var to: int = total * (part + 1) / PARTS
	var columns: int = COLUMNS_LOW if Look.is_low() else COLUMNS
	for row: int in range(from, to + 1):
		if _river.is_forked(-RiverScenery.LEAD_IN + float(row) * ROW):
			columns = COLUMNS_FORK
			break
	var grid: WaterGrid = WaterGrid.new(_river)
	for row: int in range(from, to + 1):
		var y: float = -RiverScenery.LEAD_IN + float(row) * ROW
		grid.add_row(y, columns, OVERLAP)
	grid.weave(columns + 1)
	_add(grid.mesh(), material)


## A round piece of water with rings that get closer toward the eye.
func _disc(whirl: Vector4) -> void:
	var spokes: int = 56
	var rings: int = 18
	var grid: WaterGrid = WaterGrid.new(_river)
	for ring: int in rings + 1:
		var away: float = whirl.z * DISC * pow(float(ring) / float(rings), 1.3)
		for spoke: int in spokes + 1:
			var angle: float = TAU * float(spoke) / float(spokes)
			grid.add(Vector2(whirl.x, whirl.y) + Vector2(cos(angle), sin(angle)) * away)
	grid.weave(spokes + 1)
	var paint: ShaderMaterial = Look.track(material.duplicate() as ShaderMaterial, SHADER)
	paint.render_priority = material.render_priority + 1
	paint.set_shader_parameter("eye", Vector4(whirl.x, -whirl.y, whirl.z, whirl.w))
	_add(grid.mesh(), paint)


func _add(mesh: ArrayMesh, paint: ShaderMaterial) -> void:
	var node: MeshInstance3D = MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = paint
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.extra_cull_margin = 1.5
	add_child(node)


## Points of the surface with what the shader wants to know about each.
class WaterGrid:
	var _river: River
	var _points: PackedVector3Array = PackedVector3Array()
	var _colors: PackedColorArray = PackedColorArray()
	var _along: PackedVector2Array = PackedVector2Array()
	var _shore: PackedVector2Array = PackedVector2Array()
	var _indices: PackedInt32Array = PackedInt32Array()

	func _init(river: River) -> void:
		_river = river

	func add(point: Vector2) -> void:
		var out: float = point.x - _river.center_at(point.y)
		_points.append(RiverScenery.to_world(_river, point))
		_colors.append(
			Color(WaterShape.rough_at(_river, point.y), WaterShape.fall_at(_river, point.y), 0.0)
		)
		_along.append(Vector2(out, point.y))
		_shore.append(Vector2(_river.half_width_at(point.y) - absf(out), _river.speed_at(point)))

	## A whole row across the river: everything but the place across is the same for all of it.
	func add_row(y: float, columns: int, overlap: float) -> void:
		var half: float = _river.half_width_at(y)
		var middle: Vector3 = RiverScenery.to_world(_river, Vector2(_river.center_at(y), y))
		var wild: Color = Color(WaterShape.rough_at(_river, y), WaterShape.fall_at(_river, y), 0.0)
		var current: float = _river.speed_at(Vector2(_river.center_at(y), y))
		var is_forked: bool = _river.fork_at(y) != null
		for column: int in columns + 1:
			var out: float = (float(column) / float(columns) * 2.0 - 1.0) * (half + overlap)
			_points.append(middle + Vector3(out, 0.0, 0.0))
			_colors.append(wild)
			_along.append(Vector2(out, y))
			if is_forked:
				var at: Vector2 = Vector2(_river.center_at(y) + out, y)
				var edges: Vector2 = _river.edges_at(at)
				var shore: float = minf(at.x - edges.x, edges.y - at.x)
				_shore.append(Vector2(shore, _river.speed_at(at)))
				continue
			_shore.append(Vector2(half - absf(out), current))

	func weave(wide: int) -> void:
		for row: int in _points.size() / wide - 1:
			for column: int in wide - 1:
				var a: int = row * wide + column
				_indices.append_array([a, a + wide, a + 1, a + 1, a + wide, a + wide + 1])

	func mesh() -> ArrayMesh:
		var up: PackedVector3Array = PackedVector3Array()
		up.resize(_points.size())
		up.fill(Vector3.UP)
		var arrays: Array = []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = _points
		arrays[Mesh.ARRAY_NORMAL] = up
		arrays[Mesh.ARRAY_COLOR] = _colors
		arrays[Mesh.ARRAY_TEX_UV] = _along
		arrays[Mesh.ARRAY_TEX_UV2] = _shore
		arrays[Mesh.ARRAY_INDEX] = _indices
		var result: ArrayMesh = ArrayMesh.new()
		result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		return result
