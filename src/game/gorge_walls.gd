class_name GorgeWalls
extends Node3D
## The rock of a gorge: beds of hard and soft stone laid in blocks before the slope of
## RiverGround. Hard beds stand out and hang over the soft ones, their ledges carry plants
## and nests, fallen stones lie at the foot and light falls in over the rim. Only for the
## eye: at boat height nothing comes closer to the water than FOOT.

const SHAFT: Shader = preload("res://src/game/shaft.gdshader")
## Meters of river per building step.
const PART: float = 24.0
## Walls lower than this (m) are left to the slope behind.
const LEAST: float = 1.6
const FOOT: float = 0.14
## Thickness of hard and soft beds, thinnest and thickest (m).
const HARD: Vector2 = Vector2(0.95, 1.75)
const SOFT: Vector2 = Vector2(0.4, 0.7)
## Distances along a block where its front has a row of points, 0 and 1 are the ends.
const ALONG: PackedFloat32Array = [0.0, 0.1, 0.5, 0.9, 1.0]
const SHAFT_STEP: float = 9.0

static var _nest_mesh: ArrayMesh
static var _stone_mesh: ArrayMesh

var _scenery: RiverScenery
var _river: River
var _paint: ShaderMaterial
var _cliff: Color
## Bottom of every bed over the water, from below the surface to over the rim. The first
## bed is hard, then soft and hard take turns.
var _beds: PackedFloat32Array = PackedFloat32Array()
var _tufts: Array[Transform3D] = []
var _bushes: Array[Transform3D] = []
var _nests: Array[Transform3D] = []
var _stones: Array[Transform3D] = []


func steps(scenery: RiverScenery, river: River) -> Array[Callable]:
	_scenery = scenery
	_river = river
	_cliff = scenery.palette[5]
	_paint = MeshKit.solid().duplicate()
	_paint.set_shader_parameter("grain", 1.0)
	var bare: Color = Color(scenery.palette[2].lightened(0.05), 0.55)
	_paint.set_shader_parameter("cover", RiverScenery.STONE_COVER.get(scenery.river_id(), bare))
	_beds = [-0.9]
	var bed: int = 0
	while _beds[bed] < 9.5:
		var span: Vector2 = HARD if bed % 2 == 0 else SOFT
		var pick: float = RiverScenery.hash_of(bed * 17 + river.river_index * 5 + river.leg_index)
		_beds.append(_beds[bed] + lerpf(span.x, span.y, pick))
		bed += 1
	var list: Array[Callable] = []
	var y: float = -RiverScenery.LEAD_IN
	while y < river.length + RiverScenery.LEAD_OUT:
		if _is_walled(y):
			list.append(_build.bind(y))
		y += PART
	if not list.is_empty():
		list.append(_dress)
		if not Look.is_low():
			list.append(_light)
	return list


func _is_walled(from: float) -> bool:
	for step: int in 13:
		if RiverScenery.gorge(_river, from + PART * float(step) / 12.0) > 0.1:
			return true
	return false


## Distance from the water where the slope behind reaches a height.
static func reach(height: float, walls: float) -> float:
	for index: int in range(1, RiverScenery.BANK_OFFSETS.size()):
		var to: float = RiverScenery.BANK_OFFSETS[index]
		var top: float = RiverScenery.bank_profile(to, walls)
		if height <= top:
			var from: float = RiverScenery.BANK_OFFSETS[index - 1]
			var low: float = RiverScenery.bank_profile(from, walls)
			return lerpf(from, to, clampf(inverse_lerp(low, top, height), 0.0, 1.0))
	return RiverScenery.BANK_OFFSETS[RiverScenery.BANK_OFFSETS.size() - 1]


## Closest a wall may come at a height: the boat below and the camera above need room.
static func clearance(height: float) -> float:
	return lerpf(FOOT, 1.25, smoothstep(2.4, 4.6, height))


func _build(from: float) -> void:
	var tool: SurfaceTool = MeshKit.begin()
	for side: float in [-1.0, 1.0]:
		# Pillars: stretches of wall that stand out or back as a whole, with a crack between.
		var pillar: float = from
		while pillar < from + PART - 0.01:
			var dice: int = roundi(pillar * 10.0) * 31 + (0 if side < 0.0 else 7001)
			var wide: float = 3.4 + 5.2 * RiverScenery.hash_of(dice)
			if from + PART - pillar - wide < 2.8:
				wide = from + PART - pillar
			_pillar(tool, side, pillar, wide, dice)
			pillar += wide
	var mesh: ArrayMesh = MeshKit.commit(tool)
	if mesh.get_surface_count() > 0:
		var node: MeshInstance3D = MeshInstance3D.new()
		node.mesh = mesh
		node.material_override = _paint
		add_child(node)


func _pillar(tool: SurfaceTool, side: float, from: float, wide: float, dice: int) -> void:
	# x: how far it stands out, y: how much lower it ends, z: how much darker it is.
	var shape: Vector3 = Vector3(
		RiverScenery.hash_of(dice + 1) * 1.15 - 0.15,
		maxf(RiverScenery.hash_of(dice + 2) * 3.4 - 1.5, 0.0),
		RiverScenery.hash_of(dice + 3) * 0.16
	)
	for bed: int in _beds.size() - 1:
		var y: float = from
		var block: int = 0
		while y < from + wide - 0.01:
			var own: int = dice + bed * 613 + block * 101
			var length: float = 1.5 + 3.4 * RiverScenery.hash_of(own)
			if from + wide - y - length < 1.3:
				length = from + wide - y
			_block(tool, side, bed, Vector2(y, length), shape, own)
			y += length
			block += 1


## One block of a bed, nothing where the wall is not that high. span: where it begins and
## how long it is.
func _block(
	tool: SurfaceTool, side: float, bed: int, span: Vector2, shape: Vector3, dice: int
) -> void:
	var y: float = span.x
	var length: float = span.y
	var walls: float = RiverScenery.gorge(_river, y + length * 0.5)
	var rim: float = RiverScenery.bank_profile(7.5, walls) - shape.y * walls
	var low: float = _beds[bed]
	if rim < LEAST or low > rim - 0.35 or walls < 0.08:
		return
	var hard: bool = bed % 2 == 0
	var h1: float = RiverScenery.hash_of(dice + 3)
	var h2: float = RiverScenery.hash_of(dice + 7)
	var high: float = minf(_beds[bed + 1] + (0.3 * h1 if hard else 0.0), rim + 0.1)
	var out: float = reach(low, walls) - (0.15 + 0.6 * h1 if hard else -0.05)
	out = maxf(out - shape.x * smoothstep(0.3, 2.0, low), clearance(high))
	var under: float = (0.12 + 0.38 * h2) if hard and bed > 0 else 0.0
	var back: float = maxf(reach(high, walls) + 1.0, out + 0.9)
	var tall: float = high - low
	# Points of the section: distance from the water and height.
	var section: PackedVector2Array = [
		Vector2(out + under + 0.25, low - 0.04),
		Vector2(out + under, low),
		Vector2(out + 0.02, low + tall * (0.14 + 0.1 * h2)),
		Vector2(out + 0.1, high - minf(0.12, tall * 0.25)),
		Vector2(out + 0.26, high),
		Vector2(back, high + 0.04)
	]
	var grid: PackedVector3Array = PackedVector3Array()
	for step: int in ALONG.size():
		var at: float = y + length * ALONG[step]
		var ends: bool = step == 0 or step == ALONG.size() - 1
		var inset: float = 0.3 if ends else 0.22 * RiverScenery.hash_of(dice + 11 + step)
		# The beds run up and down a little along the river.
		var dip: float = 0.35 * sin(at * 0.09 + side) * smoothstep(0.6, 2.5, low)
		var water: float = RiverScenery.surface_height(_river, at)
		var edge: float = _river.center_at(at) + side * _river.half_width_at(at)
		for row: int in section.size():
			var point: Vector2 = section[row]
			var away: float = point.x + (inset if row < section.size() - 1 else 0.0)
			grid.append(Vector3(edge + side * away, water + point.y + dip, -at))
	var tone: Color = _tone(bed, hard, dice).darkened(shape.z)
	_weave(tool, grid, section.size(), side, tone, low < 0.0)
	if hard and high > 0.9:
		_settle(side, y, length, Vector2(out + 0.3, back - 0.8), high, dice)


func _tone(bed: int, hard: bool, dice: int) -> Color:
	var tone: Color = _cliff
	if hard:
		# Pale, plain and rusty beds take turns up the wall.
		var kind: int = (bed / 2 + _river.leg_index) % 3
		if kind == 0:
			tone = tone.lerp(Color("ecd2ac"), 0.38)
		elif kind == 1:
			tone = tone.lerp(Color("8c4a34"), 0.3 if _scenery.river_id() != "thunder" else 0.1)
	else:
		tone = tone.darkened(0.34).lerp(Color("6b3a34"), 0.2)
	return tone.darkened(0.14 * RiverScenery.hash_of(dice + 5))


## Joins the points of a block with rounded edges. rows: points per section.
func _weave(
	tool: SurfaceTool, grid: PackedVector3Array, rows: int, side: float, tone: Color, wet: bool
) -> void:
	var columns: int = grid.size() / rows
	for column: int in columns - 1:
		for row: int in rows - 1:
			# Between the round and the flat of the face: rock, not a cushion.
			var a: Vector3 = grid[column * rows + row]
			var face: Vector3 = (grid[(column + 1) * rows + row] - a).cross(
				grid[column * rows + row + 1] - a
			)
			face = face.normalized() * side
			var order: PackedInt32Array = [0, 1, 2, 0, 2, 3]
			if side > 0.0:
				order = [0, 2, 1, 0, 3, 2]
			for corner: int in order:
				var over: int = column + (1 if corner == 1 or corner == 2 else 0)
				var up: int = row + (1 if corner >= 2 else 0)
				var left: int = maxi(over - 1, 0) * rows
				var right: int = mini(over + 1, columns - 1) * rows
				var along: Vector3 = grid[right + up] - grid[left + up]
				var rise: Vector3 = (
					grid[over * rows + mini(up + 1, rows - 1)] - grid[over * rows + maxi(up - 1, 0)]
				)
				var normal: Vector3 = along.cross(rise).normalized() * side
				normal = normal.lerp(face, 0.6).normalized()
				var shade: float = 0.42 if up == 0 else (0.72 if up == 1 else 1.0)
				if wet and up <= 2:
					shade *= 0.6
				tool.set_color(Color(tone * shade, 1.0))
				tool.set_normal(normal)
				tool.add_vertex(grid[over * rows + up])


## What stands on a ledge. deep: from the front edge to the next bed.
func _settle(side: float, y: float, length: float, deep: Vector2, high: float, dice: int) -> void:
	var snowy: bool = _scenery.river_id() == "floes"
	for spot: int in 3:
		var roll: float = RiverScenery.hash_of(dice + 23 + spot * 13)
		var pick: float = RiverScenery.hash_of(dice + 29 + spot * 17)
		var at: float = y + length * (0.2 + 0.3 * float(spot))
		var away: float = lerpf(deep.x, maxf(deep.y, deep.x + 0.1), pick * 0.6)
		var lift: float = 0.35 * sin(at * 0.09 + side) * smoothstep(0.6, 2.5, high)
		var place: Vector3 = RiverScenery.to_world(
			_river,
			Vector2(_river.center_at(at) + side * (_river.half_width_at(at) + away), at),
			high + lift
		)
		var turn: Basis = Basis(Vector3.UP, pick * TAU)
		if roll < (0.12 if snowy else 0.46):
			_tufts.append(Transform3D(turn.scaled(Vector3.ONE * (0.8 + pick * 0.7)), place))
		elif roll < 0.58 and high > 2.0 and not snowy:
			_bushes.append(Transform3D(turn.scaled(Vector3.ONE * (0.45 + pick * 0.4)), place))
		elif roll > 0.965 and high > 2.5:
			_nests.append(Transform3D(turn, place))
	if high < 2.4 and RiverScenery.hash_of(dice + 61) < 0.4:
		# A fan of fallen stones leans on the foot of the wall.
		for stone: int in 4:
			var size: float = 0.16 + 0.5 * pow(RiverScenery.hash_of(dice + 67 + stone), 2.0)
			var at: float = y + length * 0.25 * float(stone)
			var away: float = -0.15 + 0.5 * RiverScenery.hash_of(dice + 71 + stone)
			var tilt: float = float((dice + stone * 37) % 100)
			_stones.append(
				Transform3D(
					Basis.from_euler(Vector3(0.5 * sin(tilt), tilt, 0.45 * cos(tilt * 1.7))).scaled(
						Vector3.ONE * size
					),
					RiverScenery.to_world(
						_river,
						Vector2(
							_river.center_at(at) + side * (_river.half_width_at(at) + away), at
						),
						0.35 - size * 0.6
					)
				)
			)


func _dress() -> void:
	var colors: PackedColorArray = _scenery.palette
	var leaves: ShaderMaterial = LeafKit.material(0.35 if _scenery.river_id() == "floes" else 0.0)
	_crowd(LeafKit.mesh(LeafKit.Plant.GRASS), _tufts, leaves, colors[3].lerp(colors[4], 0.3))
	_crowd(LeafKit.mesh(LeafKit.Plant.BUSH), _bushes, leaves, colors[6].lerp(colors[4], 0.3))
	if _nest_mesh == null:
		_nest_mesh = _nest()
		var tool: SurfaceTool = MeshKit.begin()
		MeshKit.box(tool, Vector3.ZERO, Vector3(1.7, 1.1, 1.3), Color.WHITE)
		_stone_mesh = MeshKit.commit(tool)
	_crowd(_nest_mesh, _nests, MeshKit.solid(), Color.WHITE)
	_crowd(_stone_mesh, _stones, _paint, _cliff.lightened(0.08))


func _crowd(mesh: Mesh, places: Array[Transform3D], paint: Material, tint: Color) -> void:
	if places.is_empty():
		return
	var crowd: MultiMesh = MultiMesh.new()
	crowd.transform_format = MultiMesh.TRANSFORM_3D
	crowd.use_colors = true
	crowd.mesh = mesh
	crowd.instance_count = places.size()
	for index: int in places.size():
		crowd.set_instance_transform(index, places[index])
		crowd.set_instance_color(
			index, tint.darkened(0.25 * RiverScenery.hash_of(index * 7 + places.size()))
		)
	var node: MultiMeshInstance3D = MultiMeshInstance3D.new()
	node.multimesh = crowd
	node.material_override = paint
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)


## Two gulls who live on a ledge.
static func _nest() -> ArrayMesh:
	var tool: SurfaceTool = MeshKit.begin()
	MeshKit.prism(tool, Vector3(0.0, -0.05, 0.0), 0.3, 0.38, 0.2, 9, Color("7a5a3c"))
	for bird: float in [-1.0, 1.0]:
		var at: Vector3 = Vector3(bird * 0.14, 0.24, bird * 0.06)
		var white: Color = Color("f4f2ea")
		MeshKit.blob(tool, at, Vector3(0.13, 0.13, 0.2), white, Basis(), 8, 6)
		MeshKit.blob(
			tool, at + Vector3(0.0, 0.17, -0.13), Vector3(0.09, 0.09, 0.09), white, Basis(), 8, 6
		)
		MeshKit.blob(
			tool,
			at + Vector3(0.0, 0.15, -0.24),
			Vector3(0.03, 0.03, 0.07),
			Color("f0a030"),
			Basis(),
			6,
			4
		)
		MeshKit.blob(
			tool,
			at + Vector3(0.0, 0.06, 0.1),
			Vector3(0.12, 0.08, 0.17),
			Color("9aa6b2"),
			Basis(),
			7,
			5
		)
	return MeshKit.commit(tool)


## Beams that come in over the rim on the side of the sun and end on the water.
func _light() -> void:
	var light: Dictionary = RiverAir.LIGHTS[_river.river_index]
	var yaw: float = light["yaw"]
	var sun: float = signf(yaw)
	var power: float = light["power"]
	var tool: SurfaceTool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var any: bool = false
	var y: float = 0.0
	var index: int = 0
	while y < _river.length:
		index += 1
		y += SHAFT_STEP * (0.6 + 0.8 * RiverScenery.hash_of(index * 3))
		if RiverScenery.gorge(_river, y) < 0.75:
			continue
		any = true
		var half: float = _river.half_width_at(y)
		var wide: float = 1.6 + 2.6 * RiverScenery.hash_of(index * 5)
		var foot: float = (
			_river.center_at(y) - sun * half * (RiverScenery.hash_of(index * 7) - 0.35)
		)
		var water: float = RiverScenery.surface_height(_river, y)
		var top: Vector3 = Vector3(foot + sun * 7.5, water + 12.0, -y + 1.5)
		var low: Vector3 = Vector3(foot, water - 0.2, -y)
		var corners: PackedVector3Array = [
			top, top + Vector3(sun * wide, 0.0, 0.0), low + Vector3(sun * wide * 1.3, 0.0, 0.0), low
		]
		var marks: PackedVector2Array = [
			Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(1.0, 1.0), Vector2(0.0, 1.0)
		]
		for corner: int in [0, 1, 2, 0, 2, 3]:
			tool.set_uv(marks[corner])
			tool.set_uv2(Vector2(RiverScenery.hash_of(index * 11), 0.0))
			tool.add_vertex(corners[corner])
	if not any:
		return
	var paint: ShaderMaterial = ShaderMaterial.new()
	paint.shader = SHAFT
	paint.render_priority = 6
	paint.set_shader_parameter("foam_map", Look.FOAM)
	paint.set_shader_parameter("strength", 0.16 * power)
	paint.set_shader_parameter("motion", 0.0 if Juice.reduced_motion else 1.0)
	var node: MeshInstance3D = MeshInstance3D.new()
	node.name = "Shafts"
	node.mesh = tool.commit()
	node.material_override = paint
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
