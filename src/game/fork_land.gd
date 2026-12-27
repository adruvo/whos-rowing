class_name ForkLand
extends Node3D
## Everything that stands still around the islands of a leg: the island itself with its trees, the
## houses of the village, the mill, the ribs of the cave, the camp of the smugglers and the piers.
## What moves is in ForkView.

## Meters between two rows of an island.
const ROW: float = 1.5
## Distance from the water's edge and height of the shore, the middle rises to CROWN.
const SHORE: Array[Vector2] = [
	Vector2(-2.2, -1.9), Vector2(-0.7, -0.55), Vector2(0.15, 0.1), Vector2(0.8, 0.5)
]
const CROWN: float = 1.35
const TREE_STEP: float = 5.5
## No tree hides the signpost.
const TIP_VIEW: float = 13.0
const RIB_STEP: float = 9.5
## The rock along both sides of the cave: from one boulder to the next, and behind the water.
const WALL_STEP: float = 3.1
const WALL_OUT: float = 1.7
const ROOFS: PackedColorArray = [Color("b8492f"), Color("8c5a3a"), Color("4f7f96")]
const WALLS: PackedColorArray = [Color("ead3a4"), Color("dfe4d8"), Color("e6b98c")]
## Trees keep this far from a pier or a house along the river, and from the water (m).
const ROOM: float = 11.0
const ROOM_OUT: float = 17.0

var _scenery: RiverScenery
var _river: River
var _snowy: bool = false


func steps(scenery: RiverScenery, river: River) -> Array[Callable]:
	_scenery = scenery
	_river = river
	_snowy = scenery.river_id() == "floes"
	var list: Array[Callable] = []
	for fork: RiverFork in river.forks:
		list.append(_island.bind(fork))
		list.append(_trees.bind(fork))
		for side: int in [-1, 1]:
			match fork.arm(side):
				RiverFork.Arm.VILLAGE:
					for house: int in 4:
						list.append(_house.bind(fork, side, house))
				RiverFork.Arm.MILL:
					list.append(_mill.bind(fork, side))
				RiverFork.Arm.CAVE:
					list.append(_cave.bind(fork, side))
				RiverFork.Arm.CREEK:
					list.append(_camp.bind(fork, side))
	for index: int in river.piers.size():
		list.append(_pier.bind(index))
	return list


## True where something of this stands on a bank, so no tree grows into it or hides it.
static func is_built_on(river: River, side: float, offset: float, y: float) -> bool:
	if offset > ROOM_OUT:
		return false
	for pier: Vector4 in river.piers:
		if signf(pier.z) == side and y > pier.y - ROOM * 1.6 and y < pier.y + 4.0:
			return true
	for fork: RiverFork in river.forks:
		if not fork.holds(y):
			continue
		match fork.arm(-1 if side < 0.0 else 1):
			RiverFork.Arm.VILLAGE, RiverFork.Arm.CREEK, RiverFork.Arm.CAVE:
				return true
			RiverFork.Arm.MILL:
				return absf(y - fork.gate_y()) < ROOM * 1.5
	return false


## Left and right edge of the island at a place.
func _land(fork: RiverFork, y: float) -> Vector2:
	var middle: float = _river.center_at(y)
	var half: float = _river.half_width_at(y)
	return fork.island(middle - half, middle + half)


func _island(fork: RiverFork) -> void:
	var rows: int = ceili((fork.end - fork.start) / ROW)
	var wide: int = SHORE.size() * 2 + 1
	var points: PackedVector3Array = PackedVector3Array()
	var out: PackedVector2Array = PackedVector2Array()
	var over: PackedVector2Array = PackedVector2Array()
	for row: int in rows + 1:
		var y: float = lerpf(fork.start, fork.end, float(row) / float(rows))
		var land: Vector2 = _land(fork, y)
		var middle: float = (land.x + land.y) * 0.5
		var half: float = maxf((land.y - land.x) * 0.5, 0.0)
		# Both ends run out under the water.
		var ends: float = smoothstep(0.0, 5.0, minf(y - fork.start, fork.end - y))
		var water: float = RiverScenery.surface_height(_river, y)
		for column: int in wide:
			var side: float = -1.0 if column < SHORE.size() else 1.0
			var x: float = middle
			var offset: float = half
			var lift: float = CROWN + 0.3 * sin(y * 0.6)
			if column != SHORE.size():
				var place: int = column if side < 0.0 else wide - 1 - column
				offset = minf(SHORE[place].x, half)
				lift = SHORE[place].y
				x = middle + side * (half - offset)
			lift = minf(lift, CROWN) if lift < 0.0 else lift * lerpf(0.35, 1.0, ends)
			points.append(Vector3(x, water + lift, -y))
			out.append(Vector2(offset, y))
			over.append(Vector2(lift, 0.0))
	add_child(_sheet(points, out, over, wide, rows))


## A mesh of rows with the paint of the land.
func _sheet(
	points: PackedVector3Array,
	out: PackedVector2Array,
	over: PackedVector2Array,
	wide: int,
	rows: int
) -> MeshInstance3D:
	var normals: PackedVector3Array = PackedVector3Array()
	var indices: PackedInt32Array = PackedInt32Array()
	for row: int in rows + 1:
		for column: int in wide:
			var at: int = row * wide + column
			var across: Vector3 = (
				points[row * wide + mini(column + 1, wide - 1)]
				- points[row * wide + maxi(column - 1, 0)]
			)
			var along: Vector3 = (
				points[mini(row + 1, rows) * wide + column]
				- points[maxi(row - 1, 0) * wide + column]
			)
			normals.append(across.cross(along).normalized())
			if row < rows and column < wide - 1:
				indices.append_array([at, at + wide, at + 1, at + 1, at + wide, at + wide + 1])
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = out
	arrays[Mesh.ARRAY_TEX_UV2] = over
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var node: MeshInstance3D = MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = _scenery.land.paint()
	return node


func _trees(fork: RiverFork) -> void:
	var places: Array[Transform3D] = []
	var plant: LeafKit.Plant = LeafKit.Plant.OAK
	match _scenery.river_id():
		"thunder", "floes":
			plant = LeafKit.Plant.PINE
		"murmur":
			plant = LeafKit.Plant.WILLOW
	var y: float = fork.start + TIP_VIEW
	var number: int = roundi(fork.start)
	while y < fork.end - 7.0:
		number += 1
		var land: Vector2 = _land(fork, y)
		var dice: float = RiverScenery.hash_of(number * 13)
		var room: float = maxf((land.y - land.x) * 0.5 - 2.2, 0.0)
		var x: float = (land.x + land.y) * 0.5 + (dice * 2.0 - 1.0) * room
		var cave: int = fork.side_of(RiverFork.Arm.CAVE)
		if cave != 0:
			# Nothing grows in the rock.
			x = (land.x + land.y) * 0.5 - float(cave) * room * lerpf(0.35, 1.0, dice)
		var size: float = 0.62 + 0.4 * RiverScenery.hash_of(number * 29)
		var basis: Basis = Basis(Vector3.UP, dice * TAU).scaled(Vector3.ONE * size)
		var lift: float = RiverScenery.surface_height(_river, y) + CROWN * 0.7
		places.append(Transform3D(basis, Vector3(x, lift, -y)))
		y += TREE_STEP * lerpf(0.7, 1.3, RiverScenery.hash_of(number * 7))
	var crowd: MultiMesh = MultiMesh.new()
	crowd.transform_format = MultiMesh.TRANSFORM_3D
	crowd.use_colors = true
	crowd.mesh = LeafKit.mesh(plant)
	crowd.instance_count = places.size()
	for index: int in places.size():
		crowd.set_instance_transform(index, places[index])
		crowd.set_instance_color(index, _scenery.palette[6 + index % 2])
	var node: MultiMeshInstance3D = MultiMeshInstance3D.new()
	node.multimesh = crowd
	node.material_override = LeafKit.material(1.0 if _snowy else 0.0)
	add_child(node)


## A spot on the outer bank of an arm that looks at the water along its +X.
func spot(side: int, offset: float, y: float) -> Transform3D:
	var x: float = _river.center_at(y) + float(side) * (_river.half_width_at(y) + offset)
	return Transform3D(
		Basis(Vector3.UP, PI if side > 0 else 0.0),
		Vector3(x, _scenery.ground(float(side), offset, y) - 0.1, -y)
	)


func _put(tool: SurfaceTool, at: Transform3D, sight: float = 190.0) -> MeshInstance3D:
	var node: MeshInstance3D = MeshKit.instance(tool)
	node.transform = at
	node.visibility_range_end = sight
	add_child(node)
	return node


func _house(fork: RiverFork, side: int, number: int) -> void:
	var y: float = fork.start + 14.0 + 25.0 * float(number)
	if absf(y - fork.pier_y()) < 6.0:
		y += 9.0
	var tool: SurfaceTool = MeshKit.begin()
	var tone: int = (number + roundi(fork.start)) % ROOFS.size()
	RiverProps.house(tool, Vector3.ZERO, 0.0, WALLS[tone], ROOFS[tone], _snowy, 1.0)
	_put(tool, spot(side, 5.4 + 2.0 * float(number % 2), minf(y, fork.end - 6.0)))


func _mill(fork: RiverFork, side: int) -> void:
	var y: float = fork.gate_y()
	var tool: SurfaceTool = MeshKit.begin()
	ForkKit.mill(tool, _snowy)
	var at: Transform3D = spot(side, 4.6, y + 2.6)
	at.origin.y = RiverScenery.surface_height(_river, y)
	_put(tool, at)
	var frame: SurfaceTool = MeshKit.begin()
	var half: float = RiverFork.HALF[RiverFork.Arm.MILL]
	ForkKit.gate_frame(frame, half)
	var edges: Vector2 = _river.edges_at(Vector2(at.origin.x, y))
	var water: float = RiverScenery.surface_height(_river, y)
	_put(frame, Transform3D(Basis(), Vector3((edges.x + edges.y) * 0.5, water, -y)))


func _cave(fork: RiverFork, side: int) -> void:
	var tool: SurfaceTool = MeshKit.begin()
	var y: float = fork.start + 9.0
	var number: int = 0
	var half: float = RiverFork.HALF[RiverFork.Arm.CAVE]
	var stone: Color = _scenery.palette[5].darkened(0.35)
	while y < fork.end - 4.0:
		var bank: float = _river.center_at(y) + float(side) * _river.half_width_at(y)
		var piece: SurfaceTool = MeshKit.begin()
		ForkKit.rib(piece, half, number + roundi(fork.start), stone)
		var at: Vector3 = Vector3(
			bank - float(side) * half, RiverScenery.surface_height(_river, y), -y
		)
		tool.append_from(piece.commit(), 0, Transform3D(Basis(), at))
		number += 1
		y += RIB_STEP
	_put(tool, Transform3D.IDENTITY, 0.0)
	_walls(fork, side, stone)


## Boulders shoulder to shoulder on both banks, so no meadow shines into the dark.
func _walls(fork: RiverFork, side: int, stone: Color) -> void:
	var tool: SurfaceTool = MeshKit.begin()
	var y: float = fork.start + 8.0
	var number: int = roundi(fork.start)
	while y < fork.end - 3.0:
		var bank: float = _river.center_at(y) + float(side) * _river.half_width_at(y)
		var land: Vector2 = _land(fork, y)
		var water: float = RiverScenery.surface_height(_river, y)
		var shore: float = land.y if side > 0 else land.x
		for way: float in [float(side), -float(side)]:
			number += 1
			var dice: float = RiverScenery.hash_of(number * 17)
			var x: float = (bank if way == float(side) else shore) + way * (WALL_OUT + dice * 0.5)
			MeshKit.blob(
				tool,
				Vector3(x, water + 0.9 + dice * 0.5, -y),
				Vector3(1.9 + dice * 0.4, 2.1 + dice * 1.3, 2.1),
				stone.lightened(0.08 * RiverScenery.hash_of(number * 5)),
				Basis(Vector3.UP, dice * TAU),
				8,
				6
			)
		y += WALL_STEP
	_put(tool, Transform3D.IDENTITY, 0.0)


func _camp(fork: RiverFork, side: int) -> void:
	var middle: float = lerpf(fork.start, fork.end, 0.55)
	var tent: SurfaceTool = MeshKit.begin()
	ForkKit.hideout(tent)
	_put(tent, spot(side, 5.0, middle))
	for share: float in [0.06, 0.3, 0.8]:
		var y: float = lerpf(fork.start, fork.end, share)
		var tool: SurfaceTool = MeshKit.begin()
		ForkKit.spy(tool)
		var at: Transform3D = spot(side, -0.6, y)
		at.basis = Basis()
		at.origin.y = RiverScenery.surface_height(_river, y)
		_put(tool, at)


func _pier(index: int) -> void:
	var pier: Vector4 = _river.piers[index]
	var tool: SurfaceTool = MeshKit.begin()
	ForkKit.pier(tool, roundi(pier.w), _snowy)
	var at: Vector3 = RiverScenery.to_world(_river, Vector2(pier.x, pier.y))
	var turn: Basis = Basis(Vector3.UP, PI if pier.z < 0.0 else 0.0)
	_put(tool, Transform3D(turn, at)).add_to_group(Veil.KEEP)
