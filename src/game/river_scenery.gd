class_name RiverScenery
extends Node3D
## Builds everything that stands still in a leg from the River data: the water ribbon,
## the banks, rocks with foam, trees, bridges, the dock and the finish.
## Sim (x, y) maps to world (x, height, -y): downstream is into the screen.

const WATER_SHADER: Shader = preload("res://src/game/water.gdshader")
const FOAM_SHADER: Shader = preload("res://src/game/foam.gdshader")
const BANK_OFFSETS: PackedFloat32Array = [-1.6, 0.4, 3.5, 12.0, 55.0, 150.0]
const BANK_HEIGHTS: PackedFloat32Array = [-1.1, 0.3, 1.1, 1.7, 3.0, 12.0]
const GORGE_HEIGHTS: PackedFloat32Array = [-1.1, 3.0, 7.5, 9.0, 10.0, 16.0]
const BRIDGE_HEIGHT: float = 2.7
const FALL_SHADER: Shader = preload("res://src/game/waterfall.gdshader")
const FALL_CLEARING: float = 12.0
const LEAD_IN: float = 50.0
const LEAD_OUT: float = 80.0
## Per river: water deep, water shallow, sand, grass, grass dark, cliff, tree, tree alt, sky.
const PALETTE_SIZE: int = 9
## One string per river, nine colors apart by spaces.
const PALETTES: PackedStringArray = [
	"0a8fb5 48d6c9 e3bd80 7fbf45 4f9c3c a89078 3f9b46 f08c3a 9be3f5",
	"2d4f7c 5f8fa8 8d7f78 5d8a5c 3d6a58 6b6480 6aa77a b58bc4 c9a9d6",
	"12809c 5fd0b4 d9b47c c09a3e 9c7028 9a6b4f c9592a f2b134 ffd9a8",
	"1565a8 4fb8e0 cfd4d8 4f9a66 2f7d5c 6d7a86 1f6b4f 3c8f8a b8d8f0",
	"1f5f8b 6fb7d6 dfe7ee eef3f8 c4d4e2 8a98a8 2f6b5a e8f1f7 cfe6f5",
	"0e7c86 3fd0c9 f1d9a0 8cc63f 5e9e3a b07b52 2e8b57 ff9f43 a6e7f0",
]

var palette: PackedColorArray = PackedColorArray()
## Marsh, lamps and the stumps in the fog, only on rivers that have fog.
var fen: FenScenery
var trees: MultiMesh

var _river: River
var _water_material: ShaderMaterial
var _foam_material: ShaderMaterial


## Height of the water surface in world units, with a short slope at every waterfall.
static func surface_height(river: River, y: float) -> float:
	var height: float = 0.0
	for fall_y: float in river.falls:
		height -= River.FALL_DROP * smoothstep(fall_y, fall_y + 1.2, y)
	return height


static func to_world(river: River, point: Vector2, lift: float = 0.0) -> Vector3:
	return Vector3(point.x, surface_height(river, point.y) + lift, -point.y)


func build(river: River) -> void:
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	_river = river
	palette = PackedColorArray()
	var colors: PackedStringArray = (
		PALETTES[clampi(river.river_index, 0, PALETTES.size() - 1)].split(" ")
	)
	for index: int in PALETTE_SIZE:
		palette.append(Color(colors[index]))
	_water_material = ShaderMaterial.new()
	_water_material.shader = WATER_SHADER
	_water_material.set_shader_parameter("deep_color", palette[0])
	_water_material.set_shader_parameter("shallow_color", palette[1])
	_foam_material = ShaderMaterial.new()
	_foam_material.shader = FOAM_SHADER
	set_motion(0.0 if Juice.reduced_motion else 1.0)
	_build_water()
	_build_banks()
	_build_rocks()
	_build_trees()
	_build_props()
	fen = null
	if _is_fen():
		fen = FenScenery.new()
		add_child(fen)
		fen.build(river)


func _is_fen() -> bool:
	return RiverDefs.IDS[_river.river_index] == "murmur"


func set_motion(amount: float) -> void:
	if _water_material != null:
		_water_material.set_shader_parameter("motion", amount)
		_foam_material.set_shader_parameter("motion", amount)


func foam_material() -> ShaderMaterial:
	return _foam_material


## 0 in open country, 1 between gorge walls.
static func gorge(river: River, y: float) -> float:
	return clampf((8.6 - river.half_width_at(y)) / 2.0, 0.0, 1.0)


func _bank_height(offset: float, y: float) -> float:
	var gorge: float = gorge(_river, y)
	for index: int in range(1, BANK_OFFSETS.size()):
		if offset <= BANK_OFFSETS[index]:
			var t: float = inverse_lerp(BANK_OFFSETS[index - 1], BANK_OFFSETS[index], offset)
			var low: float = lerpf(BANK_HEIGHTS[index - 1], GORGE_HEIGHTS[index - 1], gorge)
			var high: float = lerpf(BANK_HEIGHTS[index], GORGE_HEIGHTS[index], gorge)
			return lerpf(low, high, clampf(t, 0.0, 1.0))
	return BANK_HEIGHTS[BANK_HEIGHTS.size() - 1]


func _build_water() -> void:
	var tool: SurfaceTool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var columns: PackedFloat32Array = [0.0, 0.2, 0.5, 0.8, 1.0]
	var rows: int = int((_river.length + LEAD_IN + LEAD_OUT) / River.STEP)
	for row: int in rows:
		var y0: float = -LEAD_IN + float(row) * River.STEP
		var y1: float = y0 + River.STEP
		for column: int in columns.size() - 1:
			var corners: Array[Vector2] = [
				Vector2(columns[column], y0),
				Vector2(columns[column + 1], y1),
				Vector2(columns[column + 1], y0),
				Vector2(columns[column], y0),
				Vector2(columns[column], y1),
				Vector2(columns[column + 1], y1),
			]
			for corner: Vector2 in corners:
				var half: float = _river.half_width_at(corner.y) + 1.4
				var x: float = _river.center_at(corner.y) + (corner.x * 2.0 - 1.0) * half
				var wild: float = clampf((_river.current_at(corner.y) - 1.6) / 2.0, 0.0, 1.0)
				tool.set_color(Color(wild, _fall_amount(corner.y), 0.0))
				tool.set_uv(corner)
				tool.set_normal(Vector3.UP)
				tool.add_vertex(Vector3(x, surface_height(_river, corner.y), -corner.y))
	var node: MeshInstance3D = MeshInstance3D.new()
	node.mesh = tool.commit()
	node.material_override = _water_material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)


func _fall_amount(y: float) -> float:
	var amount: float = 0.0
	for fall_y: float in _river.falls:
		amount = maxf(amount, 1.0 - smoothstep(2.5, 7.0, absf(y - fall_y - 2.0)))
	return amount


func _build_banks() -> void:
	var tool: SurfaceTool = MeshKit.begin()
	var step: float = River.STEP * 2.0
	var rows: int = int((_river.length + LEAD_IN + LEAD_OUT) / step)
	for side: float in [-1.0, 1.0]:
		for row: int in rows:
			var y0: float = -LEAD_IN + float(row) * step
			var y1: float = y0 + step
			for column: int in BANK_OFFSETS.size() - 1:
				var a: Vector3 = _bank_point(side, column, y0)
				var b: Vector3 = _bank_point(side, column + 1, y0)
				var c: Vector3 = _bank_point(side, column + 1, y1)
				var d: Vector3 = _bank_point(side, column, y1)
				var color: Color = _bank_color(column, (y0 + y1) * 0.5, row)
				MeshKit.tri(tool, a, b, c, color, Vector3.UP)
				MeshKit.tri(tool, a, c, d, color.darkened(0.04), Vector3.UP)
	add_child(MeshKit.instance(tool, false))


func _bank_point(side: float, column: int, y: float) -> Vector3:
	var offset: float = BANK_OFFSETS[column]
	var x: float = _river.center_at(y) + side * (_river.half_width_at(y) + offset)
	var bump: float = 0.0
	if column >= 2:
		bump = (
			(hash_of(roundi(y * 3.0) + column * 977 + int(side) * 31) - 0.5) * float(column) * 0.5
		)
	var gorge: float = gorge(_river, y)
	var height: float = lerpf(BANK_HEIGHTS[column], GORGE_HEIGHTS[column], gorge) + bump
	return Vector3(x, surface_height(_river, y) + height, -y)


func _bank_color(column: int, y: float, row: int) -> Color:
	var base: Color = palette[2]
	if column == 0:
		base = palette[2].darkened(0.15)
	elif column == 1:
		base = palette[2].lerp(palette[3], 0.6)
	elif column == 2:
		base = palette[3]
	elif column == 3:
		base = palette[3].lerp(palette[4], 0.6)
	else:
		base = palette[4].lerp(palette[8], 0.35)
	var cliff: Color = palette[5].lightened(0.1 * float(column % 2))
	base = base.lerp(cliff, gorge(_river, y) * (1.0 if column < 3 else 0.5))
	return base.darkened(hash_of(row * 13 + column * 101) * 0.07)


static func hash_of(value: int) -> float:
	var mixed: int = (value * 1103515245 + 12345) & 0x7FFFFFFF
	mixed = (mixed ^ (mixed >> 13)) * 1274126177 & 0x7FFFFFFF
	return float(mixed % 10007) / 10007.0


func _build_rocks() -> void:
	var stones: Array[int] = []
	for index: int in _river.rocks.size():
		if _river.fog_at(_river.rocks[index].y) < 0:
			stones.append(index)
	if stones.is_empty():
		return
	var tool: SurfaceTool = MeshKit.begin()
	MeshKit.rock(tool, 11, palette[5].lerp(Color("8d99a6"), 0.5))
	var rocks: MultiMesh = MultiMesh.new()
	rocks.transform_format = MultiMesh.TRANSFORM_3D
	rocks.mesh = MeshKit.commit(tool)
	rocks.instance_count = stones.size()
	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = Vector2.ONE
	plane.material = _foam_material
	var foam: MultiMesh = MultiMesh.new()
	foam.transform_format = MultiMesh.TRANSFORM_3D
	foam.use_colors = true
	foam.mesh = plane
	foam.instance_count = stones.size()
	for place: int in stones.size():
		var index: int = stones[place]
		var rock: Vector3 = _river.rocks[index]
		var at: Vector3 = to_world(_river, Vector2(rock.x, rock.y))
		var tall: float = 0.8 + hash_of(index * 7 + 3) * 0.7
		var basis: Basis = Basis(Vector3.UP, hash_of(index * 5 + 1) * TAU).scaled(
			Vector3(rock.z, rock.z * tall, rock.z)
		)
		rocks.set_instance_transform(place, Transform3D(basis, at))
		var ring: Basis = Basis.IDENTITY.scaled(Vector3(rock.z * 3.6, 1.0, rock.z * 3.6))
		foam.set_instance_transform(place, Transform3D(ring, at + Vector3(0.0, 0.07, 0.0)))
		foam.set_instance_color(place, Color(1.0, 1.0, 1.0, 0.9))
	var rock_node: MultiMeshInstance3D = MultiMeshInstance3D.new()
	rock_node.multimesh = rocks
	add_child(rock_node)
	var foam_node: MultiMeshInstance3D = MultiMeshInstance3D.new()
	foam_node.multimesh = foam
	foam_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(foam_node)


func _build_trees() -> void:
	var tool: SurfaceTool = MeshKit.begin()
	if _is_fen():
		FenScenery.willow(tool)
	else:
		_pine(tool)
	trees = MultiMesh.new()
	trees.transform_format = MultiMesh.TRANSFORM_3D
	trees.use_colors = true
	trees.mesh = MeshKit.commit(tool)
	var places: Array[Transform3D] = []
	var colors: PackedColorArray = PackedColorArray()
	var y: float = -LEAD_IN
	var index: int = 0
	while y < _river.length + LEAD_OUT:
		for side: float in [-1.0, 1.0]:
			index += 1
			var offset: float = 4.5 + pow(hash_of(index * 17), 1.6) * 50.0
			if gorge(_river, y) > 0.3 and offset < 13.0:
				continue
			if y > River.DOCK_Y - 9.0 and y < River.DOCK_Y + 9.0 and side < 0.0 and offset < 10.0:
				continue
			if offset < FALL_CLEARING and _is_near_fall(y):
				continue
			var x: float = _river.center_at(y) + side * (_river.half_width_at(y) + offset)
			var ground: float = surface_height(_river, y) + _bank_height(offset, y) - 0.2
			var size: float = 0.9 + hash_of(index * 29 + 5) * 1.1
			var basis: Basis = Basis(Vector3.UP, hash_of(index) * TAU).scaled(
				Vector3(size, size * (0.9 + hash_of(index * 3) * 0.4), size)
			)
			places.append(Transform3D(basis, Vector3(x, ground, -y)))
			var leaf: Color = palette[6] if hash_of(index * 41) > 0.22 else palette[7]
			colors.append(leaf.darkened(hash_of(index * 53) * 0.18))
		y += 2.6
	trees.instance_count = places.size()
	for at: int in places.size():
		trees.set_instance_transform(at, places[at])
		trees.set_instance_color(at, colors[at])
	var node: MultiMeshInstance3D = MultiMeshInstance3D.new()
	node.multimesh = trees
	add_child(node)


func _pine(tool: SurfaceTool) -> void:
	MeshKit.prism(tool, Vector3.ZERO, 0.22, 0.16, 1.2, 5, Color("7a5230"))
	MeshKit.prism(tool, Vector3(0.0, 0.9, 0.0), 1.3, 0.0, 1.9, 6, Color.WHITE)
	MeshKit.prism(tool, Vector3(0.0, 1.9, 0.0), 1.0, 0.0, 1.7, 6, Color.WHITE.darkened(0.06), 0.5)
	MeshKit.prism(tool, Vector3(0.0, 2.9, 0.0), 0.65, 0.0, 1.3, 6, Color.WHITE, 1.0)


## Where the waterfall camera swings past, trees would stand in the picture.
func _is_near_fall(y: float) -> bool:
	for fall_y: float in _river.falls:
		if y > fall_y - 14.0 and y < fall_y + 18.0:
			return true
	return false


func _build_props() -> void:
	var tool: SurfaceTool = MeshKit.begin()
	_dock(tool, LegSim.dock_position(_river))
	for bridge_y: float in _river.bridges:
		_bridge(tool, bridge_y)
	for fall_y: float in _river.falls:
		_fall_lip(tool, fall_y)
	_finish(tool)
	add_child(MeshKit.instance(tool))
	for fall_y: float in _river.falls:
		_curtain(fall_y)
		_pool_foam(fall_y)
		add_child(_mist(fall_y))


func _dock(tool: SurfaceTool, boat: Vector2) -> void:
	var wood: Color = Color("c58a4b")
	var height: float = 0.42
	var left: float = boat.x + CrewSim.DOCK_LEFT - 6.0
	var right: float = boat.x - BoatSpec.HALF_WIDTH - 0.15
	var planks: int = 9
	for plank: int in planks:
		var t: float = (float(plank) + 0.5) / float(planks)
		var z: float = lerpf(-CrewSim.DOCK_Y - 0.4, CrewSim.DOCK_Y + 0.4, t)
		var tint: Color = wood.darkened(0.1 * float(plank % 2)).lightened(hash_of(plank * 7) * 0.06)
		MeshKit.box(
			tool,
			Vector3((left + right) * 0.5, height - 0.09, -(boat.y + z)),
			Vector3(right - left, 0.18, (CrewSim.DOCK_Y * 2.0 + 0.8) / float(planks) - 0.05),
			tint
		)
	for post: int in 6:
		var px: float = right - 0.2 if post % 2 == 0 else right - 4.2
		var pz: float = lerpf(-CrewSim.DOCK_Y, CrewSim.DOCK_Y, float(post / 2) / 2.0)
		MeshKit.prism(
			tool, Vector3(px, -1.2, -(boat.y + pz)), 0.2, 0.18, 2.1 + height, 6, Color("8a5a2b")
		)
	# A little warehouse on the bank behind the dock.
	var hut: Vector3 = Vector3(left - 1.5, 1.0, -(boat.y + 1.0))
	MeshKit.box(tool, hut + Vector3(0.0, 1.3, 0.0), Vector3(5.0, 2.6, 6.0), Color("f4e3c1"))
	MeshKit.box(
		tool,
		hut + Vector3(0.0, 3.0, 0.0),
		Vector3(5.8, 0.9, 6.8),
		Color("e4572e"),
		Basis.IDENTITY,
		Color("f0764f")
	)
	MeshKit.box(tool, hut + Vector3(2.55, 0.9, 0.0), Vector3(0.1, 1.8, 1.3), Color("7a4a26"))


func _bridge(tool: SurfaceTool, y: float) -> void:
	var center: float = _river.center_at(y)
	var half: float = _river.half_width_at(y)
	var water: float = surface_height(_river, y)
	var stone: Color = Color("b9b2a6")
	var deck_y: float = water + BRIDGE_HEIGHT
	MeshKit.box(
		tool,
		Vector3(center, deck_y + 0.25, -y),
		Vector3(half * 2.0 + 9.0, 0.5, 3.4),
		stone,
		Basis.IDENTITY,
		Color("d8c9a3")
	)
	for side: float in [-1.0, 1.0]:
		MeshKit.box(
			tool,
			Vector3(center, deck_y + 0.85, -y + side * 1.55),
			Vector3(half * 2.0 + 9.0, 0.7, 0.3),
			stone.darkened(0.12)
		)
		MeshKit.box(
			tool,
			Vector3(center + side * half * 0.46, water + BRIDGE_HEIGHT * 0.5, -y),
			Vector3(1.5, BRIDGE_HEIGHT, 3.0),
			stone.darkened(0.2)
		)
		MeshKit.box(
			tool,
			Vector3(center + side * (half + 2.6), water + BRIDGE_HEIGHT * 0.5, -y),
			Vector3(3.2, BRIDGE_HEIGHT, 3.2),
			stone.darkened(0.2)
		)
	# Warning stripes: this bridge is low.
	for stripe: int in 9:
		var x: float = center + (float(stripe) - 4.0) * half * 0.2
		var tint: Color = Color("ffc93c") if stripe % 2 == 0 else Color("2b2b2b")
		MeshKit.box(
			tool, Vector3(x, deck_y + 0.02, -y + 1.72), Vector3(half * 0.2, 0.45, 0.08), tint
		)


## Cliffs and boulders on both sides of a waterfall.
func _fall_lip(tool: SurfaceTool, y: float) -> void:
	var stone: Color = palette[5].darkened(0.08)
	var top: float = surface_height(_river, y - 1.0)
	for side: float in [-1.0, 1.0]:
		for rock: int in 9:
			var along: float = -2.6 + float(rock % 5) * 1.5
			var seed_value: int = rock * 31 + int(side) * 7 + roundi(y)
			var half: float = _river.half_width_at(y + along)
			var center: float = _river.center_at(y + along)
			var size: float = 1.3 + hash_of(seed_value) * 0.8
			var height: float = top - 0.9 - (3.4 if rock >= 5 else 0.0)
			if along > 1.0:
				height -= 1.8
			MeshKit.blob(
				tool,
				Vector3(center + side * (half + 1.2 + hash_of(seed_value + 1)), height, -y - along),
				Vector3(size, size * 1.35, size),
				stone.lightened(hash_of(seed_value + 2) * 0.12),
				Basis(Vector3.UP, hash_of(seed_value) * TAU),
				7,
				5
			)


## The sheet of falling water, a little in front of the step in the river bed.
func _curtain(y: float) -> void:
	var tool: SurfaceTool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var top: float = surface_height(_river, y - 1.0) + 0.07
	var columns: int = 14
	var rows: int = 8
	for row: int in rows:
		for column: int in columns:
			var corners: Array[Vector2i] = [
				Vector2i(0, 0),
				Vector2i(1, 0),
				Vector2i(1, 1),
				Vector2i(0, 0),
				Vector2i(1, 1),
				Vector2i(0, 1)
			]
			for corner: Vector2i in corners:
				var across: float = float(column + corner.x) / float(columns)
				var down: float = float(row + corner.y) / float(rows)
				var bulge: float = 0.22 * sin(across * 23.0) + 0.14 * sin(across * 41.0 + 2.0)
				var out: float = y - 0.9 + sqrt(down) * (3.0 + bulge)
				var half: float = _river.half_width_at(y) + 0.9
				var x: float = _river.center_at(y) + (across * 2.0 - 1.0) * half
				var height: float = top - (River.FALL_DROP + 0.1) * pow(down, 1.7)
				tool.set_uv(Vector2(across, down))
				tool.set_normal(Vector3(0.0, 0.5, -0.85).normalized())
				tool.add_vertex(Vector3(x, height, -out))
	var material: ShaderMaterial = ShaderMaterial.new()
	material.shader = FALL_SHADER
	material.set_shader_parameter("deep_color", palette[0])
	material.set_shader_parameter("shallow_color", palette[1])
	material.set_shader_parameter("motion", 0.0 if Juice.reduced_motion else 1.0)
	var node: MeshInstance3D = MeshInstance3D.new()
	node.mesh = tool.commit()
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)


## Piles of foam where the water lands.
func _pool_foam(y: float) -> void:
	var tool: SurfaceTool = MeshKit.begin()
	var water: float = surface_height(_river, y + 4.0)
	var half: float = _river.half_width_at(y + 2.5)
	for pile: int in 34:
		var across: float = (float(pile) + 0.5) / 34.0 * 2.0 - 1.0
		var seed_value: int = pile * 19 + roundi(y)
		var size: float = 0.45 + hash_of(seed_value) * 0.75
		var out: float = y + 2.1 + hash_of(seed_value + 3) * 1.6
		MeshKit.blob(
			tool,
			Vector3(_river.center_at(out) + across * half, water - 0.1, -out),
			Vector3(size, size * 0.6, size),
			Color.WHITE,
			Basis.IDENTITY,
			8,
			5
		)
	add_child(MeshKit.instance(tool, false))


func _mist(y: float) -> CPUParticles3D:
	var mist: CPUParticles3D = CPUParticles3D.new()
	var sphere: SphereMesh = SphereMesh.new()
	sphere.radius = 0.42
	sphere.height = 0.84
	sphere.radial_segments = 8
	sphere.rings = 4
	var white: StandardMaterial3D = StandardMaterial3D.new()
	white.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	white.albedo_color = Color(1.0, 1.0, 1.0, 0.85)
	sphere.material = white
	mist.mesh = sphere
	mist.amount = 28
	mist.lifetime = 1.3
	mist.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	mist.emission_box_extents = Vector3(_river.half_width_at(y), 0.2, 0.8)
	mist.direction = Vector3.UP
	mist.spread = 35.0
	mist.initial_velocity_min = 1.5
	mist.initial_velocity_max = 3.5
	mist.gravity = Vector3(0.0, -3.0, 0.0)
	mist.scale_amount_min = 0.5
	mist.scale_amount_max = 1.4
	var shrink: Curve = Curve.new()
	shrink.add_point(Vector2(0.0, 1.0))
	shrink.add_point(Vector2(1.0, 0.0))
	mist.scale_amount_curve = shrink
	mist.position = to_world(_river, Vector2(_river.center_at(y + 4.0), y + 2.8), 0.2)
	mist.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mist


func _finish(tool: SurfaceTool) -> void:
	var y: float = _river.finish_y()
	var center: float = _river.center_at(y)
	var half: float = _river.half_width_at(y)
	var water: float = surface_height(_river, y)
	for side: float in [-1.0, 1.0]:
		MeshKit.prism(
			tool,
			Vector3(center + side * (half + 0.8), water - 0.5, -y),
			0.3,
			0.24,
			7.5,
			6,
			Color.WHITE
		)
	var flags: int = 14
	for flag: int in flags:
		var t: float = (float(flag) + 0.5) / float(flags)
		var x: float = lerpf(center - half - 0.8, center + half + 0.8, t)
		var sag: float = sin(t * PI) * 1.4
		var tint: Color = [Color("ff5d5d"), Color("ffc93c"), Color("4cc9f0"), Color("8fd14f")][
			flag % 4
		]
		MeshKit.tri(
			tool,
			Vector3(x - 0.6, water + 6.8 - sag, -y),
			Vector3(x + 0.6, water + 6.8 - sag, -y),
			Vector3(x, water + 5.6 - sag, -y),
			tint,
			Vector3.BACK
		)
	# Buoys across the line and a delivery dock on the left bank.
	for buoy: int in 7:
		var x: float = lerpf(center - half + 1.0, center + half - 1.0, float(buoy) / 6.0)
		var tint: Color = Color("ff5d5d") if buoy % 2 == 0 else Color.WHITE
		MeshKit.prism(tool, Vector3(x, water - 0.1, -y), 0.35, 0.2, 0.55, 6, tint)
	var hut: Vector3 = Vector3(center - half - 5.0, water + 1.0, -y - 9.0)
	MeshKit.box(
		tool,
		Vector3(center - half - 1.0, water + 0.35, -y - 9.0),
		Vector3(7.0, 0.2, 8.0),
		Color("c58a4b")
	)
	MeshKit.box(tool, hut + Vector3(0.0, 1.4, 0.0), Vector3(5.0, 2.8, 6.0), Color("fff1d0"))
	MeshKit.box(
		tool,
		hut + Vector3(0.0, 3.2, 0.0),
		Vector3(5.8, 0.9, 6.8),
		Color("3d8fd1"),
		Basis.IDENTITY,
		Color("5fb0ee")
	)
