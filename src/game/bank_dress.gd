class_name BankDress
extends Node3D
## The small things along the water that make a bank read up close: pebbles at the edge,
## tufts of grass, flowers, bushes and boulders, and what only one river has (snow and ice
## slabs on Icebell Inlet, fallen leaves in the autumn wood of Corkscrew Run, scree in the
## gorge). Built in code from the river and the bank of RiverScenery. Instances are grouped
## in pieces of river, so only the pieces in front of the camera are drawn.

enum Kind { PEBBLE, TUFT, FLOWER, BUSH, BOULDER, LEAF, SNOW, SLAB, REED, FERN, LOG }

## Drawn from cards of leaves (LeafKit), the others are solid.
const PLANTS: Dictionary[int, LeafKit.Plant] = {
	Kind.TUFT: LeafKit.Plant.GRASS,
	Kind.BUSH: LeafKit.Plant.BUSH,
	Kind.REED: LeafKit.Plant.REED,
	Kind.FERN: LeafKit.Plant.FERN,
}

const CHUNK: float = 32.0
## Meters of river dressed per step, a whole number of chunks; rows of dressing per meter.
const PART: float = 64.0
const ROW: float = 0.8
## Kept free on the left bank around the dock and the delivery dock.
const DOCK_FREE: float = 9.0
## Distance from the camera to a piece of river beyond which its small and big things are
## not drawn, measured to the middle of the piece.
const FAR_SMALL: float = 85.0
const FAR_BIG: float = 150.0
## The low level looks less far.
const LOW_SIGHT: float = 0.62

## Per river: how much of each kind, from 0 (none) to 1. Missing kinds are 0.
const AMOUNTS: Dictionary[String, Dictionary] = {
	"mellow":
	{
		Kind.PEBBLE: 0.8,
		Kind.TUFT: 1.0,
		Kind.FLOWER: 1.0,
		Kind.BUSH: 0.6,
		Kind.REED: 0.7,
		Kind.FERN: 0.3,
		Kind.LOG: 0.4,
		Kind.BOULDER: 0.4,
	},
	"gravel":
	{
		Kind.PEBBLE: 1.0,
		Kind.TUFT: 0.6,
		Kind.BUSH: 0.4,
		Kind.BOULDER: 1.0,
		Kind.LOG: 0.7,
		Kind.REED: 0.15,
	},
	"thunder":
	{
		Kind.PEBBLE: 0.9,
		Kind.TUFT: 0.9,
		Kind.FLOWER: 0.25,
		Kind.BUSH: 0.6,
		Kind.BOULDER: 0.8,
		Kind.FERN: 1.0,
		Kind.LOG: 0.8,
	},
	"floes":
	{
		Kind.PEBBLE: 0.3,
		Kind.TUFT: 0.2,
		Kind.SNOW: 1.0,
		Kind.SLAB: 1.0,
		Kind.BOULDER: 0.6,
		Kind.LOG: 0.5
	},
	"whirls":
	{
		Kind.PEBBLE: 0.8,
		Kind.TUFT: 0.9,
		Kind.FLOWER: 0.3,
		Kind.BUSH: 0.6,
		Kind.LEAF: 1.0,
		Kind.FERN: 0.7,
		Kind.REED: 0.4,
		Kind.LOG: 0.6,
	},
}
const FLOWERS: PackedColorArray = [
	Color("fff6e0"), Color("ffd23f"), Color("ff8fab"), Color("b48cf2"), Color("ff6b4a")
]
const LEAVES: PackedColorArray = [
	Color("e4572e"), Color("f2a93b"), Color("c8432b"), Color("ffcf5a")
]

## The meshes are the same on every leg: built once.
static var _meshes: Dictionary[int, ArrayMesh] = {}

var _scenery: RiverScenery
var _river: River
## Kind -> chunk index -> transforms and colors.
var _places: Dictionary[int, Dictionary] = {}
var _counts: Dictionary[int, int] = {}
var _paint: ShaderMaterial
var _hard: ShaderMaterial


func build(scenery: RiverScenery, river: River) -> void:
	for step: Callable in steps(scenery, river):
		step.call()


## build in pieces of PART meters of river, each a few milliseconds (RiverScenery.steps).
func steps(scenery: RiverScenery, river: River) -> Array[Callable]:
	_scenery = scenery
	_river = river
	_places.clear()
	_counts.clear()
	_paint = LeafKit.material(0.35 if scenery.river_id() == "floes" else 0.0)
	_hard = MeshKit.solid().duplicate()
	_hard.set_shader_parameter("grain", 0.8)
	var cover: Color = RiverScenery.STONE_COVER.get(scenery.river_id(), Color.TRANSPARENT)
	_hard.set_shader_parameter("cover", cover)
	var list: Array[Callable] = []
	var y: float = -RiverScenery.LEAD_IN
	while y < _river.length + RiverScenery.LEAD_OUT:
		list.append(_dress_part.bind(y, y + PART))
		y += PART
	list.append(_commit.bind(1 << 30))
	return list


func _dress_part(from: float, to: float) -> void:
	var amounts: Dictionary = AMOUNTS.get(_scenery.river_id(), {})
	var row: int = roundi((from + RiverScenery.LEAD_IN) / ROW)
	var end: float = minf(to, _river.length + RiverScenery.LEAD_OUT)
	var y: float = from
	while y < end:
		for side: float in [-1.0, 1.0]:
			_scatter(amounts, side, y, row * 2 + (1 if side < 0.0 else 2))
		row += 1
		y = -RiverScenery.LEAD_IN + float(row) * ROW
	# Pieces of river behind this part are complete: draw them.
	_commit(floori((end + RiverScenery.LEAD_IN) / CHUNK))


## How many of a kind stand along this river (tests and tools).
func count(kind: Kind) -> int:
	return _counts.get(kind, 0)


func _scatter(amounts: Dictionary, side: float, y: float, index: int) -> void:
	# How much rock stands here: soft banks are dressed like open country.
	var gorge: float = RiverScenery.gorge(_river, y) * RiverScenery.outcrop(_river, side, y)
	for kind: int in amounts:
		var amount: float = amounts[kind]
		var roll: float = RiverScenery.hash_of(index * 7919 + kind * 104729)
		if roll > amount * _density(kind):
			continue
		var pick: float = RiverScenery.hash_of(index * 31 + kind * 977 + 5)
		var offset: float = _offset(kind, pick)
		if gorge > 0.35 and (kind == Kind.PEBBLE or kind == Kind.BOULDER):
			# Between the walls the water's edge is lower down the cliff: stones lie there.
			offset = lerpf(-1.25, -0.55, pick)
		if gorge > 0.1 and kind != Kind.PEBBLE and kind != Kind.BOULDER and offset < 7.5:
			# Rock: what grows there stands on the ledges (GorgeWalls).
			continue
		if _is_kept_free(side, offset, y):
			continue
		var along: float = y + (RiverScenery.hash_of(index * 13 + kind) - 0.5) * 0.7
		_place(kind, side, offset, along, index)


## Chance per 0.8 m of bank at full amount.
static func _density(kind: int) -> float:
	match kind:
		Kind.PEBBLE, Kind.TUFT, Kind.SNOW:
			return 0.85
		Kind.LEAF:
			return 0.7
		Kind.FLOWER:
			return 0.6
		Kind.SLAB:
			return 0.4
		Kind.BUSH:
			return 0.16
		Kind.REED:
			return 0.5
		Kind.FERN:
			return 0.4
		Kind.LOG:
			return 0.05
	return 0.12


## Distance from the water's edge for a kind, pick 0..1.
static func _offset(kind: int, pick: float) -> float:
	match kind:
		Kind.PEBBLE:
			return lerpf(-0.45, 0.8, pick)
		Kind.SLAB:
			return lerpf(-0.9, 0.2, pick)
		Kind.TUFT:
			return lerpf(0.7, 9.0, pick * pick)
		Kind.FLOWER:
			return lerpf(1.2, 8.0, pick * pick)
		Kind.BUSH:
			return lerpf(2.6, 11.0, pick)
		Kind.BOULDER:
			return lerpf(0.3, 4.5, pick)
		Kind.LEAF:
			return lerpf(0.6, 10.0, pick)
		Kind.SNOW:
			return lerpf(0.5, 10.0, pick)
		Kind.REED:
			return lerpf(-0.5, 0.7, pick)
		Kind.FERN:
			return lerpf(2.0, 12.0, pick)
		Kind.LOG:
			return lerpf(0.4, 3.4, pick)
	return 1.0


func _is_kept_free(side: float, offset: float, y: float) -> bool:
	# Nothing grows in the rock of a cave.
	for fork: RiverFork in _river.forks:
		if offset < 9.0 and y > fork.start + CaveShell.FROM and y < fork.end - CaveShell.TO:
			if fork.arm(-1 if side < 0.0 else 1) == RiverFork.Arm.CAVE:
				return true
	for fall_y: float in _river.falls:
		if y > fall_y - 14.0 and y < fall_y + 18.0 and offset < RiverScenery.FALL_CLEARING:
			return true
	if side > 0.0 or offset > 10.0:
		return false
	return (
		absf(y - River.DOCK_Y) < DOCK_FREE
		or absf(y - _river.finish_y() - FinishLine.DELIVERY_AHEAD) < DOCK_FREE
	)


func _place(kind: int, side: float, offset: float, y: float, index: int) -> void:
	var x: float = _river.center_at(y) + side * (_river.half_width_at(y) + offset)
	var foot: float = _scenery.ground(side, offset, y)
	var h1: float = RiverScenery.hash_of(index * 41 + kind * 3)
	var h2: float = RiverScenery.hash_of(index * 53 + kind * 11)
	var size: float = 1.0
	var tint: Color = Color.WHITE
	var palette: PackedColorArray = _scenery.palette
	var sink: float = 0.0
	match kind:
		Kind.PEBBLE:
			size = lerpf(0.1, 0.32, h1 * h1)
			tint = palette[5].lerp(Color("a39e94"), 0.55).lightened(h2 * 0.18)
			sink = size * 0.3
		Kind.TUFT:
			size = lerpf(0.7, 1.35, h1)
			tint = palette[3].lerp(palette[4], h2 * 0.7).lightened(0.05)
		Kind.FLOWER:
			size = lerpf(1.1, 1.7, h1)
			tint = FLOWERS[int(h2 * 97.0) % FLOWERS.size()]
		Kind.BUSH:
			size = lerpf(0.7, 1.4, h1)
			tint = palette[6].lerp(palette[4], 0.4).darkened(h2 * 0.15)
		Kind.BOULDER:
			size = lerpf(0.45, 1.25, h1 * h1)
			tint = palette[5].lightened(h2 * 0.15)
			sink = size * 0.35
		Kind.LEAF:
			size = lerpf(0.7, 1.3, h1)
			tint = LEAVES[int(h2 * 89.0) % LEAVES.size()]
			sink = -0.02
		Kind.SNOW:
			size = lerpf(0.5, 1.4, h1)
			tint = Color("dde8f6").darkened(h2 * 0.05)
			sink = size * 0.15
		Kind.SLAB:
			size = lerpf(0.6, 1.4, h1)
			tint = Color("e8f4fb").lerp(palette[1], h2 * 0.3)
			foot = maxf(foot, RiverScenery.surface_height(_river, y) - 0.05)
		Kind.REED:
			size = lerpf(0.75, 1.3, h1)
			tint = palette[3].lerp(palette[4], 0.4 + h2 * 0.4)
			foot = maxf(foot, RiverScenery.surface_height(_river, y) - 0.5)
		Kind.FERN:
			size = lerpf(0.8, 1.5, h1)
			tint = palette[4].lerp(palette[3], h2 * 0.5)
		Kind.LOG:
			size = lerpf(0.8, 1.3, h1)
			tint = Color.WHITE.darkened(h2 * 0.2)
	var turn: Basis = Basis(Vector3.UP, h2 * TAU)
	if kind == Kind.SLAB or kind == Kind.LEAF:
		turn = turn * Basis(Vector3.RIGHT, (h1 - 0.5) * 0.2)
	var place: Transform3D = Transform3D(
		turn.scaled(Vector3.ONE * size), Vector3(x, foot - sink, -y)
	)
	var chunk: int = floori((y + RiverScenery.LEAD_IN) / CHUNK)
	if not _places.has(kind):
		_places[kind] = {}
	var chunks: Dictionary = _places[kind]
	if not chunks.has(chunk):
		var fresh: Array[Transform3D] = []
		chunks[chunk] = [fresh, PackedColorArray()]
	var pair: Array = chunks[chunk]
	var transforms: Array[Transform3D] = pair[0]
	var colors: PackedColorArray = pair[1]
	transforms.append(place)
	colors.append(tint)
	pair[1] = colors
	_counts[kind] = _counts.get(kind, 0) + 1


## Draws the pieces of river before chunk `before` and forgets them.
func _commit(before: int) -> void:
	for kind: int in _places:
		var mesh: ArrayMesh = _mesh(kind)
		var chunks: Dictionary = _places[kind]
		for chunk: int in chunks.keys():
			if chunk >= before:
				continue
			var pair: Array = chunks[chunk]
			chunks.erase(chunk)
			var transforms: Array[Transform3D] = pair[0]
			var colors: PackedColorArray = pair[1]
			var crowd: MultiMesh = MultiMesh.new()
			crowd.transform_format = MultiMesh.TRANSFORM_3D
			crowd.use_colors = true
			crowd.mesh = mesh
			crowd.instance_count = transforms.size()
			for at: int in transforms.size():
				crowd.set_instance_transform(at, transforms[at])
				crowd.set_instance_color(at, colors[at])
			var node: MultiMeshInstance3D = MultiMeshInstance3D.new()
			node.multimesh = crowd
			node.name = "%s %d" % [str(Kind.find_key(kind)).capitalize(), chunk]
			if PLANTS.has(kind):
				node.material_override = _paint
			elif kind == Kind.BOULDER or kind == Kind.LOG:
				node.material_override = _hard
			var big: bool = kind in [Kind.BUSH, Kind.BOULDER, Kind.SNOW, Kind.LOG]
			if not big:
				node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			# Grass and pebbles are a pixel far away: those pieces are not drawn at all.
			node.visibility_range_end = (
				(FAR_BIG if big else FAR_SMALL) * (LOW_SIGHT if Look.is_low() else 1.0)
			)
			add_child(node)


static func _mesh(kind: int) -> ArrayMesh:
	if PLANTS.has(kind):
		return LeafKit.mesh(PLANTS[kind], Look.is_low() and kind != Kind.BUSH)
	if not _meshes.has(kind):
		_meshes[kind] = _build_mesh(kind)
	return _meshes[kind]


static func _build_mesh(kind: int) -> ArrayMesh:
	var tool: SurfaceTool = MeshKit.begin()
	match kind:
		Kind.PEBBLE:
			# As big as a hand: more corners than this nobody has ever seen on one.
			MeshKit.rock(tool, 23, Color.WHITE, -1.6, 9, 5)
		Kind.BOULDER:
			MeshKit.rock(tool, 37, Color.WHITE, -1.6, 14, 9)
		Kind.FLOWER:
			_flower(tool)
		Kind.LOG:
			_log(tool)
		Kind.LEAF:
			for leaf: int in 3:
				var at: Vector3 = Vector3(float(leaf - 1) * 0.16, 0.0, float(leaf % 2) * 0.12)
				MeshKit.blob(
					tool,
					at,
					Vector3(0.11, 0.015, 0.07),
					Color.WHITE.darkened(0.08 * float(leaf)),
					Basis(Vector3.UP, float(leaf) * 1.1),
					6,
					3
				)
		Kind.SNOW:
			MeshKit.blob(tool, Vector3.ZERO, Vector3(1.1, 0.3, 0.8), Color.WHITE, Basis(), 10, 5)
			MeshKit.blob(
				tool, Vector3(0.5, 0.0, 0.3), Vector3(0.7, 0.22, 0.55), Color.WHITE, Basis(), 8, 4
			)
		Kind.SLAB:
			MeshKit.prism(tool, Vector3(0.0, -0.06, 0.0), 0.8, 0.72, 0.14, 7, Color.WHITE, 0.3)
	return MeshKit.commit(tool)


## A fallen trunk with cut ends and a stump of a branch.
static func _log(tool: SurfaceTool) -> void:
	var lying: Basis = Basis(Vector3.BACK, PI * 0.5 - 0.06)
	var bark: Color = Color("6b4a34")
	MeshKit.prism_along(tool, Vector3(1.5, 0.16, 0.0), lying, Vector2(0.27, 0.21), 3.0, bark)
	MeshKit.prism_along(
		tool, Vector3(1.53, 0.16, 0.0), lying, Vector2(0.22, 0.22), 0.05, Color("d8b07a")
	)
	MeshKit.prism_along(
		tool, Vector3(-0.3, 0.25, 0.0), Basis(Vector3.BACK, 0.5), Vector2(0.1, 0.06), 0.7, bark
	)
	for moss: int in 4:
		MeshKit.blob(
			tool,
			Vector3(-1.0 + 0.6 * float(moss), 0.38, 0.05 * float(moss % 2)),
			Vector3(0.28, 0.07, 0.17),
			Color("6f9a3f"),
			Basis(),
			8,
			4
		)


static func _flower(tool: SurfaceTool) -> void:
	var stem: Color = Color("4f8a3a")
	MeshKit.prism(tool, Vector3.ZERO, 0.018, 0.014, 0.32, 4, stem)
	MeshKit.blob(tool, Vector3(0.06, 0.1, 0.0), Vector3(0.07, 0.015, 0.03), stem, Basis(), 5, 3)
	for petal: int in 5:
		var angle: float = TAU * float(petal) / 5.0
		MeshKit.blob(
			tool,
			Vector3(cos(angle) * 0.055, 0.34, sin(angle) * 0.055),
			Vector3(0.045, 0.018, 0.045),
			Color.WHITE,
			Basis(),
			5,
			2
		)
	MeshKit.blob(
		tool, Vector3(0.0, 0.35, 0.0), Vector3(0.03, 0.025, 0.03), Color("ffd23f"), Basis(), 6, 3
	)
