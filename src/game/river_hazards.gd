class_name RiverHazards
extends Node3D
## What moves in the water of the newer rivers: doors of drifting ice that shut and open
## again, and whirlpools that turn. Both follow the clock of the leg, so the host and every
## guest see the same door at the same moment.

const FLOE_TOP: float = 0.32
const WHIRL_RINGS: int = 4
## Turns of the drawn water per second at the eye of a whirlpool.
const WHIRL_SPIN: float = 0.35
## The edge of the pull: a ring of foam dashes where River.water_velocity starts to pull,
## and water that darkens toward the eye inside it.
const ZONE_DASHES: int = 18
const ZONE_RIM: float = 0.6
const ZONE_SEGMENTS: int = 48
## Door lamps: red shut, green open, blinking amber for the last seconds before a change.
const LAMP_OPEN: Color = Color("5fe08a")
const LAMP_SHUT: Color = Color("ff5a4f")
const LAMP_SOON: Color = Color("ffc94a")
const LAMP_WARN_TICKS: float = 45.0
## The bell rings for an opening door this far ahead of the boat (m).
const BELL_REACH: float = 45.0

var _river: River
var _floes: MultiMesh
var _floe_slots: PackedInt32Array = PackedInt32Array()
var _whirls: Array[Node3D] = []
var _clock: float = 0.0
var _lamps: Array[StandardMaterial3D] = []
var _was_open: Array[bool] = []


func build(river: River, palette: PackedColorArray) -> void:
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	_river = river
	_whirls.clear()
	_lamps.clear()
	_was_open.clear()
	_floes = null
	_clock = 0.0
	if not river.floe_gates.is_empty():
		_build_floes()
		for gate: int in river.floe_gates.size():
			_build_lamps(gate)
	for whirl: Vector4 in river.whirls:
		_build_whirl(whirl, palette)


## Moves the floes, lights the door lamps and turns the whirlpools. tick: the leg's tick from
## the snapshot, boat_y: how far down the river the boat is.
func update(tick: int, delta: float, boat_y: float = -INF) -> void:
	if _river == null:
		return
	var target: float = float(tick)
	_clock += delta * float(LegSim.TICKS_PER_SECOND)
	if absf(_clock - target) > 6.0:
		_clock = target
	else:
		_clock = lerpf(_clock, target, minf(delta * 4.0, 1.0))
	_river.clock = _clock
	if _floes != null:
		_place_floes()
		_light_lamps(boat_y)
	var calm: bool = Juice.reduced_motion
	for index: int in _whirls.size():
		var whirl: Vector4 = _river.whirls[index]
		var speed: float = whirl.w * TAU * WHIRL_SPIN * (0.3 if calm else 1.0)
		_whirls[index].rotation.y -= speed * delta


## Every gate gets room for the most floes it ever shows; floes not in use shrink away.
func _build_floes() -> void:
	var tool: SurfaceTool = MeshKit.begin()
	var ice: Color = Color("e9f6fd")
	MeshKit.prism(tool, Vector3(0.0, -0.5, 0.0), 1.0, 0.92, 0.5 + FLOE_TOP, 7, ice)
	MeshKit.prism(
		tool, Vector3(0.18, FLOE_TOP - 0.02, -0.1), 0.55, 0.3, 0.16, 5, Color("cbe8f7"), 0.4
	)
	_floe_slots.clear()
	var total: int = 0
	for gate: int in _river.floe_gates.size():
		_floe_slots.append(total)
		total += _most_floes(gate)
	_floe_slots.append(total)
	_floes = MultiMesh.new()
	_floes.transform_format = MultiMesh.TRANSFORM_3D
	_floes.mesh = MeshKit.commit(tool)
	_floes.instance_count = total
	var node: MultiMeshInstance3D = MultiMeshInstance3D.new()
	node.multimesh = _floes
	add_child(node)
	_place_floes()


func _most_floes(gate: int) -> int:
	var data: Vector4 = _river.floe_gates[gate]
	var half: float = _river.half_width_at(data.x) + River.FLOE_RADIUS
	return 2 * (ceili((half + absf(data.y)) / (River.FLOE_RADIUS * 1.9)) + 1)


func _place_floes() -> void:
	for gate: int in _river.floe_gates.size():
		var data: Vector4 = _river.floe_gates[gate]
		var floes: PackedVector3Array = _river.floes_near(data.x, 0.01)
		var first: int = _floe_slots[gate]
		var room: int = _floe_slots[gate + 1] - first
		for index: int in room:
			var at: Transform3D = Transform3D(
				Basis.IDENTITY.scaled(Vector3.ONE * 0.001), Vector3.ZERO
			)
			if index < floes.size():
				var floe: Vector3 = floes[index]
				var turn: float = RiverScenery.hash_of(gate * 31 + index) * TAU
				var size: Vector3 = Vector3(floe.z, 1.0, floe.z * 0.92)
				at = Transform3D(
					Basis(Vector3.UP, turn).scaled(size),
					RiverScenery.to_world(_river, Vector2(floe.x, floe.y))
				)
			_floes.set_instance_transform(first + index, at)


## Rings of foam that turn around a dark eye.
func _build_whirl(whirl: Vector4, palette: PackedColorArray) -> void:
	var pivot: Node3D = Node3D.new()
	pivot.position = RiverScenery.to_world(_river, Vector2(whirl.x, whirl.y), 0.06)
	var tool: SurfaceTool = MeshKit.begin()
	var deep: Color = palette[0].darkened(0.35)
	MeshKit.prism(tool, Vector3(0.0, -0.02, 0.0), whirl.z * 0.22, whirl.z * 0.22, 0.02, 14, deep)
	for ring: int in WHIRL_RINGS:
		var radius: float = whirl.z * (0.3 + 0.62 * float(ring) / float(WHIRL_RINGS - 1))
		var pieces: int = 7 + ring * 3
		for piece: int in pieces:
			var angle: float = TAU * float(piece) / float(pieces) + float(ring) * 0.7
			# Each streak bends inward like water that runs down a drain.
			var at: Vector3 = Vector3(cos(angle), 0.0, sin(angle)) * radius
			var along: Basis = Basis(Vector3.UP, -angle - whirl.w * 0.35)
			MeshKit.blob(
				tool,
				at,
				Vector3(0.12, 0.03, 0.55 + 0.25 * float(ring)),
				Color(1.0, 1.0, 1.0).darkened(0.06 * float(ring % 2)),
				along,
				6,
				3
			)
	var streaks: MeshInstance3D = MeshKit.instance(tool, false)
	# The streaks lie on the shade of the pull zone, both above the waves.
	streaks.position.y = 0.12
	pivot.add_child(streaks)
	pivot.add_child(_pull_zone(whirl.z, palette[0]))
	add_child(pivot)
	_whirls.append(pivot)


## How far the whirlpool pulls (River.water_velocity works inside whirl.z): the water
## darkens softly toward the eye, and a dashed foam ring that turns with it marks the edge.
static func _pull_zone(radius: float, water: Color) -> MeshInstance3D:
	var tool: SurfaceTool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var deep: Color = water.darkened(0.55)
	# Shade: alpha from the eye outward, gone at the rim.
	var rings: PackedFloat32Array = PackedFloat32Array([0.0, 0.45, 0.8, 1.0])
	var alphas: PackedFloat32Array = PackedFloat32Array([0.6, 0.42, 0.25, 0.0])
	for ring: int in rings.size() - 1:
		for piece: int in ZONE_SEGMENTS:
			var a0: float = TAU * float(piece) / float(ZONE_SEGMENTS)
			var a1: float = TAU * float(piece + 1) / float(ZONE_SEGMENTS)
			_quad(
				tool,
				Vector2(radius * rings[ring], radius * rings[ring + 1]),
				Vector2(a0, a1),
				Color(deep, alphas[ring]),
				Color(deep, alphas[ring + 1]),
				0.0
			)
	# The rim: curved dashes, a little above the shade.
	var foam: Color = Color(1.0, 1.0, 1.0, 0.85)
	var span: float = TAU / float(ZONE_DASHES) * 0.55
	for dash: int in ZONE_DASHES:
		var start: float = TAU * float(dash) / float(ZONE_DASHES)
		for part: int in 3:
			_quad(
				tool,
				Vector2(radius - ZONE_RIM * 0.5, radius + ZONE_RIM * 0.5),
				Vector2(start + span * float(part) / 3.0, start + span * float(part + 1) / 3.0),
				foam,
				foam,
				0.03
			)
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	var node: MeshInstance3D = MeshInstance3D.new()
	node.name = "PullZone"
	node.mesh = tool.commit()
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Above the highest wave of the water shader, so the waves never cover it.
	node.position.y = 0.08
	return node


## One piece of a flat ring: radii (inner, outer), angles (from, to).
static func _quad(
	tool: SurfaceTool, radii: Vector2, angles: Vector2, inner: Color, outer: Color, lift: float
) -> void:
	var corners: Array[Vector3] = [
		Vector3(cos(angles.x) * radii.x, lift, sin(angles.x) * radii.x),
		Vector3(cos(angles.x) * radii.y, lift, sin(angles.x) * radii.y),
		Vector3(cos(angles.y) * radii.y, lift, sin(angles.y) * radii.y),
		Vector3(cos(angles.y) * radii.x, lift, sin(angles.y) * radii.x),
	]
	var colors: Array[Color] = [inner, outer, outer, inner]
	for index: int in [0, 1, 2, 0, 2, 3]:
		tool.set_color(colors[index])
		tool.set_normal(Vector3.UP)
		tool.add_vertex(corners[index])


## A post with a lamp on each bank: the door is read from far away, before its ice is.
func _build_lamps(gate: int) -> void:
	var data: Vector4 = _river.floe_gates[gate]
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.emission_enabled = true
	material.emission_energy_multiplier = 2.2
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var lamp: SphereMesh = SphereMesh.new()
	lamp.radius = 0.5
	lamp.height = 1.0
	lamp.radial_segments = 10
	lamp.rings = 6
	var tool: SurfaceTool = MeshKit.begin()
	MeshKit.prism(tool, Vector3.ZERO, 0.16, 0.12, 1.5, 6, Color("5b4636"))
	MeshKit.prism(tool, Vector3(0.0, 1.45, 0.0), 0.42, 0.36, 0.12, 6, Color("2f3a44"))
	var post: Mesh = MeshKit.commit(tool)
	for side: float in [-1.0, 1.0]:
		var x: float = _river.center_at(data.x) + side * (_river.half_width_at(data.x) + 0.4)
		var at: Vector3 = RiverScenery.to_world(_river, Vector2(x, data.x), 0.0)
		var pole: MeshInstance3D = MeshInstance3D.new()
		pole.mesh = post
		pole.position = at
		add_child(pole)
		var bulb: MeshInstance3D = MeshInstance3D.new()
		bulb.mesh = lamp
		bulb.material_override = material
		bulb.position = at + Vector3(0.0, 1.95, 0.0)
		add_child(bulb)
	_lamps.append(material)
	_was_open.append(_river.floe_open(gate, _clock))


func _light_lamps(boat_y: float) -> void:
	var blink: bool = fmod(_clock, 12.0) < 6.0
	for gate: int in _lamps.size():
		var open: bool = _river.floe_open(gate, _clock)
		var soon: bool = _river.floe_open(gate, _clock + LAMP_WARN_TICKS) != open
		var color: Color = LAMP_OPEN if open else LAMP_SHUT
		if soon and (blink or Juice.reduced_motion or Juice.calm_flashes):
			color = LAMP_SOON
		_lamps[gate].albedo_color = color
		_lamps[gate].emission = color
		var ahead: float = _river.floe_gates[gate].x - boat_y
		if open and not _was_open[gate] and ahead > 0.0 and ahead < BELL_REACH:
			Audio.play_sfx(&"bell", 0.05)
		_was_open[gate] = open
