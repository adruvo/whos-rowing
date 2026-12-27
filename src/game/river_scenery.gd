class_name RiverScenery
extends Node3D
## Builds everything that stands still in a leg from the River data: the water, the land, the
## rocks, woods, buildings and the finish. Sim (x, y) maps to world (x, height, -y):
## downstream is into the screen.

## Distances from the water's edge and heights of the bank line, open country and gorge.
const BANK_OFFSETS: PackedFloat32Array = [-1.6, 0.4, 1.6, 3.5, 7.0, 12.0, 55.0, 150.0]
const BANK_HEIGHTS: PackedFloat32Array = [-1.1, 0.3, 0.72, 1.1, 1.45, 1.7, 3.0, 12.0]
const GORGE_HEIGHTS: PackedFloat32Array = [-1.1, 0.5, 4.4, 7.2, 8.4, 9.0, 10.0, 16.0]
## The narrows of a river with soft banks: a valley of grass.
const VALLEY_HEIGHTS: PackedFloat32Array = [-1.1, 0.34, 1.15, 2.6, 5.0, 6.8, 9.0, 15.0]
## Meters of river per place where rock may stand out of such a valley.
const OUTCROP: float = 19.0
## How deep the channel is at BED_OUT meters from the edge.
const BED_DEPTH: float = 3.1
const BED_OUT: float = 7.0
const BRIDGE_HEIGHT: float = 2.7
const FALL_CLEARING: float = 12.0
## How high the falls of each river are drawn (m). The rules only know that the boat is in the air
## for a while; the last fall of Thunder Falls is the highest of all.
const FALL_DROPS: PackedFloat32Array = [6.4, 6.4, 7.6, 8.0, 7.6, 7.6]
const LONG_DROP: float = 11.5
const LEAD_IN: float = 50.0
const LEAD_OUT: float = 80.0
## Per river: water deep, water shallow, sand, grass, grass dark, cliff, tree, tree alt, sky.
const PALETTE_SIZE: int = 9
## One string per river, nine colors apart by spaces.
const PALETTES: PackedStringArray = [
	"05566e 3cc4b4 e0b883 86b53c 3f7f35 a08a74 4f9a3a e8923a 8fd3f0",
	"1f3a5f 5c93a6 9a8c82 7f9a5e 4f7058 635b74 6f9a68 b07cc0 c3a0d2",
	"0b5c66 52bfa6 d8a868 b89440 8a6428 a67d64 c06a34 e6ab45 ffd3a0",
	"0b3f73 3a9ccb 8f9a98 5a9a55 24573f 66727a 2c6a4c 5f9a5a a9c4d8",
	"0d3e68 5aaed0 b9c8da d3dfec a9bed8 77869a 3a6e5c dfeaf5 bcdcf2",
	"0b5f74 74d2c2 efe0cf 93c088 4f8a72 8b8791 ee9db8 fbd0dc c4e8ec",
]
## What grows on the stones of a river, transparent for bare rock.
const STONE_COVER: Dictionary[String, Color] = {
	"mellow": Color(0.36, 0.5, 0.2, 0.5),
	"murmur": Color(0.3, 0.42, 0.28, 0.9),
	"thunder": Color(0.26, 0.42, 0.26, 0.45),
	"floes": Color(0.8, 0.87, 0.97, 1.0),
	"whirls": Color(0.46, 0.62, 0.44, 0.5)
}

var palette: PackedColorArray = PackedColorArray()
## Marsh, lamps and the stumps in the fog, only on rivers that have fog.
var fen: FenScenery
## The outlines of the big trees, for the fog behind the banks (FogBackdrop).
var trees: MultiMesh
var water: RiverWater
var land: RiverGround
## Trees near and far (RiverWoods).
var woods: RiverWoods
## Grass, pebbles, flowers, snow and the like along the water (BankDress).
var dress: BankDress
## Ledges and overhangs of the gorges (GorgeWalls).
var walls: GorgeWalls
## Landmarks, houses, birds, fish and people (BankLife).
var life: BankLife
## Islands, the mill, the cave, houses and piers (ForkLand).
var isles: ForkLand
## Small scenes to laugh at (BankActs).
var acts: BankActs
## The one thing this leg is remembered for (LegWonders).
var wonder: LegWonder

var _river: River
## Rocks that can break: the crowd each stands in, and its place there.
var _stones: Dictionary[int, MultiMeshInstance3D] = {}
var _stone_place: Dictionary[int, int] = {}
var _gone: PackedInt32Array = PackedInt32Array()
var _props: SurfaceTool


## Height of the water surface in world units, with a short slope at every waterfall.
static func surface_height(river: River, y: float) -> float:
	var height: float = 0.0
	for index: int in river.falls.size():
		var fall_y: float = river.falls[index]
		if y > fall_y:
			height -= fall_drop(river, index) * smoothstep(fall_y, fall_y + 1.2, y)
	return height


## How high the fall with this number is (m).
static func fall_drop(river: River, index: int) -> float:
	var thunder: bool = RiverDefs.IDS[river.river_index] == "thunder"
	if thunder and river.leg_index == 3 and index == river.falls.size() - 1:
		return LONG_DROP
	return FALL_DROPS[clampi(river.river_index, 0, FALL_DROPS.size() - 1)]


## The number of the fall whose lip was passed last, -1 before the first.
static func fall_behind(river: River, y: float) -> int:
	var found: int = -1
	for index: int in river.falls.size():
		if river.falls[index] <= y:
			found = index
	return found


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
	# In the tree at once: a build cut short must not leave a stray node.
	water = RiverWater.new()
	land = RiverGround.new()
	woods = RiverWoods.new()
	walls = GorgeWalls.new()
	life = BankLife.new()
	isles = ForkLand.new()
	acts = BankActs.new()
	wonder = _make_wonder(LegWonders.of(river.river_index, river.leg_index))
	for part: Node in [water, land, walls, woods, life, isles, acts, wonder]:
		add_child(part)
	dress = null
	fen = null
	var list: Array[Callable] = land.steps(river, palette)
	list.append_array(water.steps(river, palette))
	list.append_array([_build_rocks, _build_dock])
	for bridge_y: float in river.bridges:
		list.append(_build_bridge.bind(bridge_y))
	list.append_array([_build_finish, _build_falls])
	list.append_array(walls.steps(self, river))
	list.append_array(woods.steps(self, river))
	if _is_fen():
		list.append(_build_fen)
	else:
		dress = BankDress.new()
		add_child(dress)
		list.append_array(dress.steps(self, river))
	list.append_array(life.steps(self, river))
	list.append_array(isles.steps(self, river))
	list.append_array(acts.steps(self, river))
	list.append_array(wonder.steps(self, river))
	list.append(_finish)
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


func _finish() -> void:
	Veil.cover(self)
	trees = woods.trees
	set_motion(0.0 if Juice.reduced_motion else 1.0)


func _build_fen() -> void:
	fen = FenScenery.new()
	add_child(fen)
	fen.build(_river)


func _build_falls() -> void:
	if not _river.falls.is_empty():
		var falls: RiverFalls = RiverFalls.new()
		add_child(falls)
		falls.build(_river, palette)


static func _make_wonder(id: String) -> LegWonder:
	if WonderSpan.PLAYS.has(id):
		return WonderSpan.new()
	return WonderWatcher.new() if WonderWatcher.PLAYS.has(id) else WonderShow.new()


func _is_fen() -> bool:
	return river_id() == "murmur"


func river_id() -> String:
	return RiverDefs.IDS[clampi(_river.river_index, 0, RiverDefs.IDS.size() - 1)]


func set_motion(amount: float) -> void:
	if water != null:
		water.set_motion(amount)


## 0 in open country, 1 between gorge walls.
static func gorge(river: River, y: float) -> float:
	return clampf((8.6 - river.half_width_at(y)) / 2.0, 0.0, 1.0)


## Height of the bank above the water at a distance from the edge, without the bumps.
func bank_height(offset: float, y: float) -> float:
	return RiverScenery.bank_profile(offset, gorge(_river, y), softness(_river))


## 1 for a river whose narrows are grass with a few rocks, 0 for one with walls of stone.
static func softness(river: River) -> float:
	return 1.0 if river.river_index == 0 else 0.0


## 0 to 1: how much of the wall is rock at a place. On soft banks only some stretches.
static func outcrop(river: River, side: float, y: float) -> float:
	if softness(river) < 0.5:
		return 1.0
	var place: int = floori(y / OUTCROP)
	var dice: int = place * 59 + river.leg_index * 7 + (0 if side < 0.0 else 401)
	if hash_of(dice) > 0.62:
		return 0.0
	var half: float = OUTCROP * lerpf(0.24, 0.46, hash_of(dice + 1))
	var middle: float = (float(place) + 0.5) * OUTCROP
	return 1.0 - smoothstep(half * 0.45, half, absf(y - middle))


## The same for a given gorge, and the bed of the river at negative offsets.
static func bank_profile(offset: float, walls: float, soft: float = 0.0) -> float:
	if offset <= BANK_OFFSETS[0]:
		var out: float = smoothstep(-BANK_OFFSETS[0], BED_OUT, -offset)
		return lerpf(BANK_HEIGHTS[0], -BED_DEPTH, out)
	for index: int in range(1, BANK_OFFSETS.size()):
		if offset <= BANK_OFFSETS[index]:
			var t: float = inverse_lerp(BANK_OFFSETS[index - 1], BANK_OFFSETS[index], offset)
			var tops: PackedFloat32Array = VALLEY_HEIGHTS if soft > 0.5 else GORGE_HEIGHTS
			var low: float = lerpf(BANK_HEIGHTS[index - 1], tops[index - 1], walls)
			var high: float = lerpf(BANK_HEIGHTS[index], tops[index], walls)
			return lerpf(low, high, clampf(t, 0.0, 1.0))
	return BANK_HEIGHTS[BANK_HEIGHTS.size() - 1]


## The real ground of the bank mesh at a distance from the water's edge, bumps included,
## so things that stand on it neither float nor sink.
func ground(side: float, offset: float, y: float) -> float:
	return land.height(side, offset, y)


static func hash_of(value: int) -> float:
	var mixed: int = (value * 1103515245 + 12345) & 0x7FFFFFFF
	mixed = (mixed ^ (mixed >> 13)) * 1274126177 & 0x7FFFFFFF
	return float(mixed % 10007) / 10007.0


## Three shapes of stone, so the same one never lies beside itself.
func _build_rocks() -> void:
	var shapes: Array[Array] = [[], [], []]
	for index: int in _river.rocks.size():
		if _river.fog_at(_river.rocks[index].y) < 0:
			shapes[int(hash_of(index * 11) * 2.99)].append(index)
	var paint: ShaderMaterial = MeshKit.solid().duplicate()
	paint.set_shader_parameter("grain", 0.95)
	paint.set_shader_parameter("tide", 0.10)
	paint.set_shader_parameter("cover", STONE_COVER.get(river_id(), Color(0.0, 0.0, 0.0, 0.0)))
	for shape: int in shapes.size():
		var stones: Array = shapes[shape]
		if stones.is_empty():
			continue
		var tool: SurfaceTool = MeshKit.begin()
		MeshKit.rock(tool, 11 + shape * 5, palette[5].lerp(Color("8d99a6"), 0.4), -1.6, 16, 10)
		var rocks: MultiMesh = MultiMesh.new()
		rocks.transform_format = MultiMesh.TRANSFORM_3D
		rocks.mesh = MeshKit.commit(tool)
		rocks.instance_count = stones.size()
		for place: int in stones.size():
			var index: int = stones[place]
			var rock: Vector3 = _river.rocks[index]
			var tall: float = 0.85 + hash_of(index * 7 + 3) * 0.6
			var basis: Basis = Basis(Vector3.UP, hash_of(index * 5 + 1) * TAU).scaled(
				Vector3(rock.z, rock.z * tall, rock.z)
			)
			rocks.set_instance_transform(
				place, Transform3D(basis, to_world(_river, Vector2(rock.x, rock.y)))
			)
		var node: MultiMeshInstance3D = MultiMeshInstance3D.new()
		node.multimesh = rocks
		node.material_override = paint
		node.add_to_group(Veil.KEEP)
		add_child(node)
		for place: int in stones.size():
			_stones[stones[place]] = node
			_stone_place[stones[place]] = place


## A bow went through a rock (River.rocks): it is gone from the picture.
func break_rock(index: int) -> void:
	if _stones.has(index) and not _gone.has(index):
		_gone.append(index)
		_stones[index].multimesh.set_instance_transform(
			_stone_place[index],
			Transform3D(Basis.from_scale(Vector3.ONE * 0.001), Vector3.DOWN * 9.0)
		)


## Rocks that were broken before this player came aboard.
func forget_rocks(broken: PackedInt32Array) -> void:
	for index: int in broken:
		break_rock(index)


## Dock, bridges and finish are one mesh, made in several pieces.
func _build_dock() -> void:
	_props = MeshKit.begin()
	RiverProps.dock(_props, LegSim.dock_position(_river), river_id() == "floes")


func _build_bridge(y: float) -> void:
	RiverProps.bridge(_props, _river, y, BRIDGE_HEIGHT)


func _build_finish() -> void:
	add_child(FinishLine.build(_river, _props, river_id() == "floes"))
	add_child(MeshKit.instance(_props))
	_props = null
