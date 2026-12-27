class_name BoatStations
extends Node3D
## The tools of the four places on the boat (docs/stations.md): the tiller, the pump and the pole.
## Big, bright and in motion only while somebody uses them: a look at the boat tells who is where.
## Lives in the space of the boat; built with BoatModel.

const TILLER_PIVOT: Vector3 = Vector3(0.0, 0.82, 3.62)
const TILLER_LONG: float = 1.3
## How far the steering oar goes behind the boat (m), and how steep it lies (rad).
const SWEEP: float = 2.3
const SLOPE: float = 0.36
const BANDS: int = 7
const PUMP_HEIGHT: float = 0.98
const LEVER_HALF: float = 0.72
const POLE_LONG: float = 4.4
const POLE_LONGER: float = 5.8
const GRIP_COLOR: Color = Color("ffc93c")
const PUMP_COLOR: Color = Color("3d8fd1")
const RED: Color = Color("e4572e")
const CREAM: Color = Color("fff1d0")
const IRON: Color = Color("3d4148")
const WATER: Color = Color("bfeaf5")
## How fast a tool follows the hand.
const FOLLOW: float = 14.0

var pole_length: float = POLE_LONG

var _tiller: Node3D = Node3D.new()
var _lever: Node3D = Node3D.new()
var _pole: Node3D = Node3D.new()
var _helm: float = 0.0
var _stroke: float = 0.0
var _is_pumped: bool = false
var _is_poled: bool = false
## Water that comes out of the hose.
var _jet: Node3D


func build(levels: Dictionary) -> void:
	name = "Stations"
	pole_length = POLE_LONGER if Loose.number(levels, "boathook") > 0 else POLE_LONG
	# A steering oar over the stern: from behind the blade says which way it goes.
	var arm: SurfaceTool = MeshKit.begin()
	var astern: Basis = Basis(Vector3.RIGHT, PI * 0.5 + SLOPE)
	var grip: Vector3 = -astern.y * TILLER_LONG
	var length: float = TILLER_LONG + SWEEP
	MeshKit.prism_along(arm, grip, astern, Vector2(0.07, 0.06), length, BoatModel.WOOD)
	MeshKit.prism_along(arm, grip, astern, Vector2(0.09, 0.09), 0.5, GRIP_COLOR)
	MeshKit.box(arm, astern.y * SWEEP, Vector3(0.5, 0.95, 0.07), GRIP_COLOR, astern)
	MeshKit.box(arm, astern.y * (SWEEP + 0.3), Vector3(0.52, 0.3, 0.08), RED, astern)
	MeshKit.box(arm, Vector3(0.0, -0.06, 0.0), Vector3(0.24, 0.16, 0.2), IRON)
	_tiller.add_child(MeshKit.instance(arm))
	_tiller.position = TILLER_PIVOT
	add_child(_tiller)
	_build_pump(Loose.number(levels, "pump") > 0)
	var shaft: SurfaceTool = MeshKit.begin()
	var ahead: Basis = Basis(Vector3.RIGHT, -PI * 0.5)
	# Red and white, so nobody takes it for an oar.
	var part: float = pole_length / float(BANDS)
	for band: int in BANDS:
		var from: Vector3 = Vector3(0.0, 0.0, -part * float(band))
		var paint: Color = RED if band % 2 == 0 else CREAM
		MeshKit.prism_along(shaft, from, ahead, Vector2(0.075, 0.072), part, paint)
	MeshKit.prism_along(
		shaft, Vector3(0.0, 0.0, 0.2 - pole_length), ahead, Vector2(0.11, 0.05), 0.36, IRON
	)
	# The hook looks back along the shaft.
	MeshKit.box(shaft, Vector3(0.0, 0.17, 0.25 - pole_length), Vector3(0.08, 0.34, 0.08), IRON)
	_pole.add_child(MeshKit.instance(shaft))
	add_child(_pole)
	_lay_down(1.0)


func _build_pump(is_big: bool) -> void:
	var at: Vector3 = Vector3(Station.PUMP_AT.x, BoatModel.DECK_Y, -Station.PUMP_AT.y)
	var fat: float = 1.35 if is_big else 1.0
	var body: SurfaceTool = MeshKit.begin()
	MeshKit.prism(body, at, 0.17 * fat, 0.14 * fat, 0.62, 12, PUMP_COLOR)
	MeshKit.prism(body, at + Vector3(0.0, 0.6, 0.0), 0.16 * fat, 0.16 * fat, 0.07, 12, IRON)
	for side: float in [-1.0, 1.0]:
		MeshKit.box(body, at + Vector3(0.0, 0.78, side * 0.12), Vector3(0.09, 0.42, 0.05), IRON)
	# The hose hangs over the rail.
	MeshKit.prism_along(
		body,
		at + Vector3(0.1, 0.4, 0.0),
		Basis(Vector3.BACK, -PI * 0.5),
		Vector2(0.06, 0.06),
		1.35,
		IRON
	)
	add_child(MeshKit.instance(body))
	_build_jet(at + Vector3(1.45, 0.4, 0.0))
	var beam: SurfaceTool = MeshKit.begin()
	MeshKit.box(beam, Vector3.ZERO, Vector3(LEVER_HALF * 2.0, 0.08, 0.1), GRIP_COLOR)
	for side: float in [-1.0, 1.0]:
		MeshKit.box(beam, Vector3(side * LEVER_HALF, 0.0, 0.0), Vector3(0.1, 0.1, 0.5), RED)
	_lever.add_child(MeshKit.instance(beam))
	_lever.position = at + Vector3(0.0, PUMP_HEIGHT - BoatModel.DECK_Y, 0.0)
	add_child(_lever)


## Three pieces of an arc out of the hose, over the side.
func _build_jet(from: Vector3) -> void:
	var tool: SurfaceTool = MeshKit.begin()
	var at: Vector3 = Vector3.ZERO
	for piece: int in 5:
		var fall: float = -0.1 - 0.42 * float(piece)
		var way: Basis = Basis(Vector3.BACK, -PI * 0.5 + fall)
		MeshKit.prism_along(tool, at, way, Vector2(0.09, 0.1), 0.34, WATER)
		at += way.y * 0.32
	_jet = MeshKit.instance(tool, false)
	_jet.position = from
	_jet.visible = false
	add_child(_jet)


## Before the crew is posed: whoever is at a tool says so again below.
func begin(delta: float) -> void:
	if not _is_pumped:
		_lever.rotation.z = lerpf(_lever.rotation.z, 0.12, minf(delta * 5.0, 1.0))
		_jet.visible = false
	if not _is_poled:
		_lay_down(minf(delta * 6.0, 1.0))
	_is_pumped = false
	_is_poled = false


## way: -1 to 1, the way the boat should turn. The arm goes to the other side, like a real one.
func steer(way: float, delta: float) -> void:
	_helm = lerpf(_helm, way, minf(delta * FOLLOW, 1.0))
	_tiller.rotation.y = _helm * 0.5


## The grip of the tiller in the world.
func tiller_grip() -> Vector3:
	return _tiller.to_global(Vector3(0.0, sin(SLOPE), -cos(SLOPE)) * (TILLER_LONG - 0.2))


func tiller_way() -> Vector3:
	return _tiller.global_basis.x


## The lever goes up and down, once for all who are at it. is_wet: there is water to throw out.
func pump(delta: float, is_wet: bool) -> void:
	if _is_pumped:
		return
	_is_pumped = true
	_stroke = fmod(_stroke + delta * 2.0, 1.0)
	_lever.rotation.z = sin(_stroke * TAU) * 0.42
	_jet.visible = is_wet
	_jet.scale = Vector3.ONE * (0.75 + 0.35 * absf(sin(_stroke * TAU)))


## The end of the lever on a side (-1 or 1), and how far down it is, -1 to 1.
func lever_end(side: float) -> Vector3:
	return _lever.to_global(Vector3(side * LEVER_HALF, 0.04, 0.0))


func lever_low(side: float) -> float:
	return clampf(-_lever.rotation.z * side / 0.42, -1.0, 1.0)


## The pole in the hands (world), its tip toward a place.
func aim(hands: Vector3, tip: Vector3) -> void:
	_is_poled = true
	var way: Vector3 = tip - hands
	if way.length() < 0.1:
		return
	# The hands hold it a third of the way up, so there is something to push with.
	var back: Vector3 = hands - way.normalized() * pole_length * 0.28
	_pole.global_position = back
	_pole.look_at(back + way, Vector3.UP if absf(way.normalized().y) < 0.95 else Vector3.RIGHT)


## Along the rail at the bow, where everybody finds it.
func _lay_down(part: float) -> void:
	var rest: Transform3D = Transform3D(
		Basis(Vector3.UP, 0.12) * Basis(Vector3.RIGHT, 0.06), Vector3(1.05, 0.62, 0.5)
	)
	_pole.transform = _pole.transform.orthonormalized().interpolate_with(rest, part)
