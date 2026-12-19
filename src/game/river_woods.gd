class_name RiverWoods
extends Node3D
## The trees of a river: pines with a lighter fringe under every tier and roots, round leafy
## trees where there is a meadow (most of them in the autumn wood of Corkscrew Run), snow on
## the pines of Icebell Inlet, willows in the marsh. MultiMeshes placed from the river and
## standing on the real ground of RiverScenery.

var trees: MultiMesh
## Round leafy trees between the pines, on rivers with a meadow.
var broadleaf: MultiMesh

var _river: River


func build(scenery: RiverScenery, river: River) -> void:
	_river = river
	var palette: PackedColorArray = scenery.palette
	var tool: SurfaceTool = MeshKit.begin()
	if scenery.river_id() == "murmur":
		FenScenery.willow(tool)
	else:
		_pine(tool)
	var id: String = scenery.river_id()
	# Share of round leafy trees: none in the snow, most in the autumn wood of Corkscrew.
	var leafy: float = {"mellow": 0.35, "gravel": 0.55, "thunder": 0.12, "whirls": 0.6}.get(id, 0.0)
	var places: Array[Transform3D] = []
	var colors: PackedColorArray = PackedColorArray()
	var round_places: Array[Transform3D] = []
	var round_colors: PackedColorArray = PackedColorArray()
	var y: float = -RiverScenery.LEAD_IN
	var index: int = 0
	while y < _river.length + RiverScenery.LEAD_OUT:
		for side: float in [-1.0, 1.0]:
			index += 1
			var offset: float = 4.5 + pow(RiverScenery.hash_of(index * 17), 1.6) * 50.0
			if RiverScenery.gorge(_river, y) > 0.3 and offset < 13.0:
				continue
			if y > River.DOCK_Y - 9.0 and y < River.DOCK_Y + 9.0 and side < 0.0 and offset < 10.0:
				continue
			var delivery: float = _river.finish_y() + FinishLine.DELIVERY_AHEAD
			if absf(y - delivery) < 7.0 and side < 0.0 and offset < 11.0:
				continue
			if offset < RiverScenery.FALL_CLEARING and _is_near_fall(y):
				continue
			var x: float = _river.center_at(y) + side * (_river.half_width_at(y) + offset)
			var foot: float = scenery.ground(side, offset, y) - 0.2
			var size: float = 0.9 + RiverScenery.hash_of(index * 29 + 5) * 1.1
			var basis: Basis = Basis(Vector3.UP, RiverScenery.hash_of(index) * TAU).scaled(
				Vector3(size, size * (0.9 + RiverScenery.hash_of(index * 3) * 0.4), size)
			)
			var leaf: Color = palette[6] if RiverScenery.hash_of(index * 41) > 0.22 else palette[7]
			leaf = leaf.darkened(RiverScenery.hash_of(index * 53) * 0.18)
			if RiverScenery.hash_of(index * 61 + 7) < leafy:
				round_places.append(Transform3D(basis, Vector3(x, foot, -y)))
				round_colors.append(leaf.lightened(0.06))
			else:
				places.append(Transform3D(basis, Vector3(x, foot, -y)))
				colors.append(leaf)
		y += 2.6
	trees = _forest(MeshKit.commit(tool), places, colors)
	if not round_places.is_empty():
		var crown: SurfaceTool = MeshKit.begin()
		_leafy_tree(crown)
		broadleaf = _forest(MeshKit.commit(crown), round_places, round_colors)
	if id == "floes":
		# Snow on every tier of the pines, the same places as the trees.
		var snow: SurfaceTool = MeshKit.begin()
		_pine_snow(snow)
		var white: PackedColorArray = PackedColorArray()
		white.resize(places.size())
		white.fill(Color("f7fbff"))
		_forest(MeshKit.commit(snow), places, white)


func _forest(mesh: Mesh, places: Array[Transform3D], colors: PackedColorArray) -> MultiMesh:
	var crowd: MultiMesh = MultiMesh.new()
	crowd.transform_format = MultiMesh.TRANSFORM_3D
	crowd.use_colors = true
	crowd.mesh = mesh
	crowd.instance_count = places.size()
	for at: int in places.size():
		crowd.set_instance_transform(at, places[at])
		crowd.set_instance_color(at, colors[at])
	var node: MultiMeshInstance3D = MultiMeshInstance3D.new()
	node.multimesh = crowd
	add_child(node)
	return crowd


func _pine(tool: SurfaceTool) -> void:
	MeshKit.prism(tool, Vector3.ZERO, 0.22, 0.16, 1.2, 5, Color("7a5230"))
	# Roots that spread into the ground.
	for root: int in 3:
		var turn: float = TAU * float(root) / 3.0 + 0.4
		MeshKit.prism_along(
			tool,
			Vector3(0.0, 0.18, 0.0),
			Basis(Vector3.UP, turn) * Basis(Vector3.BACK, 1.9),
			Vector2(0.09, 0.03),
			0.5,
			Color("6a4626")
		)
	MeshKit.prism(tool, Vector3(0.0, 0.9, 0.0), 1.3, 0.0, 1.9, 6, Color.WHITE)
	# A lighter fringe under every tier: the light catches the tips of the needles.
	MeshKit.prism(tool, Vector3(0.0, 0.84, 0.0), 1.36, 1.26, 0.12, 6, Color.WHITE.darkened(0.2))
	MeshKit.prism(tool, Vector3(0.0, 1.9, 0.0), 1.0, 0.0, 1.7, 6, Color.WHITE.darkened(0.06), 0.5)
	MeshKit.prism(
		tool, Vector3(0.0, 1.84, 0.0), 1.05, 0.97, 0.1, 6, Color.WHITE.darkened(0.24), 0.5
	)
	MeshKit.prism(tool, Vector3(0.0, 2.9, 0.0), 0.65, 0.0, 1.3, 6, Color.WHITE, 1.0)


## Caps of snow on the upper half of every visible tier of _pine.
func _pine_snow(tool: SurfaceTool) -> void:
	var snow: Color = Color.WHITE
	MeshKit.prism(tool, Vector3(0.0, 1.42, 0.0), 0.98, 0.66, 0.48, 6, snow)
	MeshKit.prism(tool, Vector3(0.0, 2.42, 0.0), 0.74, 0.44, 0.48, 6, snow, 0.5)
	MeshKit.prism(tool, Vector3(0.0, 3.4, 0.0), 0.44, 0.0, 0.84, 6, snow, 1.0)


## A round crowned tree: a trunk with a fork and three lumps of leaves.
func _leafy_tree(tool: SurfaceTool) -> void:
	var bark: Color = Color("8a6040")
	MeshKit.prism(tool, Vector3.ZERO, 0.2, 0.13, 1.6, 6, bark)
	MeshKit.prism_along(
		tool, Vector3(0.0, 1.2, 0.0), Basis(Vector3.BACK, 0.6), Vector2(0.09, 0.05), 0.8, bark
	)
	MeshKit.blob(
		tool, Vector3(0.0, 2.35, 0.0), Vector3(1.15, 0.95, 1.1), Color.WHITE, Basis(), 9, 6
	)
	MeshKit.blob(
		tool,
		Vector3(-0.62, 1.95, 0.3),
		Vector3(0.7, 0.6, 0.7),
		Color.WHITE.darkened(0.08),
		Basis(),
		8,
		5
	)
	MeshKit.blob(
		tool,
		Vector3(0.55, 2.05, -0.35),
		Vector3(0.75, 0.62, 0.7),
		Color.WHITE.darkened(0.04),
		Basis(),
		8,
		5
	)
	MeshKit.blob(
		tool,
		Vector3(0.1, 3.05, 0.1),
		Vector3(0.62, 0.5, 0.6),
		Color.WHITE.lightened(0.0),
		Basis(),
		8,
		5
	)


## Where the waterfall camera swings past, trees would stand in the picture.
func _is_near_fall(y: float) -> bool:
	for fall_y: float in _river.falls:
		if y > fall_y - 14.0 and y < fall_y + 18.0:
			return true
	return false
