class_name RiverEffects
extends Node3D
## Everything that splashes: drops, sheets of water that stand up, rings, foam that drifts
## off, fine spray, the wake behind the boat, wood chips and the white water at rocks.

const CHIP_POOL: int = 6
## Points per strip of the wake and how long one lives.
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
var _wake: WakeFoam = WakeFoam.new()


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
	add_child(_wake)


func setup(river: River) -> void:
	_river = river
	for field: SprayField in [_skims, _crowns, _puffs, _drops]:
		field.clear()
	_wake.clear()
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
	_wake.rehearse(at)
	if _rehearsal <= 0:
		_wake.rest()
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


## The boat drops into the pool of a fall: walls of water stand up on both sides and ahead of the
## bow, rain comes down for a while and mist rolls off. Everything starts outside the hull, so the
## boat stays in sight. drop: how high the fall was (m).
func landing(boat: Transform3D, drop: float) -> void:
	if _river == null:
		return
	var few: float = 0.5 if Look.is_low() else 1.0
	var power: float = clampf(drop / 6.4, 0.9, 1.5)
	var level: float = _still_at(boat.origin)
	var right: Vector3 = (boat.basis.x * Vector3(1.0, 0.0, 1.0)).normalized()
	var ahead: Vector3 = Vector3(right.z, 0.0, -right.x)
	for step: int in 16:
		# Around the hull from the stern on one side over the bow to the other.
		var turn: float = lerpf(-2.5, 2.5, float(step) / 15.0)
		var way: Vector3 = right * sin(turn) + ahead * cos(turn)
		var at: Vector3 = boat.origin + right * sin(turn) * 1.8 + ahead * cos(turn) * 3.9
		at.y = level
		var strong: float = (0.85 + 0.3 * randf()) * power
		if step % 3 != 1:
			_crowns.emit(
				at, way * 2.6, 0.95 + 0.4 * randf(), 1.5 * strong, Vector3(0.0, randf(), 0.0)
			)
			for drops: int in int(34.0 * few):
				var speed: Vector3 = way * randf_range(0.8, 5.4)
				speed += Vector3(
					randf_range(-1.2, 1.2), randf_range(3.0, 9.0) * strong, randf_range(-1.2, 1.2)
				)
				_drops.emit(
					at,
					speed,
					randf_range(1.1, 2.0),
					0.035 + 0.11 * pow(randf(), 2.2),
					Vector3(level, randf(), 0.0)
				)
			if step % 2 == 0:
				_puffs.emit(
					at + way * 0.9 + Vector3(0.0, 0.3, 0.0),
					way * randf_range(1.8, 3.4) + Vector3(0.0, randf_range(0.8, 2.2), 0.0),
					1.7,
					1.15 * power,
					Vector3(0.0, randf(), 0.0)
				)
			_foam(at + way * 0.8, way * randf_range(1.2, 3.2), randf_range(0.6, 1.2), 3.0)
		for ring: int in 3:
			_skims.emit(
				Vector3(boat.origin.x, level, boat.origin.z),
				Vector3.ZERO,
				1.5 + 0.5 * float(ring),
				(4.4 - 0.9 * float(ring)) * power,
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
	_wake.set_rough(WaterShape.rough_at(_river, snapshot.boat_position.y - 4.0))
	_wake.follow(snapshot, floating and snapshot.phase != LegSim.Phase.DOCK, _still_at, delta)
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
