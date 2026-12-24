class_name RiverHazards
extends Node3D
## What moves in the water of the newer rivers: doors of drifting ice that shut and open
## again, and the driftwood that rides round the whirlpools (their water is in RiverWater).
## Both follow the clock of the leg, so the host and every guest see the same door at the
## same moment.

const SIGHT_BEHIND: float = 30.0
const SIGHT_AHEAD: float = 170.0
const FLOE_TOP: float = 0.32
## Door lamps, two on every post: the upper one says shut, the lower one open, and the one that is
## lit blinks amber for the last seconds. So the place tells it as well as the color.
const LAMP_OPEN: Color = Color("5fe08a")
const LAMP_SHUT: Color = Color("ff5a4f")
const LAMP_SOON: Color = Color("ffc94a")
const LAMP_DARK: Color = Color("2b3238")
const LAMP_WARN_TICKS: float = 45.0
## The bell rings for an opening door this far ahead of the boat (m).
const BELL_REACH: float = 45.0

var _river: River
var _floes: MultiMesh
var _floe_slots: PackedInt32Array = PackedInt32Array()
var _whirls: Array[Node3D] = []
var _turns: PackedFloat32Array = PackedFloat32Array()
var _clock: float = 0.0
## Two per door, the upper lamp first.
var _lamps: Array[StandardMaterial3D] = []
var _was_open: Array[bool] = []
## The middles of the hull as the sim knows it. Ice that gives way to a boat (BoatSim.FLOE_YIELD)
## is shouldered aside here, or the hull would go through it.
var _hull: PackedVector2Array = PackedVector2Array()


func build(river: River) -> void:
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	_river = river
	_whirls.clear()
	_turns.clear()
	_lamps.clear()
	_was_open.clear()
	_floes = null
	_clock = 0.0
	if not river.floe_gates.is_empty():
		_build_floes()
		for gate: int in river.floe_gates.size():
			_build_lamps(gate)
	for whirl: Vector4 in river.whirls:
		_build_whirl(whirl)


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
		_place_floes(boat_y)
		_light_lamps(boat_y)
	for index: int in _whirls.size():
		_turn_whirl(index, delta, _is_in_sight(_river.whirls[index].y - boat_y))


## Where the boat lies, for the ice it pushes away.
func set_boat(at: Vector2, heading: float) -> void:
	_hull.clear()
	for along: float in BoatSim.HULL_OFFSETS:
		_hull.append(at + Vector2(sin(heading), cos(heading)) * along)


## A floe on the hull goes to the side of the boat it lies on.
static func shouldered(floe: Vector2, radius: float, hull: PackedVector2Array) -> Vector2:
	var at: Vector2 = floe
	for middle: Vector2 in hull:
		var apart: Vector2 = at - middle
		var room: float = radius + BoatSim.HULL_RADIUS
		if absf(apart.y) >= room:
			continue
		var side: float = sqrt(room * room - apart.y * apart.y)
		if absf(apart.x) < side:
			at.x = middle.x + (side if apart.x >= 0.0 else -side)
	return at


## Far behind or far ahead nobody sees it move. ahead: meters down the river from the boat, INF
## when nobody said where the boat is.
static func _is_in_sight(ahead: float) -> bool:
	return ahead == INF or (ahead > -SIGHT_BEHIND and ahead < SIGHT_AHEAD)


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


func _place_floes(boat_y: float = -INF) -> void:
	for gate: int in _river.floe_gates.size():
		var data: Vector4 = _river.floe_gates[gate]
		if not _is_in_sight(data.x - boat_y):
			continue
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
					RiverScenery.to_world(
						_river, shouldered(Vector2(floe.x, floe.y), floe.z, _hull)
					)
				)
			_floes.set_instance_transform(first + index, at)


## Things the whirlpool has caught: planks, a barrel and leaves that ride round the funnel.
func _build_whirl(whirl: Vector4) -> void:
	var tool: SurfaceTool = MeshKit.begin()
	MeshKit.box(tool, Vector3(-0.5, 0.0, 0.0), Vector3(1.3, 0.09, 0.24), RiverProps.WOOD)
	MeshKit.box(
		tool,
		Vector3(0.5, 0.03, 0.4),
		Vector3(0.9, 0.09, 0.2),
		RiverProps.WOOD_DARK,
		Basis(Vector3.UP, 0.7)
	)
	var catch: Node3D = Node3D.new()
	catch.add_child(MeshKit.instance(tool))
	var round_one: SurfaceTool = MeshKit.begin()
	RiverProps.barrel(round_one, Vector3(0.0, -0.45, 0.0), Color("9a6234"))
	var barrel: MeshInstance3D = MeshKit.instance(round_one)
	catch.add_child(barrel)
	add_child(catch)
	_whirls.append(catch)
	_turns.append(RiverScenery.hash_of(roundi(whirl.y)) * TAU)


func _turn_whirl(index: int, delta: float, seen: bool) -> void:
	var whirl: Vector4 = _river.whirls[index]
	_turns[index] -= whirl.w * delta * (0.35 if Juice.reduced_motion else 1.25)
	if not seen:
		return
	for part: int in 2:
		var angle: float = _turns[index] + 2.4 * float(part)
		var away: float = whirl.z * (0.62 - 0.24 * float(part))
		var at: Vector2 = Vector2(whirl.x + cos(angle) * away, whirl.y - sin(angle) * away)
		var item: Node3D = _whirls[index].get_child(part)
		item.position = RiverScenery.to_world(_river, at, WaterShape.height(_river, at) + 0.04)
		item.rotation = Vector3(sin(_turns[index] * 2.0) * 0.1, -angle, cos(angle) * 0.12)


## A post with a lamp on each bank: the door is read from far away, before its ice is.
func _build_lamps(gate: int) -> void:
	var data: Vector4 = _river.floe_gates[gate]
	for lamp_index: int in 2:
		var material: StandardMaterial3D = StandardMaterial3D.new()
		material.emission_enabled = true
		material.emission_energy_multiplier = 1.5
		material.roughness = 0.3
		_lamps.append(material)
	var lamp: SphereMesh = SphereMesh.new()
	lamp.radius = 0.36
	lamp.height = 0.78
	lamp.radial_segments = 18
	lamp.rings = 10
	var tool: SurfaceTool = MeshKit.begin()
	MeshKit.prism(tool, Vector3.ZERO, 0.16, 0.12, 1.5, 6, Color("5b4636"))
	MeshKit.prism(tool, Vector3(0.0, 1.45, 0.0), 0.42, 0.36, 0.12, 6, Color("2f3a44"))
	# A cage of iron over the lights.
	for bar: int in 4:
		var turn: float = TAU * float(bar) / 4.0
		MeshKit.prism(
			tool,
			Vector3(cos(turn) * 0.37, 1.55, sin(turn) * 0.37),
			0.035,
			0.035,
			1.6,
			5,
			Color("2f3a44")
		)
	MeshKit.prism(tool, Vector3(0.0, 3.12, 0.0), 0.48, 0.08, 0.28, 10, Color("2f3a44"))
	var post: Mesh = MeshKit.commit(tool)
	for side: float in [-1.0, 1.0]:
		var x: float = _river.center_at(data.x) + side * (_river.half_width_at(data.x) + 0.4)
		var at: Vector3 = RiverScenery.to_world(_river, Vector2(x, data.x), 0.0)
		var pole: MeshInstance3D = MeshInstance3D.new()
		pole.mesh = post
		pole.position = at
		add_child(pole)
		for place: int in 2:
			var bulb: MeshInstance3D = MeshInstance3D.new()
			bulb.mesh = lamp
			bulb.material_override = _lamps[gate * 2 + place]
			bulb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			bulb.position = at + Vector3(0.0, 2.72 - 0.82 * float(place), 0.0)
			add_child(bulb)
	_was_open.append(_river.floe_open(gate, _clock))


func _light_lamps(boat_y: float) -> void:
	var blink: bool = fmod(_clock, 12.0) < 6.0
	for gate: int in _was_open.size():
		var open: bool = _river.floe_open(gate, _clock)
		var soon: bool = _river.floe_open(gate, _clock + LAMP_WARN_TICKS) != open
		var color: Color = Palette.positive() if Palette.color_safe else LAMP_OPEN
		if not open:
			color = Palette.negative() if Palette.color_safe else LAMP_SHUT
		if soon and (blink or Juice.reduced_motion or Juice.calm_flashes):
			color = LAMP_SOON
		for place: int in 2:
			var shown: Color = color if (place == 1) == open else LAMP_DARK
			var lamp: StandardMaterial3D = _lamps[gate * 2 + place]
			# Every write sends the whole material to the renderer again.
			if lamp.albedo_color != shown:
				lamp.albedo_color = shown
				lamp.emission = shown if shown != LAMP_DARK else Color.BLACK
		var ahead: float = _river.floe_gates[gate].x - boat_y
		if open and not _was_open[gate] and ahead > 0.0 and ahead < BELL_REACH:
			Audio.play_sfx(&"bell", 0.05)
		_was_open[gate] = open
