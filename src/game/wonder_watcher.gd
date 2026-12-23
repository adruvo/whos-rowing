class_name WonderWatcher
extends LegWonder
## The wonders that look at the boat, or at least hear it: heads that turn, a giant who sleeps,
## ghosts, a bell, a light over the fog.

const PLAYS: PackedStringArray = [
	"windmill",
	"duck",
	"snowman",
	"pumpkin",
	"bell",
	"ghosts",
	"totems",
	"beam",
	"giant",
]
const TOTEMS: int = 4


func _is_on_bank() -> bool:
	return id != "ghosts"


func _build() -> void:
	var rock: Color = _scenery.palette[5]
	match id:
		"windmill":
			_build_windmill()
		"duck", "snowman", "pumpkin":
			_build_watcher()
		"bell":
			_build_bell()
		"ghosts":
			for rower: int in 3:
				_ghostly(_add(WonderKit.ghost, _on_bank(LegWonders.SPAN_OUT)))
		"totems":
			_build_totems()
		"beam":
			_build_beam()
		"giant":
			var face: Node3D = _add(WonderKit.giant.bind(rock), _on_bank(9.0))
			_add(WonderKit.giant_lids.bind(rock), Transform3D.IDENTITY, face)


func _pose(boat: Vector3, ahead: float) -> void:
	match id:
		"windmill":
			_play_windmill()
		"duck", "snowman", "pumpkin":
			_play_watcher(boat)
		"bell":
			_play_bell()
		"ghosts":
			_play_ghosts(boat)
		"totems":
			_play_totems(boat, ahead)
		"beam":
			_parts[0].rotation.y = _time * 0.55
			if _cue(0, 0.0):
				sounded.emit(&"horn", 0.02)
		"giant":
			_play_giant()


## A sheep that got on a sail and does not know how to get off.
func _build_windmill() -> void:
	if _scenery.life.wheels.is_empty():
		return
	var sheep: MeshInstance3D = MeshInstance3D.new()
	var tool: SurfaceTool = MeshKit.begin()
	BankLife.sheep(tool)
	sheep.mesh = MeshKit.commit(tool)
	sheep.scale = Vector3.ONE * 1.9
	sheep.position = Vector3(0.5, 4.4, 0.6)
	_scenery.life.wheels[0].add_child(sheep)
	_parts.append(sheep)


## What only has a head to turn is part of the landmark already.
func _build_watcher() -> void:
	if id == "snowman":
		var arm: SurfaceTool = MeshKit.begin()
		MeshKit.prism(arm, Vector3.ZERO, 0.16, 0.08, 3.4, 8, Color("5a3f2c"))
		MeshKit.blob(arm, Vector3(0.0, 3.5, 0.0), Vector3(0.5, 0.6, 0.35), Color("d8412f"))
		var node: Node3D = WonderKit.node(arm, Vector3(0.5, 5.9, 1.7))
		_scenery.life.landmark.add_child(node)
		_parts.append(node)
	elif id == "pumpkin":
		var face: SurfaceTool = SurfaceTool.new()
		face.begin(Mesh.PRIMITIVE_TRIANGLES)
		for side: float in TWIN:
			MeshKit.prism_along(
				face,
				Vector3(3.52, 3.7, side * 1.2),
				Basis(Vector3.BACK, -PI * 0.5),
				Vector2(0.64, 0.64),
				0.34,
				Color("ffb52e")
			)
		MeshKit.box(face, Vector3(3.66, 1.9, 0.0), Vector3(0.4, 0.56, 2.72), Color("ffb52e"))
		var light: MeshInstance3D = WonderKit.lit(face, 2.4)
		_scenery.life.landmark.add_child(light)
		_parts.append(light)


func _build_bell() -> void:
	var tool: SurfaceTool = MeshKit.begin()
	var bronze: Color = MeshKit.glossy(Color("d9a13c"), 0.8)
	MeshKit.prism(tool, Vector3(0.0, -2.2, 0.0), 1.25, 0.7, 1.9, 16, bronze)
	MeshKit.prism(tool, Vector3(0.0, -2.35, 0.0), 1.4, 1.25, 0.2, 16, bronze)
	MeshKit.blob(tool, Vector3(0.0, -0.3, 0.0), Vector3(0.72, 0.4, 0.72), bronze)
	MeshKit.blob(tool, Vector3(0.0, -2.5, 0.0), Vector3(0.28, 0.32, 0.28), WonderKit.IRON)
	var bell: Node3D = WonderKit.node(tool, Vector3(2.7, 9.6, 4.6))
	_scenery.life.landmark.add_child(bell)
	_parts.append(bell)
	var beam: SurfaceTool = MeshKit.begin()
	MeshKit.box(beam, Vector3(2.4, 9.8, 4.6), Vector3(3.0, 0.3, 0.3), WonderKit.WOOD_DARK)
	_scenery.life.landmark.add_child(WonderKit.node(beam))


func _ghostly(node: Node3D) -> void:
	var tool: SurfaceTool = MeshKit.begin()
	WonderKit.ghost(tool)
	var ghost: MeshInstance3D = node
	ghost.mesh = tool.commit()
	ghost.material_override = WonderKit.glow(0, 0.85)
	ghost.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ghost.scale = Vector3.ONE * 1.5


## The big one has company: a row of them, and all have eyes that light up.
func _build_totems() -> void:
	var tall: ArrayMesh = Landmarks.new().build("totem", false)
	for index: int in TOTEMS:
		var bank: float = _side if index % 2 == 1 else -_side
		var node: MeshInstance3D = MeshInstance3D.new()
		node.mesh = tall
		node.transform = _on_bank(5.0, -14.0 + 11.0 * float(index), 0.0, bank)
		node.scale = Vector3.ONE * (0.72 + 0.1 * float(index % 3))
		_root.add_child(node)
		_parts.append(node)
		_eyes(node)
	_eyes(_scenery.life.landmark)
	_parts.append(_scenery.life.landmark)


func _eyes(totem: Node3D) -> void:
	var tool: SurfaceTool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for face: int in 4:
		for side: float in TWIN:
			MeshKit.blob(
				tool,
				Vector3(1.3, 1.82 + 2.3 * float(face), side * 0.5),
				Vector3(0.1, 0.2, 0.18),
				Color("ffd23a"),
				Basis(),
				8,
				6
			)
	var light: MeshInstance3D = WonderKit.lit(tool, 2.6)
	light.name = "Eyes"
	totem.add_child(light)


## The light of the tower goes round over the fog.
func _build_beam() -> void:
	var pivot: Node3D = Node3D.new()
	_scenery.life.landmark.add_child(pivot)
	pivot.position = Vector3(0.0, 11.4, 0.0)
	_parts.append(pivot)
	for way: int in 2:
		var tool: SurfaceTool = SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		for plane: int in 2:
			var wide: Vector3 = Vector3.UP if plane == 0 else Vector3.BACK
			_sheet(
				tool,
				[
					wide * -0.5,
					wide * 0.5,
					Vector3(62.0, -7.0, 0.0) + wide * 5.5,
					Vector3(62.0, -7.0, 0.0) - wide * 5.5
				]
			)
		var node: MeshInstance3D = _airy(tool, WonderKit.air(0, Color("ffe2a0"), 0.75))
		node.rotation.y = PI * float(way)
		pivot.add_child(node)


func _play_windmill() -> void:
	if _parts.is_empty():
		return
	# It keeps its feet down, whatever the sail does.
	var wheel: Node3D = _scenery.life.wheels[0]
	_parts[0].rotation = Vector3(-wheel.rotation.x, 0.3 * sin(_time * 3.0), 0.0)
	for call: int in 3:
		if _cue(call, 0.6 + 2.6 * float(call)):
			sounded.emit(&"bleat", 0.12)


## The head follows the boat, as far as a neck goes and then some.
func _play_watcher(boat: Vector3) -> void:
	var head: Node3D = _scenery.life.head
	var mark: Node3D = _scenery.life.landmark
	if head != null and boat != Vector3.ZERO and mark.is_inside_tree():
		var local: Vector3 = mark.to_local(boat) - head.position
		var turn: float = clampf(atan2(-local.z, local.x), -2.3, 2.3)
		head.rotation.y = lerp_angle(head.rotation.y, turn, 0.05)
		var down: float = atan2(-local.y - 1.0, Vector2(local.x, local.z).length())
		head.rotation.z = lerpf(head.rotation.z, -clampf(down, 0.0, 0.55), 0.05)
	if id == "duck":
		if _cue(0, 0.9) or _cue(1, 4.4):
			sounded.emit(&"quack_giant", 0.03)
			if head != null:
				head.scale = Vector3(1.0, 1.12, 1.0)
		if head != null:
			head.scale = head.scale.lerp(Vector3.ONE, 0.08)
	elif id == "snowman":
		_parts[0].rotation.x = 0.75 + (0.42 * sin(_time * 5.0) if _age > 0.3 else 0.5)
		if _cue(0, 0.6):
			sounded.emit(&"hooray", 0.2)
	elif id == "pumpkin":
		var laugh: float = absf(sin(_time * 8.0)) if _age > 0.8 and _age < 3.4 else 0.0
		mark.scale = Vector3(1.0 + 0.03 * laugh, 1.0 - 0.05 * laugh, 1.0 + 0.03 * laugh)
		_parts[0].visible = _age >= 0.0 or fmod(_time, 5.0) > 4.8
		if _cue(0, 0.8):
			sounded.emit(&"laugh", 0.04)


func _play_bell() -> void:
	var going: float = smoothstep(0.0, 1.2, _age) * (1.0 - smoothstep(9.0, 13.0, _age))
	_parts[0].rotation.x = 0.85 * going * sin(maxf(_age, 0.0) * PI / 0.9)
	for toll: int in 7:
		if _cue(toll, 0.45 + 1.8 * float(toll)):
			sounded.emit(&"church", 0.01)


## Three who row a wreck that goes nowhere. They leave it, row beside the boat for a while,
## on nothing but air, and fade.
func _play_ghosts(boat: Vector3) -> void:
	var home: Vector3 = _scenery.life.landmark.position - _root.position
	for index: int in _parts.size():
		var ghost: Node3D = _parts[index]
		var beat: float = _time * 3.2
		var part: float = float(index)
		var come: float = smoothstep(0.3 + 0.4 * part, 2.6 + 0.4 * part, _age)
		var gone: float = smoothstep(8.5 + 0.3 * part, 10.0 + 0.3 * part, _age)
		var seat: Vector3 = home + Vector3(1.6 * (part - 1.0), 2.4, 1.9 * (part - 1.0))
		var beside: Vector3 = boat - _root.position
		beside += Vector3(_side * (4.4 + 1.3 * part), 0.9, 0.8 - 3.6 * part)
		ghost.position = seat.lerp(beside, come)
		ghost.position.y += 3.0 * sin(come * PI) + 5.0 * gone + 0.2 * sin(beat * 0.5 + part)
		var way: Vector3 = boat - _root.position - ghost.position
		# They pull at oars nobody sees, all three together.
		ghost.rotation = Vector3(0.0, atan2(-way.z, way.x), 0.28 * sin(beat) * come)
		ghost.scale = Vector3.ONE * maxf(1.5 * (1.0 - gone), 0.01)
		ghost.visible = gone < 1.0
		if _cue(index, 0.4 + 0.7 * part):
			sounded.emit(&"wail", 0.12)


func _play_totems(boat: Vector3, ahead: float) -> void:
	for index: int in _parts.size():
		var totem: Node3D = _parts[index]
		var at: Vector3 = totem.global_position if totem.is_inside_tree() else totem.position
		var way: Vector3 = boat - at
		var size: Vector3 = totem.scale
		var turn: float = atan2(-way.z, way.x)
		if boat != Vector3.ZERO:
			# Stone turns in small jerks.
			turn = snappedf(turn, 0.09)
			totem.rotation.y = lerp_angle(totem.rotation.y, turn, 0.2)
			totem.scale = size
		var eyes: Node3D = totem.get_node_or_null(^"Eyes")
		if eyes != null:
			eyes.visible = _age > 0.35 * float(index) and fmod(_time + float(index), 4.0) > 0.16
	if _cue(0, 0.2) or (ahead < 0.0 and _cue(1, 1.0)):
		sounded.emit(&"stone", 0.05)


## Snores until the boat is there. Then one look, and back to sleep.
func _play_giant() -> void:
	var face: Node3D = _parts[0]
	var lids: Node3D = _parts[1]
	var awake: float = smoothstep(1.6, 1.9, _age) * (1.0 - smoothstep(6.5, 8.0, _age))
	var breath: float = sin(_time * 1.3) * (1.0 - awake)
	face.scale = Vector3(1.0 + 0.012 * breath, 1.0 + 0.02 * breath, 1.0)
	lids.position = Vector3(0.0, 7.0 + 0.9 * awake, 0.0)
	lids.rotation.z = 0.5 * awake
	if _cue(0, 0.1):
		sounded.emit(&"snore", 0.03)
	if _cue(1, 1.7):
		sounded.emit(&"stone", 0.05)
	if _cue(2, 7.4):
		sounded.emit(&"snore", 0.05)
