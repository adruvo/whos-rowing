class_name RiverFalls
extends Node3D
## The waterfalls of a leg: the sheet of water over the lip, boulders on both sides and the
## mist that stands over the pool. The white water of the pool is part of the river surface.

const SHEET: Shader = preload("res://src/game/waterfall.gdshader")
const SPUME: Shader = preload("res://src/game/spume.gdshader")
const COLUMNS: int = 26
const ROWS: int = 12

var _river: River
## Height of the fall being built.
var _drop: float = 0.0


func build(river: River, palette: PackedColorArray) -> void:
	_river = river
	var sheet: ShaderMaterial = Look.paint(SHEET)
	sheet.set_shader_parameter("deep_color", palette[0])
	sheet.set_shader_parameter("shallow_color", palette[1])
	sheet.set_shader_parameter("foam_map", Look.FOAM)
	sheet.set_shader_parameter("motion", 0.0 if Juice.reduced_motion else 1.0)
	var stones: Array[Transform3D] = []
	for index: int in river.falls.size():
		var fall_y: float = river.falls[index]
		_drop = RiverScenery.fall_drop(river, index)
		_sheet(fall_y, sheet)
		_stones(fall_y, stones)
		add_child(_spume(fall_y))
	var tool: SurfaceTool = MeshKit.begin()
	MeshKit.rock(tool, 71, palette[5].darkened(0.12), -1.6, 14, 9)
	var paint: ShaderMaterial = MeshKit.solid().duplicate()
	paint.set_shader_parameter("grain", 0.95)
	var cover: Color = RiverScenery.STONE_COVER.get(
		RiverDefs.IDS[river.river_index], Color(0.0, 0.0, 0.0, 0.0)
	)
	paint.set_shader_parameter("cover", cover)
	var node: MultiMeshInstance3D = MultiMeshInstance3D.new()
	node.multimesh = FenScenery.crowd_of(MeshKit.commit(tool), stones)
	node.material_override = paint
	add_child(node)


## Cliffs and boulders on both sides of a waterfall.
func _stones(y: float, stones: Array[Transform3D]) -> void:
	var top: float = RiverScenery.surface_height(_river, y - 1.0)
	for side: float in [-1.0, 1.0]:
		for rock: int in 13:
			var along: float = -3.0 + float(rock % 6) * 1.5
			var seed_value: int = rock * 31 + int(side) * 7 + roundi(y)
			var half: float = _river.half_width_at(y + along)
			var center: float = _river.center_at(y + along)
			var size: float = 1.1 + RiverScenery.hash_of(seed_value) * 1.0
			var height: float = top - 0.5 - (3.2 if rock >= 6 else 0.0)
			if along > 1.0:
				# Below the fall the camera swings past: low stones only.
				size *= 0.6
				height = top - _drop - 0.1
			var out: float = half + 1.1 + RiverScenery.hash_of(seed_value + 1) * 1.5
			stones.append(
				Transform3D(
					Basis(Vector3.UP, RiverScenery.hash_of(seed_value + 4) * TAU).scaled(
						Vector3(size, size * 1.25, size)
					),
					Vector3(center + side * out, height, -y - along)
				)
			)


## The sheet of falling water, a little in front of the step in the river bed.
func _sheet(y: float, material: ShaderMaterial) -> void:
	var points: PackedVector3Array = PackedVector3Array()
	var normals: PackedVector3Array = PackedVector3Array()
	var uvs: PackedVector2Array = PackedVector2Array()
	var indices: PackedInt32Array = PackedInt32Array()
	var top: float = RiverScenery.surface_height(_river, y - 1.0) + 0.06
	var half: float = _river.half_width_at(y) + 0.9
	for row: int in ROWS + 1:
		for column: int in COLUMNS + 1:
			var across: float = float(column) / float(COLUMNS)
			var down: float = float(row) / float(ROWS)
			var bulge: float = 0.26 * sin(across * 23.0) + 0.16 * sin(across * 41.0 + 2.0)
			var out: float = y - 0.9 + sqrt(down) * (3.0 + bulge)
			var x: float = _river.center_at(y) + (across * 2.0 - 1.0) * half
			points.append(Vector3(x, top - (_drop + 0.1) * pow(down, 1.7), -out))
			var lean: float = lerpf(1.0, 0.25, down)
			normals.append(Vector3(0.0, lean, -(1.0 - lean * 0.6)).normalized())
			uvs.append(Vector2((across * 2.0 - 1.0) * half, down))
	for row: int in ROWS:
		for column: int in COLUMNS:
			var a: int = row * (COLUMNS + 1) + column
			var b: int = a + COLUMNS + 1
			indices.append_array([a, b, a + 1, a + 1, b, b + 1])
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var node: MeshInstance3D = MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)


## Clumps of foam and clouds of mist along the foot of the sheet.
func _spume(y: float) -> MultiMeshInstance3D:
	var few: int = 2 if Look.is_low() else 1
	var clumps: int = 110 / few
	var clouds: int = 34 / few
	# What stands over the lip and tells from far away what comes.
	var plumes: int = 18 / few
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2.ONE * 2.0
	var crowd: MultiMesh = MultiMesh.new()
	crowd.transform_format = MultiMesh.TRANSFORM_3D
	crowd.use_custom_data = true
	crowd.mesh = quad
	crowd.instance_count = clumps + clouds + plumes
	var pool: float = RiverScenery.surface_height(_river, y + 3.0)
	var half: float = _river.half_width_at(y + 2.0) + 0.4
	for index: int in clumps + clouds + plumes:
		var h1: float = RiverScenery.hash_of(index * 13 + 1)
		var h2: float = RiverScenery.hash_of(index * 29 + 5)
		var h3: float = RiverScenery.hash_of(index * 43 + 9)
		var cloud: bool = index >= clumps
		var x: float = _river.center_at(y + 2.0) + (h1 * 2.0 - 1.0) * half
		var ahead: float = 1.7 + h2 * (1.6 if cloud else 0.9)
		crowd.set_instance_transform(
			index, Transform3D(Basis(), Vector3(x, pool - (0.0 if cloud else 0.15), -y - ahead))
		)
		var size: float = lerpf(1.1, 2.3, h3) if cloud else lerpf(0.22, 0.62, h3 * h3)
		var kind: float = 1.0 if cloud else 0.0
		var seconds: float = lerpf(2.6, 4.2, h2) if cloud else lerpf(0.75, 1.15, h2)
		if index >= clumps + clouds:
			size = lerpf(2.4, 3.6, h3)
			seconds = 4.4 + h2
			kind = 1.0 + (_drop + 3.2) / seconds
		crowd.set_instance_custom_data(
			index, Color(RiverScenery.hash_of(index * 7), kind, size, seconds)
		)
	var paint: ShaderMaterial = Look.paint(SPUME)
	paint.render_priority = 2
	paint.set_shader_parameter("foam_map", Look.FOAM)
	paint.set_shader_parameter("motion", 0.0 if Juice.reduced_motion else 1.0)
	var node: MultiMeshInstance3D = MultiMeshInstance3D.new()
	node.multimesh = crowd
	node.material_override = paint
	node.extra_cull_margin = 12.0
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node
