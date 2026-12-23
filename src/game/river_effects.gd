class_name RiverEffects
extends Node3D
## Everything that splashes: drops, sheets of water that stand up, fine spray, wood chips and the
## white water at rocks. What stays on the surface (wake, rings, foam, the whirl of an oar) is
## drawn into the water itself, see WaterMarks.

const CHIP_POOL: int = 6
## The boat makes a piece of the bow wave every so many metres through the water, a piece of the
## wave behind the stern and a patch of foam.
const BOW_STEP: float = 0.42
const STERN_STEP: float = 1.5
const FOAM_STEP: float = 0.24
## The way the pieces of the bow wave go, off the way of the boat: they stand like a feather.
const BOW_ANGLE: float = 0.96
## The wake runs with the river only this much: with all of it a fast boat in fast water, which is
## slow through the water, had no wake to tell how fast it goes.
const WAKE_FLOW: float = 0.35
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
var _crowns: SprayField
var _puffs: SprayField
var _chips: Array[CPUParticles3D] = []
var _next_chip: int = 0
var _trail: float = 0.0
var _rock_wait: float = 0.0
var _drip_wait: float = 0.0
var _marks: WaterMarks
var _bow_way: float = 0.0
var _stern_way: float = 0.0
var _foam_way: float = 0.0
var _oar_wait: float = 0.0


func _ready() -> void:
	var few: float = 0.5 if Look.is_low() else 1.0
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2.ONE * 2.0
	_crowns = SprayField.new(_tube(), preload("res://src/game/crown.gdshader"), 26, 3)
	_puffs = SprayField.new(quad, preload("res://src/game/puff.gdshader"), int(70.0 * few), 4)
	_drops = SprayField.new(quad, preload("res://src/game/drops.gdshader"), int(900.0 * few), 5)
	for field: SprayField in [_crowns, _puffs, _drops]:
		add_child(field)
	for index: int in CHIP_POOL:
		var chip: BoxMesh = BoxMesh.new()
		chip.size = Vector3(0.3, 0.07, 0.12)
		var wood: StandardMaterial3D = StandardMaterial3D.new()
		wood.albedo_color = Color("c98d4a")
		chip.material = wood
		_chips.append(_make_burst(chip, 12, 0.8))
	_marks = WaterMarks.new()
	add_child(_marks)


func setup(river: River) -> void:
	_river = river
	for field: SprayField in [_crowns, _puffs, _drops]:
		field.clear()
	_marks.clear()
	if _rehearsed != int(Look.level):
		_rehearsed = int(Look.level)
		_rehearsal = REHEARSAL_FRAMES


## The map of what happens on the water, for its shader.
func marks() -> Texture2D:
	return _marks.get_texture()


## The first drop, wake or cloud of steam would stop the game while the graphics card builds
## its pipeline (122 ms on a machine that never ran it). So all of it is drawn, too small to
## see, while the river is still covered.
func _rehearse(at: Vector3) -> void:
	_rehearsal -= 1
	for field: SprayField in [_crowns, _puffs, _drops]:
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
	if _rehearsal <= 0:
		_sample.queue_free()
		_sample = null


## Water thrown up. size 1 is a person falling in, 0.4 an oar. way: where it is thrown to.
func splash(world: Vector3, size: float, way: Vector3 = Vector3.ZERO) -> void:
	if _river == null:
		return
	var water: float = _water_at(world)
	var rough: float = WaterShape.rough_at(_river, -world.z)
	var at: Vector3 = Vector3(world.x, water, world.z)
	var flat: Vector2 = Vector2(world.x, world.z)
	var flow: Vector2 = _flow(flat)
	var drops: int = int((16.0 + 46.0 * size) * (0.5 if Look.is_low() else 1.0))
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
			(0.013 + 0.036 * pow(randf(), 4.0)) * (0.85 + 0.35 * size),
			Vector3(water, randf(), 0.0)
		)
	_crowns.emit(at, way * 0.9, 0.42 + 0.2 * size, 0.42 + 0.72 * size, Vector3(0.0, randf(), 0.0))
	if size > 0.8:
		_crowns.emit(at, way * 0.4, 0.75, 0.55 * size, Vector3(0.0, randf(), 0.0))
	for ring: int in 1 if size < 0.7 else 3:
		_marks.ring(
			flat,
			flow,
			1.15 + 0.35 * size - 0.3 * float(ring),
			0.17 + 0.09 * size,
			clampf(0.6 + 0.4 * size, 0.0, 1.0),
			1.5 + 0.9 * size
		)
	for patch: int in int(3.0 + size * 5.0):
		var turn: float = randf() * TAU
		var out: Vector2 = Vector2(cos(turn), sin(turn)) * sqrt(randf())
		_marks.foam(
			flat + out * size * 0.7,
			flow + out * (0.15 + 0.35 * size) + Vector2(way.x, way.z) * 0.25,
			0.3 + 0.34 * size * randf_range(0.6, 1.2),
			0.34 + 0.2 * size,
			1.2 + 1.3 * randf() * (0.5 + size)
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
				at, way * 2.6, 1.0 + 0.4 * randf(), 1.95 * strong, Vector3(0.0, randf(), 0.0)
			)
			for drops: int in int(46.0 * few):
				var speed: Vector3 = way * randf_range(0.8, 5.4)
				speed += Vector3(
					randf_range(-1.2, 1.2), randf_range(3.0, 9.0) * strong, randf_range(-1.2, 1.2)
				)
				_drops.emit(
					at,
					speed,
					randf_range(1.1, 2.0),
					0.022 + 0.06 * pow(randf(), 3.0),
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
			_marks.foam(
				Vector2(at.x, at.z) + Vector2(way.x, way.z) * randf_range(0.2, 1.4),
				Vector2(way.x, way.z) * randf_range(0.5, 1.4),
				randf_range(0.8, 1.5),
				0.5,
				4.0
			)
	for ring: int in 3:
		_marks.ring(
			Vector2(boat.origin.x, boat.origin.z),
			Vector2.ZERO,
			(3.2 - 0.7 * float(ring)) * power,
			0.5,
			0.95,
			2.6 + 0.4 * float(ring)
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
			_bow_spray(snapshot, speed)
		_wake(snapshot, delta)
	_oar_wait -= delta
	if _oar_wait <= 0.0:
		_oar_wait = 0.06
		for blade: Vector3 in blades:
			var at: Vector2 = Vector2(blade.x, blade.z)
			_marks.foam(at, _flow(at), randf_range(0.28, 0.45), 0.34, randf_range(1.0, 1.7))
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
	_marks.follow(Vector2(snapshot.boat_position.x, -snapshot.boat_position.y))
	for field: SprayField in [_crowns, _puffs, _drops]:
		field.rest()
	if _rehearsal > 0:
		_rehearse(Vector3(snapshot.boat_position.x, 0.5, -snapshot.boat_position.y))


## The waves a hull leaves on its way through the water. A boat that only drifts leaves none.
func _wake(snapshot: LegSnapshot, delta: float) -> void:
	var here: Vector2 = Vector2(snapshot.boat_position.x, -snapshot.boat_position.y)
	var flow: Vector2 = _flow(here) * WAKE_FLOW
	var ahead: Vector2 = Vector2(sin(snapshot.boat_heading), -cos(snapshot.boat_heading))
	var right: Vector2 = Vector2(-ahead.y, ahead.x)
	var velocity: Vector2 = Vector2(snapshot.boat_velocity.x, -snapshot.boat_velocity.y) - flow
	var way: float = velocity.dot(ahead)
	var power: float = smoothstep(0.6, 3.0, absf(way))
	var through: float = velocity.length() * delta
	_bow_way += through
	_stern_way += through
	_foam_way += through
	if power <= 0.0:
		return
	var front: float = signf(way)
	if _bow_way > BOW_STEP:
		_bow_way = 0.0
		for side: float in [-1.0, 1.0]:
			var out: Vector2 = ahead * front * cos(BOW_ANGLE) + right * side * sin(BOW_ANGLE)
			_marks.crest(
				here + ahead * front * 2.5 + right * side * 1.05,
				out,
				flow + out * absf(way) * cos(BOW_ANGLE),
				0.95 + 0.25 * power,
				0.24 + 0.1 * power,
				0.45 + 0.5 * power,
				2.6 + 1.2 * power
			)
			_marks.foam(
				here + ahead * front * 2.9 + right * side * randf_range(0.65, 0.95),
				flow + out * (0.5 + 0.12 * absf(way)),
				0.34 + 0.22 * power,
				0.3 + 0.75 * power,
				0.9 + 1.7 * power
			)
	if _stern_way > STERN_STEP:
		_stern_way = 0.0
		_marks.crest(
			here - ahead * front * 4.2,
			ahead * front,
			flow + ahead * way * 0.55,
			1.5,
			0.42,
			0.3 + 0.4 * power,
			3.0
		)
	if _foam_way > FOAM_STEP:
		_foam_way = 0.0
		var beside: float = randf_range(-0.75, 0.75)
		_marks.foam(
			here - ahead * front * 3.5 + right * beside,
			flow + right * beside * 0.35 + ahead * way * 0.12,
			0.5 + 0.3 * randf(),
			0.16 + 0.4 * power,
			1.8 + 2.8 * power * randf(),
			ahead * 1.7
		)


## A blade comes out of the water: the hole it leaves turns and the foam turns with it.
## forward: the oar pulled, side: -1 or 1.
func puddle(blade: Vector3, side: float, forward: bool) -> void:
	if _river == null:
		return
	var at: Vector2 = Vector2(blade.x, blade.z)
	var flow: Vector2 = _flow(at)
	var turn: float = side * (1.0 if forward else -1.0)
	_marks.whirl(at, flow, turn, 0.55, 1.0, 2.8)
	_marks.ring(at, flow, 0.8, 0.18, 0.7, 1.6)
	for patch: int in 3:
		var angle: float = randf() * TAU
		var off: Vector2 = Vector2(cos(angle), sin(angle))
		_marks.foam(at + off * 0.25, flow + off.orthogonal() * 0.16 * turn, 0.4, 0.42, 2.2)


## Drops that the bow throws aside.
func _bow_spray(snapshot: LegSnapshot, speed: float) -> void:
	if speed <= 2.6:
		return
	var side: float = -1.0 if randf() < 0.5 else 1.0
	var at: Vector2 = snapshot.local_to_world(Vector2(side * randf_range(0.5, 0.9), 3.1))
	var out: Vector2 = snapshot.boat_right() * side * (0.7 + speed * 0.16)
	out += snapshot.boat_velocity * 0.25
	var world: Vector3 = Vector3(at.x, 0.0, -at.y)
	world.y = _still_at(world)
	var way: Vector3 = Vector3(out.x, 0.0, -out.y)
	for drop: int in 2:
		_drops.emit(
			world + Vector3(0.0, 0.15, 0.0),
			way * randf_range(0.6, 1.3) + Vector3(0.0, randf_range(0.8, 0.9 + speed * 0.28), 0.0),
			0.7,
			randf_range(0.02, 0.05),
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
			randf_range(0.02, 0.05),
			Vector3(world.y, randf(), 0.0)
		)
	_marks.foam(
		Vector2(world.x, world.z),
		Vector2(sin(turn) * 0.5, -current * 0.7),
		0.6,
		0.4,
		1.8,
		Vector2(0.0, 1.6)
	)


## How the water runs at a place, in world x and z.
func _flow(at: Vector2) -> Vector2:
	var flow: Vector2 = _river.water_velocity(Vector2(at.x, -at.y))
	return Vector2(flow.x, -flow.y)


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
