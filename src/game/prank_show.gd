class_name PrankShow
extends Node3D
## The props of a prank (Pranks), as big as a joke has to be to read from the river camera: a hat
## that flies from head to head, a horn as long as an arm with rings of noise, stars around a head
## in a crate. Lives in the boat and moves with it.

const FLIGHT: float = 0.75
const HAT_BIG: float = 2.1
const HAT_HIGH: float = 1.7
const HORN_SECONDS: float = 1.25
const HORN_BIG: float = 1.7
const HORN_LENGTH: float = 0.76
const HEAD_ROOM: float = 0.55
const RINGS: int = 3
const STAR_SECONDS: float = 1.7
const STARS: int = 5
const GOLD: Color = Color("ffc93c")
const CREAM: Color = Color("fff6e0")

static var _air: StandardMaterial3D

var _hat: MeshInstance3D
var _hat_age: float = INF
var _horn: Node3D
var _horn_age: float = INF
var _rings: Array[MeshInstance3D] = []
var _stars: Node3D
var _star_age: float = INF
var _from: CharacterModel
var _to: CharacterModel
var _deaf: CharacterModel
var _blower: CharacterModel
var _dazed: CharacterModel


## Makes everything once behind the curtain, so that no prank costs a long frame.
func _ready() -> void:
	name = "PrankShow"
	_horn = _make_horn()
	add_child(_horn)
	for index: int in RINGS:
		var ring: MeshInstance3D = _make_ring()
		add_child(ring)
		_rings.append(ring)
	_stars = _make_stars()
	add_child(_stars)
	for prop: Node3D in _props():
		prop.visible = false


## A hat goes through the air from one head to another.
func fly_hat(hat: String, from: CharacterModel, to: CharacterModel) -> void:
	if _hat != null:
		_hat.queue_free()
	_hat = HatRack.loose(hat)
	add_child(_hat)
	_from = from
	_to = to
	_hat_age = 0.0


func blow(blower: CharacterModel, deaf: CharacterModel) -> void:
	_blower = blower
	_deaf = deaf
	_horn_age = 0.0


func daze(model: CharacterModel) -> void:
	_dazed = model
	_star_age = 0.0


func is_playing() -> bool:
	return minf(minf(_hat_age, _horn_age), _star_age) < INF


func _process(delta: float) -> void:
	if _hat_age < INF:
		_hat_age = _on_with(_hat_age, delta, FLIGHT, [_from, _to])
		_move_hat()
	if _horn_age < INF:
		_horn_age = _on_with(_horn_age, delta, HORN_SECONDS, [_blower, _deaf])
		_move_horn()
	if _star_age < INF:
		_star_age = _on_with(_star_age, delta, STAR_SECONDS, [_dazed])
		_move_stars()


## INF when it is over or the crew has changed under it.
static func _on_with(age: float, delta: float, seconds: float, who: Array) -> float:
	for model: Variant in who:
		if not is_instance_valid(model):
			return INF
	return age + delta if age + delta < seconds else INF


func _props() -> Array[Node3D]:
	var all: Array[Node3D] = [_horn, _stars]
	for ring: MeshInstance3D in _rings:
		all.append(ring)
	return all


func _move_hat() -> void:
	if _hat_age == INF:
		_hat.queue_free()
		_hat = null
		return
	var part: float = _hat_age / FLIGHT
	var arc: float = sin(part * PI)
	var size: float = 1.0 + (HAT_BIG - 1.0) * minf(arc * 1.4, 1.0)
	var way: Vector3 = _from.crown().lerp(_to.crown(), smoothstep(0.0, 1.0, part))
	_hat.global_position = way + Vector3.UP * (arc * HAT_HIGH - 0.45 * size)
	_hat.scale = Vector3.ONE * size
	_hat.rotation = Vector3(
		0.25 * arc, 0.0 if Juice.reduced_motion else part * TAU * 1.5, 0.3 * arc
	)


func _move_horn() -> void:
	_horn.visible = _horn_age < INF
	for index: int in RINGS:
		_rings[index].visible = false
	if _horn_age == INF:
		return
	var mouth: Vector3 = PhotoEye.face_of(_blower) + Vector3(0.0, 0.18, 0.0)
	var ear: Vector3 = _deaf.crown() - Vector3(0.0, 0.5, 0.0)
	if mouth.distance_to(ear) < 0.1:
		return
	var size: float = HORN_BIG * _bounce(_horn_age / 0.16)
	size *= 1.0 - smoothstep(HORN_SECONDS - 0.15, HORN_SECONDS, _horn_age)
	if _horn_age < 0.6 and not Juice.reduced_motion:
		size *= 1.0 + 0.07 * sin(_horn_age * 48.0)
	var way: Vector3 = (ear - mouth).normalized()
	# As long as there is room: the big end stands before the ear and leaves both faces free.
	var room: float = mouth.distance_to(ear) - HEAD_ROOM
	var long: float = clampf(room / HORN_LENGTH, 0.5, HORN_BIG)
	_horn.global_transform = Transform3D(Basis(), mouth).looking_at(ear)
	_horn.scale = Vector3(1.0, 1.0, long / HORN_BIG) * maxf(size, 0.01)
	for index: int in RINGS:
		var part: float = (_horn_age - 0.05 - 0.13 * float(index)) / 0.45
		if part <= 0.0 or part >= 1.0:
			continue
		_rings[index].visible = true
		var at: Vector3 = mouth + way * (0.9 + part * 1.3)
		_rings[index].global_transform = Transform3D(Basis(), at).looking_at(at + way)
		_rings[index].scale = Vector3.ONE * (0.35 + 0.75 * part)


func _move_stars() -> void:
	_stars.visible = _star_age < INF
	if _star_age == INF:
		return
	var size: float = _bounce(_star_age / 0.18)
	size *= 1.0 - smoothstep(STAR_SECONDS - 0.2, STAR_SECONDS, _star_age)
	_stars.global_position = _dazed.crown() + Vector3(0.0, 0.45, 0.0)
	_stars.rotation = Vector3(0.12, 0.0 if Juice.reduced_motion else _star_age * 5.0, 0.0)
	_stars.scale = Vector3.ONE * maxf(size, 0.01)


## 0 to 1 with a jump over it.
static func _bounce(part: float) -> float:
	var left: float = 1.0 - clampf(part, 0.0, 1.0)
	return 1.0 - left * left * (1.0 - 1.8 * clampf(part, 0.0, 1.0))


## Brass with a red ball, the big end looking along -z.
static func _make_horn() -> Node3D:
	var tool: SurfaceTool = MeshKit.begin()
	var along: Basis = Basis(Quaternion(Vector3.UP, Vector3.FORWARD))
	var brass: Color = MeshKit.glossy(GOLD, 0.7)
	MeshKit.prism_along(tool, Vector3.ZERO, along, Vector2(0.05, 0.08), 0.35, brass)
	MeshKit.prism_along(tool, Vector3(0.0, 0.0, -0.35), along, Vector2(0.08, 0.17), 0.22, brass)
	MeshKit.prism_along(tool, Vector3(0.0, 0.0, -0.57), along, Vector2(0.17, 0.33), 0.14, brass)
	MeshKit.prism_along(
		tool, Vector3(0.0, 0.0, -0.71), along, Vector2(0.35, 0.35), 0.05, GOLD.darkened(0.25)
	)
	MeshKit.prism_along(
		tool, Vector3(0.0, 0.0, -0.762), along, Vector2(0.28, 0.28), 0.005, Color("5a3416")
	)
	var ball: Color = MeshKit.glossy(Color("e4372e"), 0.6)
	MeshKit.blob(tool, Vector3(0.0, 0.0, 0.14), Vector3(0.17, 0.17, 0.2), ball, Basis(), 14, 10)
	return MeshKit.instance(tool, false)


static func _make_ring() -> MeshInstance3D:
	if _air == null:
		_air = StandardMaterial3D.new()
		_air.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_air.albedo_color = Color(CREAM, 0.85)
		_air.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var shape: TorusMesh = TorusMesh.new()
	shape.inner_radius = 0.42
	shape.outer_radius = 0.52
	shape.rings = 20
	shape.ring_segments = 6
	var ring: MeshInstance3D = MeshInstance3D.new()
	var tool: SurfaceTool = SurfaceTool.new()
	# Lying around z instead of y, so that looking_at points it.
	tool.append_from(shape, 0, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3.ZERO))
	ring.mesh = tool.commit()
	ring.material_override = _air
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return ring


static func _make_stars() -> Node3D:
	var tool: SurfaceTool = MeshKit.begin()
	for star: int in STARS:
		var angle: float = TAU * float(star) / float(STARS)
		var center: Vector3 = Vector3(cos(angle), 0.12 * float(star % 2), sin(angle)) * 0.82
		CrewExtras.star(tool, center, 0.24, GOLD if star % 2 == 0 else CREAM)
	return MeshKit.instance(tool, false)
