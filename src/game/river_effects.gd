class_name RiverEffects
extends Node3D
## Everything that splashes: drops, sheets of water that stand up, rings, foam that drifts
## off, fine spray, the wake behind the boat, wood chips and the white water at rocks.

const CHIP_POOL: int = 6
## Points per strip of the wake and how long one lives.
const WAKE_POINTS: int = 56
const WAKE_LIFE: float = 4.2
const WAKE_STEP: float = 0.075
## Strips: left arm, right arm, the churned water behind the stern.
const STRIPS: int = 3
## White water at rocks this far around the boat (m), in a current faster than this (m/s).
const ROCK_REACH: float = 34.0
const ROCK_CURRENT: float = 2.3
## Frames in which everything is drawn once behind the curtain of the first river.
const REHEARSAL_FRAMES: int = 6

## The graphics level everything was drawn at once, so its pipelines exist.
static var _rehearsed: int = -1

var _river: River
var _rehearsal: int = 0
var _sample: MeshInstance3D
var _drops: SprayField
var _skims: SprayField
var _crowns: SprayField
var _puffs: SprayField
var _chips: Array[CPUParticles3D] = []
var _next_chip: int = 0
var _trail: float = 0.0
var _rock_wait: float = 0.0
var _drip_wait: float = 0.0
var _wake: ImmediateMesh = ImmediateMesh.new()
var _wake_paint: ShaderMaterial = ShaderMaterial.new()
## Per strip: positions, outward drift, age, strength and way rowed, a ring buffer.
var _wake_at: Array[PackedVector3Array] = []
var _wake_drift: Array[PackedVector3Array] = []
var _wake_age: Array[PackedFloat32Array] = []
var _wake_power: Array[PackedFloat32Array] = []
var _wake_way: PackedFloat32Array = PackedFloat32Array()
var _wake_next: int = 0
var _wake_clock: float = 0.0
var _rowed: float = 0.0


func _ready() -> void:
	var few: float = 0.5 if Look.is_low() else 1.0
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2.ONE * 2.0
	var flat: PlaneMesh = PlaneMesh.new()
	flat.size = Vector2.ONE * 2.0
	_skims = SprayField.new(flat, preload("res://src/game/skim.gdshader"), int(260.0 * few), 1)
	_crowns = SprayField.new(_tube(), preload("res://src/game/crown.gdshader"), 26, 3)
	_puffs = SprayField.new(quad, preload("res://src/game/puff.gdshader"), int(70.0 * few), 4)
	_drops = SprayField.new(quad, preload("res://src/game/drops.gdshader"), int(900.0 * few), 5)
	for field: SprayField in [_skims, _crowns, _puffs, _drops]:
		add_child(field)
	for index: int in CHIP_POOL:
		var chip: BoxMesh = BoxMesh.new()
		chip.size = Vector3(0.3, 0.07, 0.12)
		var wood: StandardMaterial3D = StandardMaterial3D.new()
		wood.albedo_color = Color("c98d4a")
		chip.material = wood
		_chips.append(_make_burst(chip, 12, 0.8))
	_make_wake()


func setup(river: River) -> void:
	_river = river
	for field: SprayField in [_skims, _crowns, _puffs, _drops]:
		field.clear()
	for strip: int in STRIPS:
		_wake_age[strip].fill(WAKE_LIFE + 1.0)
	if _rehearsed != int(Look.level):
		_rehearsed = int(Look.level)
		_rehearsal = REHEARSAL_FRAMES


## The first drop, wake or cloud of steam would stop the game while the graphics card builds
## its pipeline (122 ms on a machine that never ran it). So all of it is drawn, too small to
## see, while the river is still covered.
func _rehearse(at: Vector3) -> void:
	_rehearsal -= 1
	for field: SprayField in [_skims, _crowns, _puffs, _drops]:
		field.visible = _rehearsal > 0
	if _sample == null:
		_sample = MeshInstance3D.new()
		_sample.mesh = BoxMesh.new()
		_sample.material_override = CrewExtras.mist()
		_sample.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_sample.scale = Vector3.ONE * 0.001
		add_child(_sample)
		chips(at + Vector3(0.0, -4.0, 0.0), 0.1)
	_sample.position = at
	_wake.clear_surfaces()
	_wake.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP, _wake_paint)
	for corner: int in 4:
		_wake.surface_set_color(Color(1.0, 1.0, 1.0, 0.0))
		_wake.surface_set_uv(Vector2.ZERO)
		_wake.surface_set_uv2(Vector2.ZERO)
		_wake.surface_add_vertex(
			at + Vector3(0.001 * float(corner % 2), 0.0, 0.001 * float(corner))
		)
	_wake.surface_end()
	if _rehearsal <= 0:
		_wake.clear_surfaces()
		_sample.queue_free()
		_sample = null


## Water thrown up. size 1 is a person falling in, 0.4 an oar. way: where it is thrown to.
func splash(world: Vector3, size: float, way: Vector3 = Vector3.ZERO) -> void:
	if _river == null:
		return
	var water: float = _water_at(world)
	var rough: float = WaterShape.rough_at(_river, -world.z)
	var at: Vector3 = Vector3(world.x, water, world.z)
	var still: Vector3 = Vector3(world.x, _still_at(world), world.z)
	var drops: int = int((10.0 + 34.0 * size) * (0.5 if Look.is_low() else 1.0))
	for drop: int in drops:
		var turn: float = randf() * TAU
		var out: Vector3 = Vector3(cos(turn), 0.0, sin(turn))
		# Most of it goes low and wide, a few drops fly high.
		var high: float = pow(randf(), 1.8)
		var speed: Vector3 = out * randf_range(0.5, 1.7) * (0.6 + size)
		speed += way * randf_range(0.6, 2.2)
		speed.y = (1.6 + 3.6 * high) * (0.62 + 0.62 * size)
		_drops.emit(
			at + out * 0.22 * size + Vector3(0.0, 0.04, 0.0),
			speed,
			randf_range(0.6, 1.1) + 0.25 * size,
			(0.022 + 0.042 * pow(randf(), 3.0)) * (0.85 + 0.3 * size),
			Vector3(water, randf(), 0.0)
		)
	_crowns.emit(at, way * 0.9, 0.42 + 0.2 * size, 0.42 + 0.72 * size, Vector3(0.0, randf(), 0.0))
	if size > 0.8:
		_crowns.emit(at, way * 0.4, 0.75, 0.55 * size, Vector3(0.0, randf(), 0.0))
	for ring: int in 1 if size < 0.7 else 2:
		_skims.emit(
			still,
			Vector3.ZERO,
			1.0 + 0.5 * float(ring) + 0.35 * size,
			0.75 + 1.15 * size - 0.3 * float(ring),
			Vector3(1.0, rough, randf())
		)
	for patch: int in int(2.0 + size * 2.5):
		var turn: float = randf() * TAU
		var out: Vector3 = Vector3(cos(turn), 0.0, sin(turn))
		_foam(
			still + out * size * 0.45, out * (0.3 + 0.7 * size) + way * 0.4, 0.4 + 0.32 * size, 1.5
		)
	for puff: int in int(1.0 + minf(size, 1.0) * 1.3):
		_puffs.emit(
			at + Vector3(randf_range(-0.4, 0.4) * size, 0.25 * size, randf_range(-0.4, 0.4) * size),
			(
				way * 0.6
				+ (
					Vector3(randf_range(-0.6, 0.6), randf_range(0.5, 1.5), randf_range(-0.6, 0.6))
					* size
				)
			),
			0.55 + 0.35 * size,
			0.35 + 0.5 * minf(size, 1.0),
			Vector3(0.0, randf(), 0.0)
		)


## The boat drops into the pool of a fall: walls of water stand up on both sides, rain comes
## down and mist rolls off. Everything starts outside the hull, so the boat stays in sight.
func landing(snapshot: LegSnapshot) -> void:
	if _river == null:
		return
	var few: float = 0.5 if Look.is_low() else 1.0
	var middle: Vector2 = snapshot.boat_position
	var level: float = _still_at(Vector3(middle.x, 0.0, -middle.y))
	for side: float in [-1.0, 1.0]:
		var right: Vector2 = snapshot.boat_right() * side
		var way: Vector3 = Vector3(right.x, 0.0, -right.y)
		for step: int in 6:
			var along: float = lerpf(-3.6, 3.8, float(step) / 5.0)
			var from: Vector2 = snapshot.local_to_world(Vector2(side * 1.75, along))
			var at: Vector3 = Vector3(from.x, level, -from.y)
			var strong: float = 1.0 - absf(along) * 0.12
			_crowns.emit(
				at, way * 2.4, 0.95 + 0.25 * randf(), 1.45 * strong, Vector3(0.0, randf(), 0.0)
			)
			for drop: int in int(44.0 * few):
				var speed: Vector3 = way * randf_range(0.8, 4.6)
				speed += Vector3(
					randf_range(-1.2, 1.2), randf_range(2.4, 7.2) * strong, randf_range(-1.2, 1.2)
				)
				_drops.emit(
					at,
					speed,
					randf_range(0.9, 1.6),
					0.035 + 0.1 * pow(randf(), 2.2),
					Vector3(level, randf(), 0.0)
				)
			if step % 2 == 0:
				_puffs.emit(
					at + way * 0.9 + Vector3(0.0, 0.3, 0.0),
					way * randf_range(1.4, 2.6) + Vector3(0.0, randf_range(0.6, 1.4), 0.0),
					1.5,
					1.0,
					Vector3(0.0, randf(), 0.0)
				)
			_foam(at + way * 0.8, way * randf_range(0.8, 2.2), randf_range(0.5, 0.95), 2.4)
	for ring: int in 2:
		_skims.emit(
			Vector3(middle.x, level, -middle.y),
			Vector3.ZERO,
			1.5 + 0.4 * float(ring),
			3.4 - 0.7 * float(ring),
			Vector3(1.0, 0.0, randf())
		)


func chips(world: Vector3, size: float) -> void:
	var burst: CPUParticles3D = _chips[_next_chip]
	_next_chip = (_next_chip + 1) % _chips.size()
	burst.initial_velocity_max = 3.0 + 3.5 * size
	burst.scale_amount_max = 0.8 + size
	burst.position = world
	burst.restart()
	burst.emitting = true


## Follows the boat. blades: the oar blades that are in the water right now, wet: those that
## just came out and drip.
func follow(
	snapshot: LegSnapshot, blades: PackedVector3Array, wet: PackedVector3Array, delta: float
) -> void:
	var speed: float = snapshot.boat_velocity.length()
	var floating: bool = snapshot.air_ticks == 0
	if floating and snapshot.phase != LegSim.Phase.DOCK:
		_trail += delta * (1.2 + speed * 2.0)
		while _trail > 1.0:
			_trail -= 1.0
			_bow_wave(snapshot, speed)
		for blade: Vector3 in blades:
			if randf() < delta * 15.0:
				var still: Vector3 = Vector3(blade.x, _still_at(blade), blade.z)
				var side: Vector3 = Vector3(randf_range(-0.3, 0.3), 0.0, randf_range(-0.3, 0.3))
				_foam(still + side, side * 0.6, randf_range(0.34, 0.6), 1.5)
	_drip_wait -= delta
	if _drip_wait <= 0.0:
		_drip_wait = 0.035
		for blade: Vector3 in wet:
			var off: Vector3 = Vector3(randf_range(-0.35, 0.35), -0.06, randf_range(-0.12, 0.12))
			_drops.emit(
				blade + off,
				Vector3(0.0, -0.2, 0.0),
				0.8,
				randf_range(0.025, 0.045),
				Vector3(_still_at(blade), randf(), 0.0)
			)
	_white_water(snapshot, delta)
	_follow_wake(snapshot, speed, floating, delta)
	for field: SprayField in [_skims, _crowns, _puffs, _drops]:
		field.rest()
	if _rehearsal > 0:
		_rehearse(Vector3(snapshot.boat_position.x, 0.5, -snapshot.boat_position.y))


## Foam and drops that the bow pushes aside.
func _bow_wave(snapshot: LegSnapshot, speed: float) -> void:
	var side: float = -1.0 if randf() < 0.5 else 1.0
	var at: Vector2 = snapshot.local_to_world(Vector2(side * randf_range(0.5, 0.9), 3.1))
	var out: Vector2 = snapshot.boat_right() * side * (0.7 + speed * 0.16)
	out += snapshot.boat_velocity * 0.25
	var world: Vector3 = Vector3(at.x, 0.0, -at.y)
	world.y = _still_at(world)
	var way: Vector3 = Vector3(out.x, 0.0, -out.y)
	_foam(world, way, randf_range(0.28, 0.5), 1.4)
	if speed > 2.6:
		for drop: int in 2:
			_drops.emit(
				world + Vector3(0.0, 0.15, 0.0),
				(
					way * randf_range(0.6, 1.3)
					+ Vector3(0.0, randf_range(0.8, 0.9 + speed * 0.28), 0.0)
				),
				0.7,
				randf_range(0.03, 0.06),
				Vector3(world.y, randf(), 0.0)
			)


## Spray where the current runs into a rock, and at the crests of rapids.
func _white_water(snapshot: LegSnapshot, delta: float) -> void:
	_rock_wait -= delta
	if _rock_wait > 0.0 or Look.is_low() or Juice.reduced_motion:
		return
	_rock_wait = 0.11
	var y: float = snapshot.boat_position.y
	var first: int = _river.first_rock_at(y - 6.0)
	var last: int = _river.first_rock_at(y + ROCK_REACH)
	if last <= first:
		return
	var rock: Vector3 = _river.rocks[randi_range(first, last - 1)]
	var current: float = _river.current_at(rock.y)
	if current < ROCK_CURRENT or _river.fog_at(rock.y) >= 0:
		return
	var turn: float = randf_range(-0.9, 0.9)
	var at: Vector2 = Vector2(rock.x + sin(turn) * rock.z, rock.y - cos(turn) * rock.z)
	var world: Vector3 = Vector3(at.x, 0.0, -at.y)
	world.y = _still_at(world)
	var way: Vector3 = Vector3(sin(turn), 0.0, 0.45)
	for drop: int in 7:
		_drops.emit(
			world,
			way * randf_range(0.2, 1.0) + Vector3(0.0, randf_range(1.2, 1.0 + current * 0.75), 0.0),
			0.9,
			randf_range(0.03, 0.075),
			Vector3(world.y, randf(), 0.0)
		)
	_foam(world, Vector3(sin(turn) * 0.8, 0.0, -current * 0.7), 0.7, 1.8)


func _foam(at: Vector3, drift: Vector3, size: float, life: float) -> void:
	_skims.emit(
		at,
		drift,
		life * randf_range(0.8, 1.25),
		size * randf_range(0.8, 1.25),
		Vector3(0.0, WaterShape.rough_at(_river, -at.z), randf())
	)


## The surface under a point of the world: with the waves, and without them for what the
## shaders lift themselves.
func _water_at(world: Vector3) -> float:
	var point: Vector2 = Vector2(world.x, -world.z)
	return RiverScenery.surface_height(_river, point.y) + WaterShape.height(_river, point)


func _still_at(world: Vector3) -> float:
	var point: Vector2 = Vector2(world.x, -world.z)
	var level: float = RiverScenery.surface_height(_river, point.y)
	# In a waterfall flat foam would hang in the air: it belongs to the pool below.
	var below: float = RiverScenery.surface_height(_river, point.y + 2.5)
	return (below if level - below > 0.4 else level) - WaterShape.dip(_river, point)


func _make_wake() -> void:
	for strip: int in STRIPS:
		var at: PackedVector3Array = PackedVector3Array()
		at.resize(WAKE_POINTS)
		_wake_at.append(at)
		_wake_drift.append(at.duplicate())
		var age: PackedFloat32Array = PackedFloat32Array()
		age.resize(WAKE_POINTS)
		age.fill(WAKE_LIFE + 1.0)
		_wake_age.append(age)
		_wake_power.append(age.duplicate())
	_wake_way.resize(WAKE_POINTS)
	_wake_paint.shader = preload("res://src/game/wake.gdshader")
	_wake_paint.set_shader_parameter("foam_map", Look.FOAM)
	var node: MeshInstance3D = MeshInstance3D.new()
	node.mesh = _wake
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb = AABB(Vector3(-500.0, -60.0, -2000.0), Vector3(1000.0, 120.0, 4000.0))
	add_child(node)


## Two arms of foam that leave the bow and spread out, and the churn behind the stern.
func _follow_wake(snapshot: LegSnapshot, speed: float, floating: bool, delta: float) -> void:
	_wake_clock += delta
	_rowed += speed * delta
	var moving: bool = floating and speed > 0.5 and snapshot.phase != LegSim.Phase.DOCK
	if moving and _wake_clock > WAKE_STEP:
		_wake_clock = 0.0
		for strip: int in STRIPS:
			var side: float = [-1.0, 1.0, 0.0][strip]
			var local: Vector2 = Vector2(side * 1.0, 2.2) if strip < 2 else Vector2(0.0, -3.5)
			var from: Vector2 = snapshot.local_to_world(local)
			var out: Vector2 = snapshot.boat_right() * side * (0.55 + speed * 0.17)
			var world: Vector3 = Vector3(from.x, 0.0, -from.y)
			world.y = _still_at(world) + 0.04
			_wake_at[strip][_wake_next] = world
			_wake_drift[strip][_wake_next] = Vector3(out.x, 0.0, -out.y)
			_wake_age[strip][_wake_next] = 0.0
			_wake_power[strip][_wake_next] = clampf(speed / 3.6, 0.3, 1.0)
		_wake_way[_wake_next] = _rowed
		_wake_next = (_wake_next + 1) % WAKE_POINTS
	_wake.clear_surfaces()
	_wake_paint.set_shader_parameter(
		"rough", WaterShape.rough_at(_river, snapshot.boat_position.y - 4.0)
	)
	for strip: int in STRIPS:
		var at: PackedVector3Array = _wake_at[strip]
		var age: PackedFloat32Array = _wake_age[strip]
		for index: int in WAKE_POINTS:
			if age[index] <= WAKE_LIFE:
				age[index] += delta
				at[index] += _wake_drift[strip][index] * delta
		_wake_at[strip] = at
		_wake_age[strip] = age
		_draw_strip(strip)


## One strip from the newest point to the oldest, wider and fainter as it gets older.
func _draw_strip(strip: int) -> void:
	var at: PackedVector3Array = _wake_at[strip]
	var age: PackedFloat32Array = _wake_age[strip]
	var shown: PackedInt32Array = PackedInt32Array()
	for step: int in WAKE_POINTS:
		var index: int = posmod(_wake_next - 1 - step, WAKE_POINTS)
		if age[index] > WAKE_LIFE:
			break
		shown.append(index)
	if shown.size() < 2:
		return
	_wake.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP, _wake_paint)
	for place: int in shown.size():
		var index: int = shown[place]
		var part: float = age[index] / WAKE_LIFE
		var along: Vector3 = at[shown[mini(place + 1, shown.size() - 1)]]
		along -= at[shown[maxi(place - 1, 0)]]
		along.y = 0.0
		var wide: float = 0.24 + part * 0.75 if strip < 2 else 0.95 + part * 1.1
		var across: Vector3 = Vector3(-along.z, 0.0, along.x).normalized() * wide
		var fresh: float = _wake_power[strip][index] * pow(1.0 - part, 1.3) * minf(part * 12.0, 1.0)
		for side: float in [-1.0, 1.0]:
			_wake.surface_set_color(Color(1.0, 1.0, 1.0, fresh))
			_wake.surface_set_uv(Vector2(side * 0.5 + 0.5, _wake_way[index]))
			_wake.surface_set_uv2(Vector2(float(strip) * 0.37, 0.0))
			_wake.surface_add_vertex(at[index] + across * side)
	_wake.surface_end()


## An open tube of one meter for the sheets of water.
static func _tube() -> ArrayMesh:
	var tool: SurfaceTool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sides: int = 24
	var rows: int = 4
	for row: int in rows:
		for side: int in sides:
			for corner: Vector2i in [
				Vector2i(0, 0),
				Vector2i(1, 0),
				Vector2i(1, 1),
				Vector2i(0, 0),
				Vector2i(1, 1),
				Vector2i(0, 1)
			]:
				var around: float = float(side + corner.x) / float(sides)
				var up: float = float(row + corner.y) / float(rows)
				tool.set_uv(Vector2(around, up))
				tool.add_vertex(Vector3(cos(around * TAU), up, sin(around * TAU)))
	return tool.commit()


func _make_burst(mesh: Mesh, amount: int, lifetime: float) -> CPUParticles3D:
	var burst: CPUParticles3D = CPUParticles3D.new()
	burst.mesh = mesh
	burst.amount = amount
	burst.one_shot = true
	burst.emitting = false
	burst.explosiveness = 0.95
	burst.lifetime = lifetime
	burst.direction = Vector3.UP
	burst.spread = 48.0
	burst.gravity = Vector3(0.0, -14.0, 0.0)
	burst.angular_velocity_min = -300.0
	burst.angular_velocity_max = 300.0
	var shrink: Curve = Curve.new()
	shrink.add_point(Vector2(0.0, 1.0))
	shrink.add_point(Vector2(0.55, 0.9))
	shrink.add_point(Vector2(1.0, 0.0))
	burst.scale_amount_curve = shrink
	burst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(burst)
	return burst
