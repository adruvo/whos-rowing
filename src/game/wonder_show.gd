class_name WonderShow
extends LegWonder
## The wonders that put on a show: lanterns, melons, a choir, lights in the sky, a whale, fireworks
## and the arms of something big.

const PLAYS: PackedStringArray = [
	"lanterns",
	"catapult",
	"choir",
	"aurora",
	"whale",
	"balloons",
	"fireworks",
	"kraken",
]
const LANTERNS: int = 90
const SKY_LANTERNS: int = 34
const CHOIR: int = 21
const BALLOONS: int = 7
const SPARKS: int = 240
const ARMS: int = 5
const ARM_PIECES: int = 7

var _sparks: MultiMesh
var _next_burst: float = 0.0
var _bursts: int = 0


func _is_on_bank() -> bool:
	return id == "catapult" or id == "choir" or id == "kraken"


func _least_lead() -> float:
	return 23.0 if id == "whale" else LEAD


func _is_in_the_sky() -> bool:
	return id == "aurora" or id == "balloons" or id == "fireworks"


func _build() -> void:
	match id:
		"lanterns":
			_build_lanterns()
		"catapult":
			var frame: Node3D = _add(WonderKit.catapult, _on_bank(7.0))
			_add(WonderKit.catapult_arm, Transform3D.IDENTITY, frame).position.y = 4.4
			_add(WonderKit.melon)
		"choir":
			_build_choir()
		"aurora":
			_build_aurora()
		"whale":
			_add(WonderKit.whale)
		"balloons":
			_build_balloons()
		"fireworks":
			_build_fireworks()
		"kraken":
			_build_kraken()


func _pose(boat: Vector3, _ahead: float) -> void:
	match id:
		"catapult":
			_play_catapult(boat)
		"choir":
			_play_choir()
		"aurora":
			_play_aurora(boat)
		"whale":
			_play_whale()
		"balloons":
			_play_balloons()
		"fireworks":
			_play_fireworks(boat)
		"kraken":
			_play_kraken(boat)


## Lights on the water along both banks as far as one sees, and others that climb.
func _build_lanterns() -> void:
	var places: Array[Transform3D] = []
	var customs: Array[Color] = []
	for index: int in LANTERNS + SKY_LANTERNS:
		var dice: float = RiverScenery.hash_of(index * 31 + 7)
		var climbs: bool = index >= LANTERNS
		var y: float = _y + (dice - 0.5) * 120.0
		var bank: float = 1.0 if index % 2 == 0 else -1.0
		var out: float = 0.8 + 1.7 * RiverScenery.hash_of(index * 17)
		if climbs:
			out = -4.0 - 12.0 * RiverScenery.hash_of(index * 17)
		var x: float = _river.center_at(y) + bank * (_river.half_width_at(y) - out)
		var at: Vector3 = RiverScenery.to_world(_river, Vector2(x, y), 1.2 if climbs else 0.05)
		var size: float = 1.5 if climbs else 1.0 + 0.4 * dice
		places.append(Transform3D(Basis().scaled(Vector3.ONE * size), at - _root.position))
		customs.append(Color(RiverScenery.hash_of(index * 5), 1.0 if climbs else 0.0, 26.0))
	_crowd(WonderKit.lantern, places, customs, WonderKit.glow(1, 1.6))


func _crowd(
	builder: Callable, places: Array[Transform3D], customs: Array[Color], paint: Material
) -> MultiMesh:
	var tool: SurfaceTool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	builder.call(tool)
	var crowd: MultiMesh = MultiMesh.new()
	crowd.transform_format = MultiMesh.TRANSFORM_3D
	crowd.use_colors = true
	crowd.use_custom_data = true
	crowd.mesh = tool.commit()
	crowd.instance_count = places.size()
	for index: int in places.size():
		crowd.set_instance_transform(index, places[index])
		crowd.set_instance_color(index, Color.WHITE)
		crowd.set_instance_custom_data(index, customs[index])
	var node: MultiMeshInstance3D = MultiMeshInstance3D.new()
	node.multimesh = crowd
	node.material_override = paint
	node.extra_cull_margin = 30.0
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_root.add_child(node)
	_parts.append(node)
	return crowd


## Rows of penguins on a stand of ice who sing when a boat comes.
func _build_choir() -> void:
	var stand: Transform3D = _on_bank(2.6, 0.0, 0.45)
	var ice: Callable = func(tool: SurfaceTool) -> void:
		for row: int in 3:
			MeshKit.box(
				tool,
				Vector3(-1.5 * float(row), 0.1 + 0.55 * float(row), 0.0),
				Vector3(1.6, 1.5 + 0.55 * float(row), 11.2),
				Color("dcebf6")
			)
	_add(ice, stand)
	for bird: int in CHOIR:
		var node: MeshInstance3D = ActFigures.part("penguin")
		node.visibility_range_end = 90.0
		_parts[0].add_child(node)
		node.scale = Vector3.ONE * 1.8
		_parts.append(node)


func _build_aurora() -> void:
	for curtain: int in 3:
		var tool: SurfaceTool = SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		var parts: int = 40
		for part: int in parts:
			var left: float = float(part) / float(parts)
			var right: float = float(part + 1) / float(parts)
			var low: float = 9.0 + 8.0 * float(curtain)
			var ends: Array[Vector2] = [
				Vector2(left, 0.0), Vector2(right, 0.0), Vector2(right, 1.0), Vector2(left, 1.0)
			]
			for index: int in [0, 1, 2, 0, 2, 3]:
				var uv: Vector2 = ends[index]
				tool.set_uv(uv)
				tool.add_vertex(Vector3((uv.x - 0.5) * 240.0, low + uv.y * 52.0, uv.y * 12.0))
		var tint: Color = Color("4dffa8") if curtain != 1 else Color("4fd8ff")
		var node: MeshInstance3D = _airy(tool, WonderKit.air(2, tint, 0.85))
		_root.add_child(node)
		_parts.append(node)


func _build_balloons() -> void:
	var tool: SurfaceTool = MeshKit.begin()
	WonderKit.balloon(tool)
	var shape: ArrayMesh = MeshKit.commit(tool)
	var tints: PackedColorArray = [
		Color("e8503a"), Color("f2b134"), Color("3f9fd0"), Color("8a5fd0"), Color("58ad4a")
	]
	for index: int in BALLOONS:
		var node: MultiMeshInstance3D = MultiMeshInstance3D.new()
		node.multimesh = MultiMesh.new()
		node.multimesh.transform_format = MultiMesh.TRANSFORM_3D
		node.multimesh.use_colors = true
		node.multimesh.mesh = shape
		node.multimesh.instance_count = 1
		node.multimesh.set_instance_transform(0, Transform3D.IDENTITY)
		node.multimesh.set_instance_color(0, tints[index % tints.size()])
		_root.add_child(node)
		_parts.append(node)


func _build_fireworks() -> void:
	var places: Array[Transform3D] = []
	var customs: Array[Color] = []
	for index: int in SPARKS:
		places.append(Transform3D(Basis(), Vector3(0.0, -40.0, 0.0)))
		customs.append(Color(0.0, 0.0, 0.0, -100.0))
	var spark: Callable = func(tool: SurfaceTool) -> void:
		MeshKit.blob(tool, Vector3.ZERO, Vector3.ONE * 0.46, Color.WHITE, Basis(), 5, 4)
	_sparks = _crowd(spark, places, customs, WonderKit.glow(2, 1.9))


func _build_kraken() -> void:
	var tool: SurfaceTool = MeshKit.begin()
	WonderKit.tentacle(tool)
	var shape: ArrayMesh = MeshKit.commit(tool)
	for arm: int in ARMS * ARM_PIECES:
		var node: MeshInstance3D = MeshInstance3D.new()
		node.mesh = shape
		_root.add_child(node)
		_parts.append(node)
	var dinghy: Callable = func(boat: SurfaceTool) -> void:
		MeshKit.blob(boat, Vector3.ZERO, Vector3(0.75, 0.5, 1.7), WonderKit.WOOD, Basis(), 12, 8)
		MeshKit.box(boat, Vector3(0.0, 0.36, 0.0), Vector3(1.2, 0.12, 2.4), WonderKit.WOOD_DARK)
	_add(dinghy)


## The lights are far away: they stay before the bow for the whole leg.
func _play_aurora(boat: Vector3) -> void:
	if boat == Vector3.ZERO:
		return
	for curtain: int in _parts.size():
		_parts[curtain].position = Vector3(
			boat.x - _root.position.x + 24.0 * (float(curtain) - 1.0),
			boat.y - _root.position.y,
			boat.z - _root.position.z - 130.0 - 24.0 * float(curtain)
		)


## Three melons, each closer.
func _play_catapult(boat: Vector3) -> void:
	var arm: Node3D = _parts[1]
	var fruit: Node3D = _parts[2]
	var turn: float = maxf(_age - 0.4, 0.0)
	var shot: int = int(turn / 2.4)
	var t: float = fmod(turn, 2.4)
	if _age < 0.4 or shot > 2:
		arm.rotation.z = 1.25
		fruit.visible = false
		return
	arm.rotation.z = (
		lerpf(1.25, -0.35, smoothstep(0.0, 0.16, t))
		if t < 0.9
		else lerpf(-0.35, 1.25, smoothstep(0.9, 2.2, t))
	)
	var frame: Transform3D = _parts[0].transform
	var from: Vector3 = frame * Vector3(1.5, 9.4, 0.0)
	var aim: float = boat.x - _root.position.x - _side * (5.5 - 1.2 * float(shot))
	# Always before the bow, where everybody sees it and nobody is hit.
	var before: float = boat.z - _root.position.z - 13.0 + 2.5 * float(shot)
	var target: Vector3 = Vector3(clampf(aim, -_half + 1.5, _half - 1.5), 0.0, before)
	var way: float = clampf((t - 0.12) / 1.25, 0.0, 1.0)
	fruit.visible = way > 0.0 and way < 1.0
	fruit.position = from.lerp(target, way) + Vector3.UP * 6.0 * 4.0 * way * (1.0 - way)
	fruit.rotation = Vector3(way * 9.0, 0.0, way * 7.0)
	if _cue(shot * 2, 0.42 + 2.4 * float(shot)):
		sounded.emit(&"boing_low", 0.1)
		sounded.emit(&"swish", 0.1)
	if _cue(shot * 2 + 1, 0.4 + 1.37 + 2.4 * float(shot)):
		_splash(_root.position + target, 1.5)
		sounded.emit(&"splash_mid", 0.12)


func _play_choir() -> void:
	var singing: float = float(_age > 0.6 and _age < 9.0)
	for bird: int in CHOIR:
		var row: int = bird / 7
		var line: float = float(bird % 7) - 3.0
		var node: Node3D = _parts[1 + bird]
		var beat: float = _time * 4.6
		var sway: float = sin(beat * 0.5 + (0.0 if row % 2 == 0 else PI)) * singing
		node.position = Vector3(
			-1.5 * float(row),
			0.85 + 0.82 * float(row) + 0.12 * absf(sin(beat)) * singing,
			line * 1.55
		)
		node.rotation = Vector3(0.22 * singing * absf(sin(beat)), -PI * 0.5, sway * 0.2)
	for bar: int in 2:
		if _cue(bar, 0.6 + 4.0 * float(bar)):
			sounded.emit(&"choir", 0.0)


## Out of the river beside the boat's way, over on its side, and gone.
func _play_whale() -> void:
	var whale: Node3D = _parts[0]
	var t: float = (_age - 1.0) / 2.6
	whale.visible = t > 0.0 and t < 1.0
	if t > 0.0 and t < 1.0:
		var x: float = _side * (_half - 2.6)
		whale.position = Vector3(x - _side * 1.2 * t, -5.4 + 40.0 * t * (1.0 - t), 9.0 - 17.0 * t)
		whale.rotation = Vector3(
			0.0, PI * 0.5 + _side * 0.25, lerpf(1.15, -1.05, smoothstep(0.1, 0.9, t))
		)
		whale.rotate_object_local(Vector3.RIGHT, _side * 0.9 * t)
		whale.scale = Vector3.ONE * 1.25
	if _cue(0, 0.0):
		sounded.emit(&"whale", 0.0)
	if _cue(1, 1.1):
		_splash(_root.position + Vector3(_side * (_half - 2.6), 0.0, 6.0), 3.6)
		sounded.emit(&"splash_big", 0.05)
	if _cue(2, 3.0):
		for ring: int in 3:
			_splash(
				_root.position + Vector3(_side * (_half - 3.6), 0.0, -4.0 - 2.4 * float(ring)), 4.6
			)
		sounded.emit(&"splash_huge", 0.05)


func _play_balloons() -> void:
	for index: int in _parts.size():
		var dice: float = RiverScenery.hash_of(index * 41 + 3)
		var bank: float = 1.0 if index % 2 == 0 else -1.0
		# The first one has come down for a look, the others fly on ahead.
		var up: float = 2.2 if index == 0 else 4.0 + 1.5 * float(index) + 2.0 * dice
		_parts[index].position = Vector3(
			(
				bank * (_half + 1.0 + 9.0 * RiverScenery.hash_of(index * 13))
				+ 1.6 * sin(_time * 0.13 + dice * 9.0)
			),
			up + 1.2 * sin(_time * 0.3 + dice * 20.0),
			-2.0 - 13.0 * float(index)
		)
		_parts[index].rotation.y = dice * 6.0 + _time * 0.05
	if _cue(0, 0.5) or _cue(1, 4.0):
		sounded.emit(&"burner", 0.08)


## Over the river some way before the bow, wherever the boat is by then.
func _play_fireworks(boat: Vector3) -> void:
	if _age < 0.5 or _age > 22.0 or _time < _next_burst:
		return
	_next_burst = _time + 0.6 + 0.3 * RiverScenery.hash_of(_bursts * 7)
	var colors: PackedColorArray = [
		Color("ff5a48"), Color("ffd24a"), Color("5ad0ff"), Color("b57aff"), Color("7dff8a")
	]
	var tint: Color = colors[_bursts % colors.size()]
	var many: int = SPARKS / 3
	var middle: Vector3 = Vector3(
		boat.x - _root.position.x + (RiverScenery.hash_of(_bursts * 13) - 0.5) * 38.0,
		12.0 + 6.0 * RiverScenery.hash_of(_bursts * 17),
		boat.z - _root.position.z - 50.0 - 14.0 * RiverScenery.hash_of(_bursts * 23)
	)
	for index: int in many:
		var spark: int = (_bursts % 3) * many + index
		var up: float = 1.0 - 2.0 * (float(index) + 0.5) / float(many)
		var turn: float = float(index) * 2.39996
		var flat: float = sqrt(1.0 - up * up)
		var way: Vector3 = Vector3(cos(turn) * flat, up, sin(turn) * flat) * 17.0
		_sparks.set_instance_transform(spark, Transform3D(Basis(), middle))
		_sparks.set_instance_color(spark, tint if index % 5 != 0 else Color.WHITE)
		_sparks.set_instance_custom_data(spark, Color(way.x, way.y, way.z, WaterShape.clock))
	_bursts += 1
	sounded.emit(&"firework", 0.12)


## Arms as thick as trees come up along both banks. One has somebody's boat.
func _play_kraken(boat: Vector3) -> void:
	for arm: int in ARMS:
		var bank: float = 1.0 if arm % 2 == 0 else -1.0
		var along: float = 10.0 - 6.5 * float(arm)
		var y: float = _y - along
		var up: float = smoothstep(0.3 + 0.4 * float(arm), 1.7 + 0.4 * float(arm), _age)
		up *= 1.0 - smoothstep(17.0, 20.0, _age)
		var x: float = _river.center_at(y) + bank * (_river.half_width_at(y) + 0.4)
		var at: Vector3 = Vector3(x - _root.position.x, -10.5 + 10.0 * up, along)
		var basis: Basis = Basis(Vector3.UP, PI if bank > 0.0 else 0.0)
		for piece: int in ARM_PIECES:
			var part: float = float(piece) / float(ARM_PIECES)
			var bend: float = 0.05 + 0.16 * part + 0.13 * sin(_time * 1.5 + part * 3.0 + float(arm))
			var node: Node3D = _parts[arm * ARM_PIECES + piece]
			node.visible = up > 0.01
			var thick: float = 1.75 * (1.0 - 0.78 * part)
			node.transform = Transform3D(basis.scaled_local(Vector3(thick, 1.5, thick)), at)
			at += basis.y * 1.45
			basis = (
				basis * Basis(Vector3.BACK, -bend) * Basis(Vector3.RIGHT, 0.1 * sin(_time + part))
			)
		if arm == 1:
			var catch: Node3D = _parts[ARMS * ARM_PIECES]
			catch.visible = up > 0.01
			catch.transform = Transform3D(basis * Basis(Vector3.BACK, 1.2), at)
		if _cue(arm, 0.4 + 0.4 * float(arm)):
			_splash(_root.position + Vector3(x - _root.position.x - bank, 0.0, along), 1.7)
			sounded.emit(&"splash_mid", 0.15)
	if _cue(ARMS, 0.6):
		sounded.emit(&"monster", 0.03)
	if boat == Vector3.ZERO:
		return
