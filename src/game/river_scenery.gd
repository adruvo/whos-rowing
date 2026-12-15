class_name RiverScenery
extends Node3D
## Builds everything that stands still in a leg from the River data: the water ribbon,
## the banks, rocks with foam, trees, bridges, the dock and the finish.
## Sim (x, y) maps to world (x, height, -y): downstream is into the screen.

const WATER_SHADER: Shader = preload("res://src/game/water.gdshader")
const FOAM_SHADER: Shader = preload("res://src/game/foam.gdshader")
## Distances from the water's edge and heights of the bank lines. The near meadow has more
## lines, so the ground rolls there instead of lying in one big facet.
const BANK_OFFSETS: PackedFloat32Array = [-1.6, 0.4, 1.6, 3.5, 7.0, 12.0, 55.0, 150.0]
const BANK_HEIGHTS: PackedFloat32Array = [-1.1, 0.3, 0.72, 1.1, 1.45, 1.7, 3.0, 12.0]
const GORGE_HEIGHTS: PackedFloat32Array = [-1.1, 3.0, 5.6, 7.5, 8.4, 9.0, 10.0, 16.0]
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
	"1565a8 4fb8e0 c9cfd2 3f8a5c 2a6a4e 6d7a86 1f5f48 2f7d74 a9c4d8",
	"1f5f8b 6fb7d6 dfe7ee eef3f8 c4d4e2 8a98a8 2f6b5a e8f1f7 cfe6f5",
	"0e7c86 3fd0c9 ecd29a b3b648 7d8c34 a8704a d4572a f2a93b ffd9b0",
]

var palette: PackedColorArray = PackedColorArray()
## Marsh, lamps and the stumps in the fog, only on rivers that have fog.
var fen: FenScenery
var trees: MultiMesh
## Pines, willows, leafy trees and snow on them (RiverWoods).
var woods: RiverWoods
## Grass, pebbles, flowers, snow and the like along the water (BankDress).
var dress: BankDress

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
	for step: Callable in steps(river):
		step.call()


## The same as build, in pieces that each take a few milliseconds: a view can run one per
## frame while a panel is open and have the next leg ready when it starts.
func steps(river: River) -> Array[Callable]:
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
	# In the tree at once: a build cut short must not leave a stray node.
	woods = RiverWoods.new()
	add_child(woods)
	dress = null
	fen = null
	var list: Array[Callable] = [_build_water.bind(0, 2), _build_water.bind(1, 2)]
	for side: float in [-1.0, 1.0]:
		list.append_array([_build_banks.bind(side, 0, 2), _build_banks.bind(side, 1, 2)])
	list.append_array([_build_rocks, _plant_woods, _build_props])
	if _is_fen():
		list.append(_build_fen)
	else:
		dress = BankDress.new()
		add_child(dress)
		list.append_array(dress.steps(self, river))
	return list


## Built for this river (the same leg of the same voyage).
func is_built_for(river: River) -> bool:
	return (
		_river != null
		and _river.river_index == river.river_index
		and _river.leg_index == river.leg_index
		and _river.seed_value == river.seed_value
		and is_equal_approx(_river.length, river.length)
	)


func _plant_woods() -> void:
	woods.build(self, _river)
	trees = woods.trees


func _build_fen() -> void:
	fen = FenScenery.new()
	add_child(fen)
	fen.build(_river)


func _is_fen() -> bool:
	return river_id() == "murmur"


func river_id() -> String:
	return RiverDefs.IDS[clampi(_river.river_index, 0, RiverDefs.IDS.size() - 1)]


func set_motion(amount: float) -> void:
	if _water_material != null:
		_water_material.set_shader_parameter("motion", amount)
		_foam_material.set_shader_parameter("motion", amount)


func foam_material() -> ShaderMaterial:
	return _foam_material


## 0 in open country, 1 between gorge walls.
static func gorge(river: River, y: float) -> float:
	return clampf((8.6 - river.half_width_at(y)) / 2.0, 0.0, 1.0)


## Height of the bank above the water at a distance from the edge, without the bumps.
func bank_height(offset: float, y: float) -> float:
	var gorge: float = gorge(_river, y)
	for index: int in range(1, BANK_OFFSETS.size()):
		if offset <= BANK_OFFSETS[index]:
			var t: float = inverse_lerp(BANK_OFFSETS[index - 1], BANK_OFFSETS[index], offset)
			var low: float = lerpf(BANK_HEIGHTS[index - 1], GORGE_HEIGHTS[index - 1], gorge)
			var high: float = lerpf(BANK_HEIGHTS[index], GORGE_HEIGHTS[index], gorge)
			return lerpf(low, high, clampf(t, 0.0, 1.0))
	return BANK_HEIGHTS[BANK_HEIGHTS.size() - 1]


func _build_water(part: int, parts: int) -> void:
	var tool: SurfaceTool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var columns: PackedFloat32Array = [0.0, 0.2, 0.5, 0.8, 1.0]
	var rows: int = int((_river.length + LEAD_IN + LEAD_OUT) / River.STEP)
	for row: int in range(rows * part / parts, rows * (part + 1) / parts):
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


func _build_banks(side: float, part: int, parts: int) -> void:
	var tool: SurfaceTool = MeshKit.begin()
	var step: float = River.STEP * 2.0
	var rows: int = int((_river.length + LEAD_IN + LEAD_OUT) / step)
	for row: int in range(rows * part / parts, rows * (part + 1) / parts):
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
	var gorge: float = gorge(_river, y)
	var height: float = lerpf(BANK_HEIGHTS[column], GORGE_HEIGHTS[column], gorge)
	return Vector3(x, surface_height(_river, y) + height + _bump(side, column, y), -y)


func _bump(side: float, column: int, y: float) -> float:
	if column < 2:
		return 0.0
	var amount: float = clampf(0.25 + BANK_OFFSETS[column] * 0.03, 0.0, 1.0)
	return (hash_of(roundi(y * 3.0) + column * 977 + int(side) * 31) - 0.5) * amount


## The real ground of the bank mesh at a distance from the water's edge, bumps included,
## so things that stand on it neither float nor sink.
func ground(side: float, offset: float, y: float) -> float:
	var step: float = River.STEP * 2.0
	var row: float = floorf((y + LEAD_IN) / step)
	var y0: float = -LEAD_IN + row * step
	var along: float = clampf((y - y0) / step, 0.0, 1.0)
	var column: int = BANK_OFFSETS.size() - 2
	for index: int in range(1, BANK_OFFSETS.size()):
		if offset <= BANK_OFFSETS[index]:
			column = index - 1
			break
	var across: float = clampf(
		inverse_lerp(BANK_OFFSETS[column], BANK_OFFSETS[column + 1], offset), 0.0, 1.0
	)
	var near: float = lerpf(
		_bank_point(side, column, y0).y, _bank_point(side, column + 1, y0).y, across
	)
	var far: float = lerpf(
		_bank_point(side, column, y0 + step).y, _bank_point(side, column + 1, y0 + step).y, across
	)
	return lerpf(near, far, along)


func _bank_color(column: int, y: float, row: int) -> Color:
	var sand: Color = palette[2]
	var grass: Color = palette[3]
	var dark: Color = palette[4]
	var bands: PackedColorArray = [
		sand.darkened(0.2),
		sand,
		sand.lerp(grass, 0.65),
		grass,
		grass.lerp(dark, 0.35),
		grass.lerp(dark, 0.7),
		dark.lerp(palette[8], 0.35),
	]
	var base: Color = bands[clampi(column, 0, bands.size() - 1)]
	# Patches of lighter and darker meadow that run along the river.
	if column >= 2:
		var patch: float = sin(y * 0.05 + float(column) * 1.3) * sin(y * 0.017 + float(column))
		base = base.lightened(patch * 0.08) if patch > 0.0 else base.darkened(-patch * 0.08)
	# Rock walls in layers: every band of the cliff a different stone.
	var cliff: Color = palette[5].lightened(0.1 * float(column % 2)).darkened(
		0.06 * float(column % 3 == 2)
	)
	base = base.lerp(cliff, gorge(_river, y) * (1.0 if column < 5 else 0.5))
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
	var caps: Dictionary[String, Color] = {
		"mellow": Color("6f9a3a"),
		"thunder": Color("4f8a52"),
		"floes": Color("f4f8fc"),
		"whirls": Color("8f9a3a")
	}
	var cap: Color = caps.get(river_id(), Color(0.0, 0.0, 0.0, 0.0))
	MeshKit.rock(tool, 11, palette[5].lerp(Color("8d99a6"), 0.5), cap)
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
