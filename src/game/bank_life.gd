class_name BankLife
extends Node3D
## What makes a river lived in: a landmark per leg, a hamlet across from the dock, fences,
## villagers who wave, sheep, birds, ducks, fish that jump and butterflies. Only for the
## eye, never in the way: nothing of it stands in the river where a boat could hit it.

enum Way { BOB, JUMP, FLY, WAVE, GRAZE, FLUTTER }

const SHADER: Shader = preload("res://src/game/life.gdshader")
## How far the landmark stands from the water and how much room it needs (m).
const LANDMARK_OUT: float = 11.5
const LANDMARK_ROOM: float = 8.5
## Houses of the hamlet: distance down the river from the dock, from the water, turn.
const HAMLET: PackedVector3Array = [
	Vector3(13.0, 13.0, 0.35),
	Vector3(24.0, 17.5, 0.1),
	Vector3(35.0, 13.0, 0.4),
	Vector3(4.0, 20.0, 0.0)
]
## A farm stands every so many meters after the hamlet, this far from the water.
const FARM_STEP: float = 78.0
const FARM_OUT: float = 14.5
## Villagers: down the river from the dock, distance from the water.
const WATCHERS: PackedVector2Array = [
	Vector2(6.0, 2.0), Vector2(9.4, 1.6), Vector2(12.0, 6.5), Vector2(24.0, 9.0), Vector2(-3.0, 8.0)
]
const HAMLET_ROOM: float = 5.5
## A crowd is cut into pieces of river, and a piece this far from the camera is not drawn.
const PIECE: float = 48.0
const SIGHT: float = 125.0
const SIGHT_LOW: float = 80.0

static var _meshes: Dictionary[String, ArrayMesh] = {}
static var _plots: Array[Vector4] = []
static var _plots_key: Vector3i = Vector3i.MIN

## The landmark, its head when it can look around, and what turns on it: LegWonder plays with them.
var landmark: Node3D
var head: MeshInstance3D
var wheels: Array[Node3D] = []

var _scenery: RiverScenery
var _river: River
## The mesh of all houses while it is being made, a house per piece.
var _houses: SurfaceTool
var _turning: Array[MeshInstance3D] = []
var _speeds: PackedFloat32Array = PackedFloat32Array()


## Side and place down the river of the landmark: open country, away from docks and falls.
static func landmark_place(river: River) -> Vector2:
	return Vector2(_plots_of(river)[0].x, _plots_of(river)[0].y)


## True where a landmark or a house stands, so no tree grows through it or hides it.
static func is_built_on(river: River, side: float, offset: float, y: float) -> bool:
	if LegWonders.is_built_on(river, offset, y):
		return true
	if ForkLand.is_built_on(river, side, offset, y):
		return true
	for index: int in _plots_of(river).size():
		var plot: Vector4 = _plots[index]
		if side != plot.x:
			continue
		var ahead: float = y - plot.y
		var room: float = LANDMARK_ROOM if index == 0 else HAMLET_ROOM
		if absf(ahead) < room and offset < plot.z + room:
			return true
		# A gap in the trees before it, so it is seen from far up the river.
		var sight: float = 44.0 if index == 0 else 14.0
		if ahead < 0.0 and ahead > -sight and offset < plot.z + 3.0:
			return true
	return false


## The plots of a leg: side, distance down the river, from the water, turn. First the
## landmark, then the houses. Kept for the leg asked for last.
static func _plots_of(river: River) -> Array[Vector4]:
	var key: Vector3i = Vector3i(river.river_index, river.leg_index, river.seed_value)
	if key == _plots_key and not _plots.is_empty():
		return _plots
	_plots_key = key
	_plots.clear()
	var seed_value: int = river.river_index * 97 + river.leg_index * 13 + river.seed_value % 1009
	var from: float = river.length * 0.3
	var found: float = from
	for step: int in 60:
		var y: float = from + float(step) * 4.0
		if y > river.length - 30.0:
			y -= river.length * 0.62
		if is_open(river, y, 14.0):
			found = y
			break
	# On the outside of the bend: whoever comes down the river has it before the bow.
	var bend: float = (
		river.center_at(found) - 2.0 * river.center_at(found - 22.0) + river.center_at(found - 44.0)
	)
	var side: float = -1.0 if bend > 0.0 else 1.0
	_plots.append(Vector4(side, found, LANDMARK_OUT, 0.0))
	for house: Vector3 in HAMLET:
		if is_open(river, River.DOCK_Y + house.x, 5.0):
			_plots.append(Vector4(1.0, River.DOCK_Y + house.x, house.y, house.z))
	var farm: float = River.DOCK_Y + 84.0
	var number: int = 0
	while farm < river.finish_y() - 26.0:
		number += 1
		var at: float = farm + 20.0 * RiverScenery.hash_of(seed_value + number * 5)
		var bank: float = 1.0 if RiverScenery.hash_of(seed_value + number * 11) < 0.5 else -1.0
		if is_open(river, at, 6.0) and (absf(at - found) > 24.0 or bank != side):
			_plots.append(Vector4(bank, at, FARM_OUT, 0.35))
		farm += FARM_STEP
	return _plots


## Open country with room for a building: no gorge, fog, fall or bridge near.
static func is_open(river: River, y: float, room: float) -> bool:
	if river.fog_at(y) >= 0 or Deeds.is_near(river, y, room + 5.0):
		return false
	for near: float in [-room, 0.0, room]:
		if RiverScenery.gorge(river, y + near) > 0.05:
			return false
	if river.is_forked(y, room + 4.0):
		return false
	for pier: Vector4 in river.piers:
		if absf(y - pier.y) < room + 5.0:
			return false
	for fall_y: float in river.falls:
		if absf(y - fall_y) < room + 14.0:
			return false
	for bridge_y: float in river.bridges:
		if absf(y - bridge_y) < room + 5.0:
			return false
	return true


func steps(scenery: RiverScenery, river: River) -> Array[Callable]:
	_scenery = scenery
	_river = river
	_turning.clear()
	_speeds.clear()
	_houses = MeshKit.begin()
	var list: Array[Callable] = [_landmark]
	for index: int in range(1, _plots_of(river).size()):
		list.append(_house.bind(index))
	list.append_array([_yards, _water_life, _land_life, _birds])
	return list


func _process(delta: float) -> void:
	if Juice.reduced_motion:
		return
	for index: int in _turning.size():
		_turning[index].rotate_x(_speeds[index] * delta)


func _landmark() -> void:
	var place: Vector2 = landmark_place(_river)
	var kit: Landmarks = Landmarks.new()
	var node: MeshInstance3D = MeshInstance3D.new()
	node.name = "Landmark"
	var name_of: String = Landmarks.pick(_river)
	if name_of.is_empty():
		node.free()
		return
	node.mesh = kit.build(name_of, _scenery.river_id() == "floes")
	node.transform = _stand(place.x, LANDMARK_OUT, place.y, 0.0)
	# Turned a little toward the boat that comes down the river.
	node.rotate_object_local(Vector3.UP, -place.x * (1.15 if name_of == "arch" else 0.55))
	add_child(node)
	landmark = node
	if kit.head != null:
		head = MeshInstance3D.new()
		head.mesh = kit.head
		head.position = kit.neck
		node.add_child(head)
	for part: Dictionary in kit.turning:
		var wheel: MeshInstance3D = MeshInstance3D.new()
		var mesh: ArrayMesh = part["mesh"]
		var at: Vector3 = part["at"]
		wheel.mesh = mesh
		wheel.position = at
		node.add_child(wheel)
		var speed: float = part["speed"]
		wheels.append(wheel)
		_turning.append(wheel)
		_speeds.append(speed)


## On the bank, facing the river. Origin on the ground.
func _stand(side: float, offset: float, y: float, turn: float) -> Transform3D:
	var x: float = _river.center_at(y) + side * (_river.half_width_at(y) + offset)
	var facing: float = turn + (PI if side > 0.0 else 0.0)
	return Transform3D(
		Basis(Vector3.UP, facing), Vector3(x, _scenery.ground(side, offset, y) - 0.05, -y)
	)


## A house of the hamlet or a farm further down, with a chimney that smokes.
func _house(index: int) -> void:
	var plot: Vector4 = _plots_of(_river)[index]
	var turn: float = plot.w * plot.x
	var at: Transform3D = _stand(plot.x, plot.z, plot.y, turn)
	var pick: int = index + _river.leg_index + _river.river_index * 2
	RiverProps.house(
		_houses,
		at.origin + Vector3(0.0, 0.1, 0.0),
		turn + (PI if plot.x > 0.0 else 0.0),
		RiverProps.WALLS[pick % RiverProps.WALLS.size()],
		RiverProps.ROOFS[(pick * 2 + 1) % RiverProps.ROOFS.size()],
		_scenery.river_id() == "floes",
		1.05 + 0.14 * float(index % 3)
	)


## All houses in one mesh, the jetty and the fence.
func _yards() -> void:
	var tool: SurfaceTool = _houses
	if RiverScenery.gorge(_river, River.DOCK_Y) > 0.05:
		add_child(MeshKit.instance(tool))
		return
	_jetty(tool, River.DOCK_Y + 8.5)
	# A fence along the meadow after the hamlet.
	var fence: float = River.DOCK_Y + 44.0
	while fence < River.DOCK_Y + 82.0:
		if RiverScenery.gorge(_river, fence) < 0.05:
			var post: Transform3D = _stand(1.0, 5.4, fence, 0.0)
			var next: Transform3D = _stand(1.0, 5.4, fence + 2.6, 0.0)
			MeshKit.prism(tool, post.origin, 0.09, 0.07, 1.05, 6, RiverProps.WOOD_DARK)
			for rail: float in [0.42, 0.85]:
				var a: Vector3 = post.origin + Vector3(0.0, rail, 0.0)
				var b: Vector3 = next.origin + Vector3(0.0, rail, 0.0)
				MeshKit.box(
					tool,
					(a + b) * 0.5,
					Vector3(0.07, 0.13, a.distance_to(b)),
					RiverProps.WOOD,
					Basis.looking_at(b - a)
				)
		fence += 2.6
	add_child(MeshKit.instance(tool))
	_houses = null


## A small landing on the right bank with a moored dinghy, short enough to stay clear.
func _jetty(tool: SurfaceTool, y: float) -> void:
	var edge: float = _river.center_at(y) + _river.half_width_at(y)
	for plank: int in 7:
		MeshKit.box(
			tool,
			Vector3(edge + 2.6 - 0.45 * float(plank), 0.42, -y),
			Vector3(0.41, 0.12, 1.7),
			RiverProps.WOOD.darkened(0.2 * RiverScenery.hash_of(plank * 3))
		)
	for post: Vector2 in [
		Vector2(-0.3, -0.9), Vector2(-0.3, 0.9), Vector2(1.8, -0.9), Vector2(1.8, 0.9)
	]:
		MeshKit.prism(
			tool, Vector3(edge + post.x, -2.4, -y + post.y), 0.11, 0.1, 3.3, 8, RiverProps.WOOD_DARK
		)


func _water_life() -> void:
	var calm: PackedVector2Array = PackedVector2Array()
	var y: float = 34.0
	var index: int = 0
	while y < _river.finish_y():
		index += 1
		if _river.current_at(y) < 2.1 and _river.whirl_at(Vector2(_river.center_at(y), y)) < 0:
			calm.append(Vector2(y, 1.0 if RiverScenery.hash_of(index * 7) < 0.5 else -1.0))
		y += 23.0 + RiverScenery.hash_of(index * 3) * 14.0
	var ducks: Array[Transform3D] = []
	var fish: Array[Transform3D] = []
	for spot: int in calm.size():
		var at: Vector2 = calm[spot]
		var half: float = _river.half_width_at(at.x)
		if spot % 2 == 0:
			# A mother and her row of ducklings along the bank.
			for duck: int in 4:
				var size: float = 1.0 if duck == 0 else 0.5
				var along: float = at.x + 0.9 * float(duck)
				var x: float = _river.center_at(along) + at.y * (half - 1.5)
				ducks.append(
					Transform3D(
						Basis(Vector3.UP, PI).scaled(Vector3.ONE * size),
						RiverScenery.to_world(_river, Vector2(x, along))
					)
				)
		else:
			for jump: int in 2:
				var along: float = at.x + 3.0 * float(jump)
				var x: float = _river.center_at(along) + at.y * half * (0.55 - 0.3 * float(jump))
				fish.append(Transform3D(Basis(), RiverScenery.to_world(_river, Vector2(x, along))))
	_crowd("duck", ducks, Way.BOB, PackedColorArray([Color.WHITE]))
	_crowd("fish", fish, Way.JUMP, PackedColorArray([Color("ff9a4a"), Color("8fb8d8")]))


func _land_life() -> void:
	var people: Array[Transform3D] = []
	for spot: Vector2 in WATCHERS:
		if RiverScenery.gorge(_river, River.DOCK_Y + spot.x) < 0.05:
			people.append(_stand(1.0, spot.y, River.DOCK_Y + spot.x, -PI * 0.5))
	var landmark: Vector2 = landmark_place(_river)
	for person: int in 3:
		people.append(
			_stand(
				landmark.x,
				6.5 + 1.2 * float(person),
				landmark.y - 3.0 + 2.2 * float(person),
				-PI * 0.5
			)
		)
	for bridge_y: float in _river.bridges:
		for person: int in 2:
			var x: float = _river.center_at(bridge_y) + 2.6 * float(person * 2 - 1)
			var deck: float = RiverScenery.surface_height(_river, bridge_y) + 3.75
			people.append(Transform3D(Basis(), Vector3(x, deck, -bridge_y + 0.7)))
	_crowd("person", people, Way.WAVE, CharacterModel.SHIRTS)
	var id: String = _scenery.river_id()
	var herd: Array[Transform3D] = []
	var flutter: Array[Transform3D] = []
	var y: float = 48.0
	var index: int = 0
	while y < _river.length:
		index += 1
		var side: float = 1.0 if RiverScenery.hash_of(index * 19) < 0.5 else -1.0
		var open: bool = RiverScenery.gorge(_river, y) < 0.05
		if open and id in ["mellow", "whirls", "gravel", "thunder"]:
			for sheep: int in 3:
				var offset: float = 5.5 + 5.0 * RiverScenery.hash_of(index * 7 + sheep)
				var along: float = y + 2.2 * float(sheep)
				if not is_built_on(_river, side, offset, along):
					herd.append(
						_stand(side, offset, along, RiverScenery.hash_of(index + sheep) * TAU)
					)
		if open and id in ["mellow", "whirls"]:
			for wing: int in 3:
				var at: Transform3D = _stand(side, 1.5 + 1.5 * float(wing), y - 8.0, 0.0)
				at.origin.y += 1.1
				flutter.append(at)
		y += 42.0
	_crowd(
		"sheep",
		herd,
		Way.GRAZE,
		PackedColorArray([Color("f3ecdd"), Color("e6dcc8"), Color("6b5a50")])
	)
	_crowd("butterfly", flutter, Way.FLUTTER, BankDress.FLOWERS)


func _birds() -> void:
	var flock: Array[Transform3D] = []
	var y: float = 20.0
	var index: int = 0
	while y < _river.length + 60.0:
		for bird: int in 5:
			index += 1
			var lift: float = 11.0 + 7.0 * RiverScenery.hash_of(index * 3)
			var x: float = _river.center_at(y) + (RiverScenery.hash_of(index * 5) - 0.5) * 26.0
			var at: Vector3 = RiverScenery.to_world(_river, Vector2(x, y), lift)
			flock.append(Transform3D(Basis().scaled(Vector3.ONE * 1.5), at))
		y += 55.0
	y = 0.0
	while y < _river.length:
		if RiverScenery.gorge(_river, y) > 0.8:
			for bird: int in 3:
				index += 1
				var over: Vector2 = Vector2(_river.center_at(y), y)
				var lift: float = 9.6 + 3.0 * RiverScenery.hash_of(index * 3)
				flock.append(Transform3D(Basis(), RiverScenery.to_world(_river, over, lift)))
		y += 18.0
	var gulls: bool = _scenery.river_id() in ["floes", "thunder", "mellow"]
	_crowd(
		"bird", flock, Way.FLY, PackedColorArray([Color("f7f7f2") if gulls else Color("4a4350")])
	)


func _crowd(id: String, places: Array[Transform3D], way: Way, tints: PackedColorArray) -> void:
	if places.is_empty():
		return
	var paint: ShaderMaterial = ShaderMaterial.new()
	paint.shader = SHADER
	paint.set_shader_parameter("way", way)
	paint.set_shader_parameter("motion", 0.0 if Juice.reduced_motion else 1.0)
	var pieces: Dictionary[int, PackedInt32Array] = {}
	for index: int in places.size():
		var piece: int = floori(-places[index].origin.z / PIECE)
		var members: PackedInt32Array = pieces.get(piece, PackedInt32Array())
		members.append(index)
		pieces[piece] = members
	for piece: int in pieces:
		_piece(id, places, pieces[piece], paint, tints)


## The members of a crowd that stand on one piece of river.
func _piece(
	id: String,
	places: Array[Transform3D],
	members: PackedInt32Array,
	paint: ShaderMaterial,
	tints: PackedColorArray
) -> void:
	var crowd: MultiMesh = MultiMesh.new()
	crowd.transform_format = MultiMesh.TRANSFORM_3D
	crowd.use_colors = true
	crowd.use_custom_data = true
	crowd.mesh = _mesh(id)
	crowd.instance_count = members.size()
	for at: int in members.size():
		var index: int = members[at]
		crowd.set_instance_transform(at, places[index])
		crowd.set_instance_color(at, tints[index % tints.size()])
		crowd.set_instance_custom_data(
			at, Color(RiverScenery.hash_of(index * 37 + id.length()), 0.0, 0.0)
		)
	var node: MultiMeshInstance3D = MultiMeshInstance3D.new()
	node.name = id.capitalize()
	node.multimesh = crowd
	node.material_override = paint
	node.extra_cull_margin = 24.0 if id == "bird" else 3.0
	if id != "bird":
		node.visibility_range_end = SIGHT_LOW if Look.is_low() else SIGHT
	if id in ["bird", "butterfly", "fish"]:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)


static func _mesh(id: String) -> ArrayMesh:
	if _meshes.has(id):
		return _meshes[id]
	var tool: SurfaceTool = MeshKit.begin()
	tool.set_uv2(Vector2.ZERO)
	match id:
		"duck":
			_duck(tool)
		"fish":
			MeshKit.blob(tool, Vector3.ZERO, Vector3(0.13, 0.17, 0.42), Color.WHITE, Basis(), 9, 6)
			for side: float in [-1.0, 1.0]:
				MeshKit.tri(
					tool,
					Vector3(0.0, 0.0, 0.34),
					Vector3(0.0, 0.24 * side, 0.66),
					Vector3(0.0, 0.0, 0.52),
					Color.WHITE.darkened(0.2),
					Vector3.RIGHT
				)
		"bird", "butterfly":
			_wings(tool, id == "bird")
		"person":
			_person(tool)
		"sheep":
			sheep(tool)
	_meshes[id] = tool.commit()
	return _meshes[id]


static func _duck(tool: SurfaceTool) -> void:
	var brown: Color = Color("a8825a")
	MeshKit.blob(tool, Vector3(0.0, 0.12, 0.0), Vector3(0.2, 0.16, 0.34), brown, Basis(), 10, 6)
	MeshKit.blob(
		tool, Vector3(0.0, 0.22, 0.32), Vector3(0.1, 0.08, 0.14), brown.darkened(0.2), Basis(), 8, 5
	)
	MeshKit.blob(
		tool, Vector3(0.0, 0.42, -0.26), Vector3(0.12, 0.13, 0.14), Color("2f7a55"), Basis(), 9, 6
	)
	MeshKit.prism(tool, Vector3(0.0, 0.2, -0.24), 0.08, 0.08, 0.16, 8, Color("f4efe0"))
	MeshKit.blob(
		tool, Vector3(0.0, 0.4, -0.42), Vector3(0.06, 0.03, 0.1), Color("f0a030"), Basis(), 7, 4
	)


static func _wings(tool: SurfaceTool, bird: bool) -> void:
	var size: float = 0.55 if bird else 0.16
	MeshKit.blob(
		tool, Vector3.ZERO, Vector3(0.07, 0.07, 0.26) * (size * 2.0), Color.WHITE, Basis(), 7, 5
	)
	for side: float in [-1.0, 1.0]:
		var root: Vector3 = Vector3(side * 0.03, 0.0, 0.0)
		var tip: Vector3 = Vector3(side * size * (1.5 if bird else 1.1), 0.0, size * 0.18)
		tool.set_uv2(Vector2(1.0, 0.0))
		MeshKit.quad(
			tool,
			root + Vector3(0.0, 0.0, -size * 0.28),
			tip + Vector3(0.0, 0.0, -size * (0.02 if bird else 0.5)),
			tip + Vector3(0.0, 0.0, size * (0.12 if bird else 0.35)),
			root + Vector3(0.0, 0.0, size * 0.34),
			Color.WHITE.darkened(0.08),
			Vector3.UP
		)
	tool.set_uv2(Vector2.ZERO)


static func _person(tool: SurfaceTool) -> void:
	var skin: Color = Color("f2b98a")
	MeshKit.blob(
		tool, Vector3(0.0, 0.3, 0.0), Vector3(0.2, 0.32, 0.18), Color("4b5670"), Basis(), 9, 6
	)
	MeshKit.blob(
		tool, Vector3(0.0, 0.72, 0.0), Vector3(0.27, 0.34, 0.23), Color.WHITE, Basis(), 11, 7
	)
	MeshKit.blob(tool, Vector3(0.0, 1.2, 0.0), Vector3(0.27, 0.27, 0.26), skin, Basis(), 12, 8)
	MeshKit.prism(tool, Vector3(0.0, 1.36, 0.0), 0.42, 0.4, 0.05, 12, Color("e8cf8a"))
	MeshKit.prism(tool, Vector3(0.0, 1.4, 0.0), 0.25, 0.2, 0.18, 12, Color("e8cf8a"))
	MeshKit.blob(tool, Vector3(-0.3, 0.68, 0.0), Vector3(0.08, 0.24, 0.08), skin, Basis(), 7, 5)
	tool.set_uv2(Vector2(1.0, 0.0))
	MeshKit.blob(
		tool,
		Vector3(0.38, 1.12, 0.0),
		Vector3(0.08, 0.3, 0.08),
		skin,
		Basis(Vector3.BACK, -0.3),
		7,
		5
	)
	tool.set_uv2(Vector2.ZERO)


static func sheep(tool: SurfaceTool) -> void:
	for tuft: int in 9:
		var turn: float = float(tuft) * 2.4
		MeshKit.blob(
			tool,
			Vector3(cos(turn) * 0.18, 0.58 + 0.1 * sin(turn * 1.7), -0.32 + 0.08 * float(tuft)),
			Vector3(0.27, 0.25, 0.27),
			Color.WHITE.darkened(0.05 * float(tuft % 3)),
			Basis(),
			7,
			4
		)
	MeshKit.blob(
		tool, Vector3(0.0, 0.62, -0.6), Vector3(0.13, 0.15, 0.2), Color("3d3438"), Basis(), 8, 6
	)
	for leg: Vector2 in [
		Vector2(-0.14, -0.25), Vector2(0.14, -0.25), Vector2(-0.14, 0.28), Vector2(0.14, 0.28)
	]:
		MeshKit.prism(tool, Vector3(leg.x, 0.0, leg.y), 0.05, 0.05, 0.45, 5, Color("3d3438"))
