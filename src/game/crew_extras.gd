class_name CrewExtras
extends Node3D
## The small signs around a head and on the clothes: stars of a knock, steam of anger, breath in
## the cold, water that runs off a swimmer, frost. Lives on the head of a CharacterModel.

const PUFFS: int = 4
const DRIPS: int = 5
const BREATH_SECONDS: float = 1.5
const FACE_LIGHT: float = 0.3

static var _mist: StandardMaterial3D
static var _person: ShaderMaterial

var _model: CharacterModel
var _time: float = 0.0
var _stars: Node3D
var _puffs: Array[MeshInstance3D] = []
var _drips: Array[Node3D] = []
var _paint: ShaderMaterial
var _painted: bool = false
var _chill: float = 0.0
var _anger: float = 0.0


func watch(model: CharacterModel) -> void:
	_model = model
	for node: Node in model.find_children("*", "MeshInstance3D", true, false):
		var part: MeshInstance3D = node
		if part.mesh != null and part.mesh.surface_get_material(0) == MeshKit.solid():
			part.set_surface_override_material(0, person())


## What people are made of: like everything else, but a face that looks at the camera is never
## black, whatever light there is (dark skin in an evening, with the sun behind it).
static func person() -> ShaderMaterial:
	if _person == null:
		_person = MeshKit.solid().duplicate()
		_person.set_shader_parameter("face_light", FACE_LIGHT)
	return _person


func show_state(mood: FaceModel.Mood, stunned: bool, delta: float) -> void:
	_time += delta
	_anger = move_toward(_anger, 1.0 if mood == FaceModel.Mood.ANGRY else 0.0, delta * 4.0)
	var frozen: bool = _model.cold or mood == FaceModel.Mood.COLD
	_chill = move_toward(_chill, 1.0 if frozen and not _model.is_duck else 0.0, delta * 0.5)
	_show_stars(stunned)
	_show_puffs()
	_show_drips()
	_soak()


## Out of the water a swimmer stays dark and shiny for a while and then dries. In the cold the
## nose and the hat turn white.
func _soak() -> void:
	var wet: float = _model.wetness()
	var needed: bool = wet > 0.0 or _chill > 0.0
	if needed:
		if _paint == null:
			_paint = person().duplicate()
		_paint.set_shader_parameter("wet", wet)
		_paint.set_shader_parameter("chill", _chill)
	if needed == _painted:
		return
	_painted = needed
	for node: Node in _model.find_children("*", "MeshInstance3D", true, false):
		var mesh: MeshInstance3D = node
		if not _puffs.has(mesh):
			mesh.material_override = _paint if needed else null


## Steam out of both ears when angry, small clouds of breath in front of the mouth in the cold.
func _show_puffs() -> void:
	var angry: bool = _anger > 0.3
	var shown: bool = angry or _chill > 0.4
	if not shown:
		for puff: MeshInstance3D in _puffs:
			puff.visible = false
		return
	if _puffs.is_empty():
		_make_puffs()
	for index: int in PUFFS:
		var puff: MeshInstance3D = _puffs[index]
		var side: float = -1.0 if index % 2 == 0 else 1.0
		if angry:
			var part: float = fmod(_time * 2.1 + float(index) * 0.25, 1.0)
			puff.visible = true
			puff.position = Vector3(side * (0.46 + part * 0.42), 0.05 + part * 0.2, 0.03)
			puff.scale = Vector3.ONE * (0.09 + part * 0.13) * (1.0 - smoothstep(0.6, 1.0, part))
		else:
			var part: float = fmod(_time / BREATH_SECONDS + float(index) * 0.08, 1.0)
			puff.visible = part < 0.75
			puff.position = Vector3(side * 0.03, -0.15 + part * 0.16, -0.5 - part * 0.55)
			puff.scale = Vector3.ONE * (0.04 + part * 0.12) * (1.0 - smoothstep(0.4, 0.75, part))
		if puff.scale.x < 0.004:
			puff.visible = false


## What steam and breath are made of.
static func mist() -> StandardMaterial3D:
	if _mist == null:
		_mist = StandardMaterial3D.new()
		_mist.albedo_color = Color(1.0, 1.0, 1.0, 0.42)
		_mist.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_mist.emission_enabled = true
		_mist.emission = Color(0.35, 0.38, 0.42)
	return _mist


func _make_puffs() -> void:
	for index: int in PUFFS:
		var ball: SphereMesh = SphereMesh.new()
		ball.radius = 1.0
		ball.height = 2.0
		ball.radial_segments = 12
		ball.rings = 6
		var puff: MeshInstance3D = MeshInstance3D.new()
		puff.mesh = ball
		puff.material_override = mist()
		puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		puff.visible = false
		add_child(puff)
		_puffs.append(puff)


## Drops that fall from the hat, chin and elbows of somebody who just came out of the water.
func _show_drips() -> void:
	var wet: float = _model.wetness()
	if wet <= 0.05:
		for drip: Node3D in _drips:
			drip.visible = false
		return
	if _drips.is_empty():
		for index: int in DRIPS:
			var tool: SurfaceTool = MeshKit.begin()
			MeshKit.blob(
				tool,
				Vector3.ZERO,
				Vector3(0.026, 0.05, 0.026),
				MeshKit.glossy(FaceModel.SWEAT, 0.95),
				Basis(),
				8,
				6
			)
			var drip: Node3D = MeshKit.instance(tool, false)
			add_child(drip)
			_drips.append(drip)
	for index: int in DRIPS:
		var part: float = fmod(_time * 1.3 + float(index) * 0.37, 1.0)
		var angle: float = float(index) * 2.4 + floorf(_time * 1.3 + float(index) * 0.37) * 1.1
		_drips[index].visible = part < 0.7 and float(index) < wet * float(DRIPS)
		_drips[index].position = Vector3(
			cos(angle) * 0.44, -0.05 - part * part * 1.9, sin(angle) * 0.42
		)


func _show_stars(stunned: bool) -> void:
	if not stunned:
		if _stars != null:
			_stars.visible = false
		return
	if _stars == null:
		_stars = _make_stars()
		add_child(_stars)
	_stars.visible = true
	_stars.rotation.y = _time * 5.0
	_stars.position.y = 0.62 + sin(_time * 6.0) * 0.04


func _make_stars() -> Node3D:
	var ring: Node3D = Node3D.new()
	var tool: SurfaceTool = MeshKit.begin()
	for star: int in 3:
		var angle: float = TAU * float(star) / 3.0
		var center: Vector3 = Vector3(cos(angle) * 0.42, float(star % 2) * 0.07, sin(angle) * 0.42)
		star(tool, center, 0.11, Color("ffd23f") if star != 1 else Color("fff6e0"))
	ring.add_child(MeshKit.instance(tool, false))
	return ring


## A flat five pointed star facing out of the ring, lit from both sides.
static func star(tool: SurfaceTool, center: Vector3, radius: float, color: Color) -> void:
	var out: Vector3 = Vector3(center.x, 0.0, center.z).normalized()
	var up: Vector3 = Vector3.UP
	var across: Vector3 = up.cross(out)
	for point: int in 10:
		var a: float = TAU * float(point) / 10.0
		var b: float = TAU * float(point + 1) / 10.0
		var ra: float = radius if point % 2 == 0 else radius * 0.45
		var rb: float = radius if point % 2 == 1 else radius * 0.45
		var pa: Vector3 = center + (up * cos(a) + across * sin(a)) * ra
		var pb: Vector3 = center + (up * cos(b) + across * sin(b)) * rb
		MeshKit.tri(tool, center, pa, pb, color, out)
		MeshKit.tri(tool, center, pa, pb, color.darkened(0.15), -out)


static func make_bucket() -> Node3D:
	var tool: SurfaceTool = MeshKit.begin()
	MeshKit.prism(tool, Vector3.ZERO, 0.17, 0.24, 0.34, 14, Color("9aa5b1"))
	MeshKit.prism(tool, Vector3(0.0, 0.3, 0.0), 0.255, 0.255, 0.06, 14, Color("e4572e"))
	MeshKit.prism(tool, Vector3(0.0, 0.345, 0.0), 0.2, 0.2, 0.02, 14, Color("48d6c9"))
	return MeshKit.instance(tool)
