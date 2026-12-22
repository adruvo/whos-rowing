class_name RiverWoods
extends Node3D
## The trees of a river in three layers: loose trees and bushes near the water, a closed
## forest behind them and simple crowns on the hills. Every river mixes its own kinds. The
## plants themselves are built in LeafKit.

const CHUNK: float = 64.0
## The near trees stand in shorter pieces, so what is behind the camera or far off is told
## apart better.
## Meters behind a fog bank where a tree still shows through it.
const FOG_AHEAD: float = 45.0
const NEAR_CHUNK: float = 32.0
## Beyond this distance to the middle of their piece they are drawn from their light meshes.
const CLOSE: float = 52.0
const CLOSE_LOW: float = 44.0
## Where the near trees and the simple far ones stand, meters from the edge.
const NEAR: Vector2 = Vector2(4.8, 34.0)
const FAR: Vector2 = Vector2(30.0, 128.0)
## Part of the round of dice per kind and river; what is missing is not there.
const MIX: Dictionary[String, Dictionary] = {
	"mellow":
	{
		LeafKit.Plant.OAK: 0.46,
		LeafKit.Plant.BIRCH: 0.2,
		LeafKit.Plant.PINE: 0.2,
		LeafKit.Plant.POPLAR: 0.14
	},
	"murmur": {LeafKit.Plant.WILLOW: 0.82, LeafKit.Plant.DEAD: 0.18},
	"gravel":
	{
		LeafKit.Plant.POPLAR: 0.34,
		LeafKit.Plant.OAK: 0.4,
		LeafKit.Plant.PINE: 0.12,
		LeafKit.Plant.DEAD: 0.14
	},
	"thunder": {LeafKit.Plant.PINE: 0.78, LeafKit.Plant.BIRCH: 0.14, LeafKit.Plant.OAK: 0.08},
	"floes": {LeafKit.Plant.PINE: 0.88, LeafKit.Plant.DEAD: 0.12},
	"whirls": {LeafKit.Plant.OAK: 0.52, LeafKit.Plant.BIRCH: 0.3, LeafKit.Plant.PINE: 0.18},
}
## Meters of river per pair of near and of far trees.
const NEAR_STEP: float = 2.2
const FAR_STEP: float = 1.15
## Trees are not drawn beyond this distance to the middle of their piece.
const SIGHT: float = 230.0

## Outlines of the trees for the fog of the marsh, not drawn here.
var trees: MultiMesh
## Round leafy trees, on rivers with a meadow.
var broadleaf: MultiMesh

var _scenery: RiverScenery
var _river: River
var _paint: ShaderMaterial
var _mix: Dictionary = {}
var _outlines: Array[Transform3D] = []


func steps(scenery: RiverScenery, river: River) -> Array[Callable]:
	_scenery = scenery
	_river = river
	_paint = LeafKit.material(1.0 if scenery.river_id() == "floes" else 0.0)
	_mix = MIX.get(scenery.river_id(), {})
	_outlines.clear()
	trees = null
	broadleaf = null
	var list: Array[Callable] = []
	for kind: int in _mix:
		list.append(LeafKit.mesh.bind(kind))
		list.append(LeafKit.mesh.bind(kind, true))
	var y: float = -RiverScenery.LEAD_IN
	while y < river.length + RiverScenery.LEAD_OUT:
		for half: int in 2:
			list.append(_plant_near.bind(y + NEAR_CHUNK * float(half)))
		list.append(_plant_far.bind(y))
		y += CHUNK
	list.append(_outline)
	return list


func _plant_near(from: float) -> void:
	var places: Dictionary[int, Array] = {}
	var colors: Dictionary[int, PackedColorArray] = {}
	var first: int = roundi((from + RiverScenery.LEAD_IN) / NEAR_STEP)
	var y: float = -RiverScenery.LEAD_IN + float(first) * NEAR_STEP
	var row: int = first
	var end: float = minf(from + NEAR_CHUNK, _river.length + RiverScenery.LEAD_OUT)
	while y < end:
		for side: float in [-1.0, 1.0]:
			var index: int = row * 2 + (1 if side > 0.0 else 0)
			var offset: float = lerpf(NEAR.x, NEAR.y, pow(RiverScenery.hash_of(index * 17), 1.3))
			var kind: int = _pick(RiverScenery.hash_of(index * 61 + 7))
			var along: float = y + (RiverScenery.hash_of(index * 71) - 0.5) * NEAR_STEP
			if not _is_free(side, offset, along):
				continue
			var size: float = 0.95 + RiverScenery.hash_of(index * 29 + 5) * 0.75
			# Small ones at the water, so nothing hangs in front of the camera.
			size *= lerpf(0.78, 1.45, smoothstep(5.0, 20.0, offset))
			var at: Transform3D = _place(side, offset, along, size, index)
			if not places.has(kind):
				places[kind] = []
				colors[kind] = PackedColorArray()
			places[kind].append(at)
			colors[kind].append(_leaf_color(index))
			_outlines.append(at)
		row += 1
		y += NEAR_STEP
	for kind: int in places:
		var crowd: MultiMesh = _crowd(kind, places[kind], colors[kind], true)
		if kind == LeafKit.Plant.OAK and broadleaf == null:
			broadleaf = crowd


func _plant_far(from: float) -> void:
	var places: Dictionary[int, Array] = {LeafKit.Plant.FAR_PINE: [], LeafKit.Plant.FAR_OAK: []}
	var colors: Dictionary[int, PackedColorArray] = {
		LeafKit.Plant.FAR_PINE: PackedColorArray(), LeafKit.Plant.FAR_OAK: PackedColorArray()
	}
	var steep: float = _mix.get(LeafKit.Plant.PINE, 0.0)
	var first: int = roundi((from + RiverScenery.LEAD_IN) / FAR_STEP)
	var row: int = first
	var y: float = -RiverScenery.LEAD_IN + float(first) * FAR_STEP
	while y < minf(from + CHUNK, _river.length + RiverScenery.LEAD_OUT):
		for side: float in [-1.0, 1.0]:
			var index: int = row * 2 + (1 if side > 0.0 else 0) + 5000
			if Look.is_low() and index % 2 == 0:
				continue
			var offset: float = lerpf(FAR.x, FAR.y, pow(RiverScenery.hash_of(index * 17), 1.15))
			var kind: int = LeafKit.Plant.FAR_OAK
			if RiverScenery.hash_of(index * 61 + 7) < steep:
				kind = LeafKit.Plant.FAR_PINE
			var size: float = 1.5 + RiverScenery.hash_of(index * 29 + 5) * 1.5
			places[kind].append(_place(side, offset, y, size, index))
			colors[kind].append(_leaf_color(index).darkened(0.12))
		row += 1
		y += FAR_STEP
	for kind: int in places:
		if not places[kind].is_empty():
			_crowd(kind, places[kind], colors[kind], false)


func _pick(dice: float) -> int:
	var sum: float = 0.0
	var last: int = LeafKit.Plant.PINE
	for kind: int in _mix:
		var share: float = _mix[kind]
		sum += share
		last = kind
		if dice < sum:
			return kind
	return last


func _leaf_color(index: int) -> Color:
	var palette: PackedColorArray = _scenery.palette
	var other: float = 0.5 if _scenery.river_id() in ["gravel", "whirls"] else 0.16
	var leaf: Color = palette[6]
	if RiverScenery.hash_of(index * 41) < other:
		leaf = palette[7]
	leaf = leaf.lerp(palette[4], RiverScenery.hash_of(index * 43) * 0.35)
	return leaf.darkened(RiverScenery.hash_of(index * 53) * 0.2)


func _place(side: float, offset: float, y: float, size: float, index: int) -> Transform3D:
	var x: float = _river.center_at(y) + side * (_river.half_width_at(y) + offset)
	var foot: float = _scenery.ground(side, offset, y) - 0.15
	var tall: float = size * (0.9 + RiverScenery.hash_of(index * 3) * 0.35)
	var turn: Basis = Basis(Vector3.UP, RiverScenery.hash_of(index) * TAU)
	return Transform3D(turn.scaled(Vector3(size, tall, size)), Vector3(x, foot, -y))


## Clear of gorge walls, docks, landmarks and the falls where the camera swings past.
func _is_free(side: float, offset: float, y: float) -> bool:
	# In a gorge they stand behind the rim, on the slopes of a valley half way up.
	var rim: float = 7.0 if RiverScenery.softness(_river) > 0.5 else 9.5
	if RiverScenery.gorge(_river, y) > 0.3 and offset < rim:
		return false
	if side < 0.0 and offset < 13.0:
		var delivery: float = _river.finish_y() + FinishLine.DELIVERY_AHEAD
		if absf(y - River.DOCK_Y) < 9.0 or absf(y - delivery) < 8.0:
			return false
	if offset < RiverScenery.FALL_CLEARING:
		for fall_y: float in _river.falls:
			if y > fall_y - 14.0 and y < fall_y + 18.0:
				return false
	if ActPlan.is_stage(_river, side, offset, y):
		return false
	return not BankLife.is_built_on(_river, side, offset, y)


## Trees of a kind. Near ones change to their light mesh at a distance.
func _crowd(kind: int, places: Array, colors: PackedColorArray, near: bool) -> MultiMesh:
	var crowd: MultiMesh = _fill(LeafKit.mesh(kind), places, colors)
	var node: MultiMeshInstance3D = _show(crowd, "Near" if near else "Far")
	if not near:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		return crowd
	var close: float = CLOSE_LOW if Look.is_low() else CLOSE
	node.visibility_range_end = close
	var light: MultiMeshInstance3D = _show(_fill(LeafKit.mesh(kind, true), places, colors), "Mid")
	light.visibility_range_begin = close
	light.visibility_range_end = SIGHT
	if Look.is_low():
		# The light mesh throws the shadow: from the boat nobody can tell.
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var shade: MultiMeshInstance3D = _show(light.multimesh, "Shade")
		shade.visibility_range_end = close
		shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	return crowd


func _fill(mesh: Mesh, places: Array, colors: PackedColorArray) -> MultiMesh:
	var crowd: MultiMesh = MultiMesh.new()
	crowd.transform_format = MultiMesh.TRANSFORM_3D
	crowd.use_colors = true
	crowd.mesh = mesh
	crowd.instance_count = places.size()
	for at: int in places.size():
		var place: Transform3D = places[at]
		crowd.set_instance_transform(at, place)
		crowd.set_instance_color(at, colors[at])
	return crowd


func _show(crowd: MultiMesh, title: String) -> MultiMeshInstance3D:
	var node: MultiMeshInstance3D = MultiMeshInstance3D.new()
	node.multimesh = crowd
	node.name = title
	node.material_override = _paint
	add_child(node)
	return node


## The fog paints its trees as flat shapes: leaves on cards would be squares there.
func _outline() -> void:
	var near_fog: Array[Transform3D] = []
	for place: Transform3D in _outlines:
		for bank: Vector2 in _river.fogs:
			if -place.origin.z > bank.x - 30.0 and -place.origin.z < bank.y + FOG_AHEAD:
				near_fog.append(place)
				break
	var tool: SurfaceTool = MeshKit.begin()
	FenScenery.willow(tool)
	trees = FenScenery.crowd_of(tool.commit(), near_fog)
