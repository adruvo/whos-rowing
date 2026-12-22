class_name FenScenery
extends Node3D
## What makes the Murmur its own river: an evening marsh with hanging willows, reeds,
## lily pads, lamps on crooked poles and fireflies, and the old stumps that stand in the
## fog. The moss on the stumps glows, but only for the rower with the wisp.

const REED_STEP: float = 1.7
const PAD_STEP: float = 5.5
const LAMP_STEP: float = 34.0
const GLOW: Color = Color("c9ff8f")
const LAMP: Color = Color("ffd27a")
const TRUNK: Color = Color("5a4a45")
const REED: Color = Color("6f9a63")
const PAD: Color = Color("3f8f5f")
const BLOSSOM: Color = Color("ffb3d9")

## For the fog: the poles and where their flames are.
var poles: MultiMesh
var flames: Array[Transform3D] = []

var _river: River
var _glow: MultiMeshInstance3D
var _glow_material: StandardMaterial3D


## A willow at the origin, white where the leaf color of the tree goes. The trunk is paler
## than it looks on the river, because the leaf color tints it too.
static func willow(tool: SurfaceTool) -> void:
	var bark: Color = Color("e0b9a0")
	MeshKit.prism(tool, Vector3(0.0, -0.3, 0.0), 0.42, 0.2, 2.6, 7, bark)
	MeshKit.blob(tool, Vector3(0.0, 2.9, 0.0), Vector3(1.15, 0.7, 1.15), Color.WHITE, Basis(), 8, 4)
	MeshKit.blob(
		tool, Vector3(0.5, 2.6, 0.35), Vector3(0.85, 0.55, 0.85), Color.WHITE, Basis(), 7, 3
	)
	MeshKit.blob(
		tool, Vector3(-0.55, 2.55, -0.2), Vector3(0.8, 0.5, 0.8), Color.WHITE, Basis(), 7, 3
	)
	# Thin curtains of leaves in two rings, the outer ones hang lower.
	for strand: int in 22:
		var outer: bool = strand % 2 == 0
		var angle: float = TAU * float(strand) / 22.0
		var wide: float = 1.5 if outer else 1.05
		var long: float = (1.75 if outer else 1.3) + 0.5 * float((strand * 7) % 5) / 4.0
		var top: Vector3 = Vector3(cos(angle) * wide * 0.8, 2.85, sin(angle) * wide * 0.8)
		var foot: Vector3 = Vector3(cos(angle) * wide, 2.85 - long, sin(angle) * wide)
		var side: Vector3 = Vector3(-sin(angle), 0.0, cos(angle)) * 0.24
		var shade: Color = Color.WHITE.darkened(0.06 + 0.05 * float(strand % 4))
		var out: Vector3 = Vector3(cos(angle), 0.25, sin(angle))
		var belly: Vector3 = top.lerp(foot, 0.45) + out * 0.16
		MeshKit.quad(tool, top - side, top + side, belly + side, belly - side, shade, out)
		MeshKit.tri(tool, belly - side, belly + side, foot, shade.darkened(0.08), out)


func build(river: River) -> void:
	_river = river
	_stumps()
	_reeds()
	_pads()
	_lamps()
	add_child(_fireflies())


## How far the glow on the stumps is lit, 0..1.
func set_sight(amount: float) -> void:
	if _glow == null:
		return
	_glow.visible = amount > 0.02
	_glow_material.albedo_color = Color(GLOW, amount)


func _stumps() -> void:
	var places: Array[Transform3D] = []
	for index: int in _river.rocks.size():
		var rock: Vector3 = _river.rocks[index]
		if _river.fog_at(rock.y) < 0:
			continue
		var tall: float = 0.85 + RiverScenery.hash_of(index * 7 + 3) * 0.8
		var turn: Basis = Basis(Vector3.UP, RiverScenery.hash_of(index * 5) * TAU)
		turn = turn.scaled(Vector3(rock.z, rock.z * tall, rock.z))
		places.append(Transform3D(turn, RiverScenery.to_world(_river, Vector2(rock.x, rock.y))))
	if places.is_empty():
		return
	var wood: SurfaceTool = MeshKit.begin()
	MeshKit.prism(wood, Vector3(0.0, -0.6, 0.0), 1.05, 0.72, 1.9, 8, TRUNK)
	MeshKit.prism(wood, Vector3(0.0, 1.28, 0.0), 0.6, 0.56, 0.06, 8, Color("a98b6d"))
	for root: int in 4:
		var angle: float = TAU * float(root) / 4.0 + 0.4
		var at: Vector3 = Vector3(cos(angle) * 0.85, -0.05, sin(angle) * 0.85)
		MeshKit.blob(wood, at, Vector3(0.42, 0.3, 0.42), TRUNK.darkened(0.12), Basis(), 7, 5)
	add_child(_crowd(MeshKit.commit(wood), places, true))
	# Moss caps and a ring on the water, unlit and seen through the fog.
	var moss: SurfaceTool = MeshKit.begin()
	MeshKit.prism(moss, Vector3(0.0, 1.33, 0.0), 0.74, 0.5, 0.22, 8, Color.WHITE)
	for cap: int in 5:
		var angle: float = TAU * float(cap) / 5.0
		var at: Vector3 = Vector3(
			cos(angle) * 0.98, 0.35 + 0.16 * float(cap % 3), sin(angle) * 0.98
		)
		MeshKit.blob(moss, at, Vector3(0.24, 0.13, 0.24), Color.WHITE, Basis(), 8, 4)
	_glow_material = StandardMaterial3D.new()
	_glow_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_glow_material.disable_fog = true
	_glow_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_glow_material.albedo_color = Color(GLOW, 0.0)
	_glow = _crowd(moss.commit(), places, false)
	_glow.material_override = _glow_material
	_glow.visible = false
	add_child(_glow)


func _reeds() -> void:
	var tool: SurfaceTool = MeshKit.begin()
	for blade: int in 6:
		var angle: float = TAU * float(blade) / 6.0
		var lean: Vector3 = Vector3(cos(angle), 0.0, sin(angle)) * (0.12 + 0.05 * float(blade % 3))
		var tall: float = 1.1 + 0.28 * float((blade * 3) % 4)
		var foot: Vector3 = lean * 1.3
		MeshKit.tri(
			tool,
			foot + Vector3(-0.05, 0.0, 0.0),
			foot + Vector3(0.05, 0.0, 0.0),
			foot + lean * 2.0 + Vector3(0.0, tall, 0.0),
			REED.darkened(0.08 * float(blade % 3)),
			Vector3(0.0, 0.4, 1.0)
		)
		if blade % 3 == 0:
			var tip: Vector3 = foot + lean * 1.5 + Vector3(0.0, tall * 0.85, 0.0)
			MeshKit.prism(tool, tip, 0.07, 0.06, 0.32, 5, Color("7d5438"))
	var places: Array[Transform3D] = []
	var y: float = -20.0
	var index: int = 0
	while y < _river.length + 40.0:
		for side: float in [-1.0, 1.0]:
			index += 1
			if RiverScenery.hash_of(index * 13) < 0.3 or _is_kept_free(y, side):
				continue
			var out: float = 0.1 + RiverScenery.hash_of(index * 19) * 1.5
			var x: float = _river.center_at(y) + side * (_river.half_width_at(y) + out)
			var size: float = 0.9 + RiverScenery.hash_of(index * 23) * 0.8
			var turn: Basis = Basis(Vector3.UP, RiverScenery.hash_of(index) * TAU)
			places.append(
				Transform3D(
					turn.scaled(Vector3.ONE * size),
					RiverScenery.to_world(_river, Vector2(x, y), -0.15 + out * 0.2)
				)
			)
		y += REED_STEP
	_strew(MeshKit.commit(tool), places)


func _pads() -> void:
	var tool: SurfaceTool = MeshKit.begin()
	for pad: int in 3:
		var angle: float = TAU * float(pad) / 3.0
		var at: Vector3 = Vector3(cos(angle) * 0.55, 0.0, sin(angle) * 0.55)
		MeshKit.prism(tool, at, 0.44, 0.48, 0.04, 9, PAD.lightened(0.07 * float(pad)))
	MeshKit.prism(tool, Vector3(0.5, 0.05, 0.1), 0.06, 0.24, 0.2, 6, BLOSSOM)
	MeshKit.prism(tool, Vector3(0.5, 0.1, 0.1), 0.05, 0.1, 0.2, 5, LAMP)
	var places: Array[Transform3D] = []
	var y: float = 4.0
	var index: int = 0
	while y < _river.length + 30.0:
		index += 1
		var side: float = -1.0 if index % 2 == 0 else 1.0
		if not _is_kept_free(y, side) and RiverScenery.hash_of(index * 31) > 0.25:
			var inward: float = 0.5 + RiverScenery.hash_of(index * 37) * 1.3
			var x: float = _river.center_at(y) + side * (_river.half_width_at(y) - inward)
			var size: float = 0.8 + RiverScenery.hash_of(index * 43) * 0.7
			var turn: Basis = Basis(Vector3.UP, RiverScenery.hash_of(index * 3) * TAU)
			places.append(
				Transform3D(
					turn.scaled(Vector3(size, 1.0, size)),
					RiverScenery.to_world(_river, Vector2(x, y), 0.07)
				)
			)
		y += PAD_STEP * 0.5
	_strew(MeshKit.commit(tool), places)


func _lamps() -> void:
	var pole: SurfaceTool = MeshKit.begin()
	MeshKit.prism(pole, Vector3(0.0, -0.8, 0.0), 0.13, 0.09, 4.0, 6, TRUNK.darkened(0.1))
	MeshKit.box(pole, Vector3(-0.45, 3.05, 0.0), Vector3(1.0, 0.1, 0.1), TRUNK.darkened(0.1))
	MeshKit.prism(pole, Vector3(-0.85, 2.86, 0.0), 0.3, 0.06, 0.2, 6, Color("3d3a4a"))
	MeshKit.prism(pole, Vector3(-0.85, 2.3, 0.0), 0.24, 0.24, 0.07, 6, Color("3d3a4a"))
	var flame: SurfaceTool = MeshKit.begin()
	MeshKit.prism(flame, Vector3(-0.85, 2.36, 0.0), 0.19, 0.22, 0.5, 6, LAMP)
	var places: Array[Transform3D] = []
	var y: float = 2.0
	var index: int = 0
	while y < _river.length + 20.0:
		index += 1
		var side: float = 1.0 if index % 2 == 0 else -1.0
		var x: float = _river.center_at(y) + side * (_river.half_width_at(y) + 1.1)
		var turn: Basis = Basis(Vector3.UP, 0.0 if side > 0.0 else PI)
		turn = turn * Basis(Vector3.BACK, (RiverScenery.hash_of(index * 11) - 0.5) * 0.24)
		places.append(Transform3D(turn, RiverScenery.to_world(_river, Vector2(x, y), 0.4)))
		y += LAMP_STEP * 0.5
	var lamps: MultiMeshInstance3D = _crowd(MeshKit.commit(pole), places, true)
	poles = lamps.multimesh
	flames.clear()
	for place: Transform3D in places:
		flames.append(Transform3D(Basis.IDENTITY, place * Vector3(-0.85, 2.6, 0.0)))
	add_child(lamps)
	var light: StandardMaterial3D = StandardMaterial3D.new()
	light.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	light.albedo_color = LAMP.lightened(0.25)
	var lit: MultiMeshInstance3D = _crowd(flame.commit(), places, false)
	lit.material_override = light
	add_child(lit)


func _fireflies() -> CPUParticles3D:
	var flies: CPUParticles3D = CPUParticles3D.new()
	var dot: SphereMesh = SphereMesh.new()
	dot.radius = 0.05
	dot.height = 0.1
	dot.radial_segments = 5
	dot.rings = 3
	var paint: StandardMaterial3D = StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.albedo_color = Color("fff3a0")
	dot.material = paint
	flies.mesh = dot
	flies.amount = 130
	flies.lifetime = 7.0
	flies.preprocess = 7.0
	flies.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	flies.emission_box_extents = Vector3(16.0, 1.4, _river.length * 0.5)
	flies.position = Vector3(0.0, 2.2, -_river.length * 0.5)
	flies.direction = Vector3.UP
	flies.spread = 180.0
	flies.gravity = Vector3.ZERO
	flies.initial_velocity_min = 0.1
	flies.initial_velocity_max = 0.45
	flies.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var blink: Curve = Curve.new()
	for step: int in 7:
		blink.add_point(Vector2(float(step) / 6.0, 1.0 if step % 2 == 1 else 0.0))
	flies.scale_amount_curve = blink
	flies.speed_scale = 0.35 if Juice.reduced_motion else 1.0
	return flies


## The dock and the delivery dock stand on the left bank.
func _is_kept_free(y: float, side: float) -> bool:
	if side > 0.0:
		return false
	return (
		absf(y - River.DOCK_Y) < 9.0
		or absf(y - _river.finish_y() - FinishLine.DELIVERY_AHEAD) < 8.0
	)


static func crowd_of(mesh: Mesh, places: Array[Transform3D]) -> MultiMesh:
	var crowd: MultiMesh = MultiMesh.new()
	crowd.transform_format = MultiMesh.TRANSFORM_3D
	crowd.mesh = mesh
	crowd.instance_count = places.size()
	for index: int in places.size():
		crowd.set_instance_transform(index, places[index])
	return crowd


## Small things along the whole river, cut into pieces: only those near the boat are drawn.
func _strew(mesh: Mesh, places: Array[Transform3D]) -> void:
	var pieces: Dictionary[int, Array] = {}
	for place: Transform3D in places:
		var piece: int = floori(-place.origin.z / BankLife.PIECE)
		if not pieces.has(piece):
			var fresh: Array[Transform3D] = []
			pieces[piece] = fresh
		pieces[piece].append(place)
	for piece: int in pieces:
		var members: Array[Transform3D] = []
		members.assign(pieces[piece])
		var node: MultiMeshInstance3D = _crowd(mesh, members, false)
		node.visibility_range_end = BankLife.SIGHT_LOW if Look.is_low() else BankLife.SIGHT
		add_child(node)


static func _crowd(mesh: Mesh, places: Array[Transform3D], shadows: bool) -> MultiMeshInstance3D:
	var node: MultiMeshInstance3D = MultiMeshInstance3D.new()
	node.multimesh = crowd_of(mesh, places)
	if not shadows:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node
