class_name RiverEffects
extends Node3D
## Everything that splashes: droplet bursts that streak along their flight and fade, wood
## chips, foam rings, the foam around the hull, the V of the wake that spreads behind the
## bow, and foam puffs behind the boat and the oar blades.

const SPLASH_POOL: int = 14
const CHIP_POOL: int = 6
const RING_POOL: int = 12
const PUFFS: int = 110
const PUFF_LIFE: float = 1.5
const RING_LIFE: float = 0.85
## Points per arm of the wake and how long one lives.
const WAKE_POINTS: int = 36
const WAKE_LIFE: float = 3.0

var _river: River
var _splashes: Array[CPUParticles3D] = []
var _chips: Array[CPUParticles3D] = []
var _rings: Array[MeshInstance3D] = []
var _ring_age: PackedFloat32Array = PackedFloat32Array()
var _ring_size: PackedFloat32Array = PackedFloat32Array()
var _next_splash: int = 0
var _next_chip: int = 0
var _next_ring: int = 0
var _next_puff: int = 0
var _hull_foam: MeshInstance3D
var _puffs: MultiMesh = MultiMesh.new()
var _puff_at: PackedVector3Array = PackedVector3Array()
var _puff_drift: PackedVector3Array = PackedVector3Array()
var _puff_age: PackedFloat32Array = PackedFloat32Array()
var _puff_size: PackedFloat32Array = PackedFloat32Array()
var _trail: float = 0.0
var _wake: ImmediateMesh = ImmediateMesh.new()
var _wake_material: StandardMaterial3D
## Per arm (left, right): positions, outward drift, age and strength, a ring buffer.
var _wake_at: Array[PackedVector3Array] = []
var _wake_drift: Array[PackedVector3Array] = []
var _wake_age: Array[PackedFloat32Array] = []
var _wake_power: Array[PackedFloat32Array] = []
var _wake_next: int = 0
var _wake_clock: float = 0.0


func _ready() -> void:
	var drop: Mesh = _drop_mesh()
	for index: int in SPLASH_POOL:
		var burst: CPUParticles3D = _make_burst(drop, 40, 0.9)
		# Drops stretch along their flight, so a splash reads as water, not as cotton.
		burst.particle_flag_align_y = true
		burst.angular_velocity_min = 0.0
		burst.angular_velocity_max = 0.0
		burst.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE_SURFACE
		var fade: Gradient = Gradient.new()
		fade.set_color(0, Color(1.0, 1.0, 1.0, 1.0))
		fade.set_color(1, Color(0.85, 0.95, 1.0, 0.0))
		fade.add_point(0.6, Color(1.0, 1.0, 1.0, 0.9))
		burst.color_ramp = fade
		_splashes.append(burst)
	for index: int in CHIP_POOL:
		var chip: BoxMesh = BoxMesh.new()
		chip.size = Vector3(0.3, 0.07, 0.12)
		chip.material = _flat(Color("d39a55"))
		_chips.append(_make_burst(chip, 12, 0.8))
	_make_puffs()
	_make_wake()


## Prepares the foam with the water material settings of a leg.
func setup(river: River, foam: ShaderMaterial) -> void:
	_river = river
	if _hull_foam == null:
		_hull_foam = _quad(Vector2(5.0, 10.4))
		_ring_age.resize(RING_POOL)
		_ring_age.fill(9.0)
		_ring_size.resize(RING_POOL)
		for index: int in RING_POOL:
			var ring: MeshInstance3D = _quad(Vector2.ONE)
			ring.visible = false
			_rings.append(ring)
	var hull: ShaderMaterial = foam.duplicate()
	hull.set_shader_parameter("inner", 0.6)
	hull.set_shader_parameter("outer", 0.95)
	hull.set_shader_parameter("boxy", 2.6)
	hull.set_shader_parameter("lumps", 13.0)
	_hull_foam.material_override = hull
	for ring: MeshInstance3D in _rings:
		var material: ShaderMaterial = foam.duplicate()
		material.set_shader_parameter("inner", 0.5)
		ring.material_override = material
	_puff_age.fill(9.0)


## White water burst with a foam ring. size 1 is a person falling in.
func splash(world: Vector3, size: float) -> void:
	var burst: CPUParticles3D = _splashes[_next_splash]
	_next_splash = (_next_splash + 1) % _splashes.size()
	burst.initial_velocity_min = 1.8 + 2.2 * size
	burst.initial_velocity_max = 3.4 + 4.4 * size
	burst.scale_amount_min = 0.45 + 0.25 * size
	burst.scale_amount_max = 0.8 + 0.6 * size
	# A big splash throws a crown from a ring, a small one a jet from a point.
	burst.emission_sphere_radius = 0.05 + 0.3 * size
	burst.spread = 22.0 + 18.0 * minf(size, 1.0)
	_burst(burst, world)
	if _river == null:
		return
	var water: float = RiverScenery.surface_height(_river, -world.z) + 0.08
	_ring(Vector3(world.x, water, world.z), size)
	for puff: int in int(3.0 + size * 5.0):
		var angle: float = randf() * TAU
		var way: Vector3 = Vector3(cos(angle), 0.0, sin(angle))
		_puff(
			Vector3(world.x, water - 0.05, world.z) + way * size * 0.3,
			way * (0.5 + size) * randf_range(0.6, 1.3),
			(0.35 + 0.35 * size) * randf_range(0.7, 1.2)
		)


func chips(world: Vector3, size: float) -> void:
	var burst: CPUParticles3D = _chips[_next_chip]
	_next_chip = (_next_chip + 1) % _chips.size()
	burst.initial_velocity_max = 3.0 + 3.5 * size
	burst.scale_amount_max = 0.8 + size
	_burst(burst, world)


## Follows the boat and lets foam puffs trail behind it. blades: positions of the oar
## blades that are in the water right now.
func follow(snapshot: LegSnapshot, hull: Vector3, blades: PackedVector3Array, delta: float) -> void:
	var water: float = RiverScenery.surface_height(_river, snapshot.boat_position.y)
	var speed: float = snapshot.boat_velocity.length()
	var floating: bool = snapshot.air_ticks == 0
	_hull_foam.visible = floating
	_hull_foam.position = Vector3(hull.x, water + 0.06, hull.z)
	_hull_foam.rotation.y = -snapshot.boat_heading
	_fade(_hull_foam, clampf(0.42 + speed * 0.09 + absf(snapshot.boat_turn) * 0.25, 0.0, 1.0))
	if floating and snapshot.phase != LegSim.Phase.DOCK:
		_trail += delta * (2.0 + speed * 2.2)
		while _trail > 1.0:
			_trail -= 1.0
			_trail_puff(snapshot, water)
		for blade: Vector3 in blades:
			if randf() < delta * 16.0:
				_puff(
					Vector3(blade.x, water, blade.z),
					Vector3(randf_range(-0.4, 0.4), 0.0, randf_range(-0.4, 0.4)),
					randf_range(0.28, 0.45)
				)
	_follow_wake(snapshot, water, speed, floating, delta)
	_age_rings(delta)
	_age_puffs(delta)


func _trail_puff(snapshot: LegSnapshot, water: float) -> void:
	var side: float = -1.0 if randf() < 0.5 else 1.0
	var bow: bool = randf() < 0.45
	var local: Vector2 = Vector2(side * 0.75, 3.5) if bow else Vector2(side * randf() * 0.9, -3.9)
	var at: Vector2 = snapshot.local_to_world(local)
	var out: Vector2 = snapshot.boat_right() * side * (1.3 if bow else 0.35)
	out += snapshot.boat_velocity * 0.45
	_puff(
		Vector3(at.x, water, -at.y),
		Vector3(out.x, 0.0, -out.y),
		randf_range(0.3, 0.5) if bow else randf_range(0.4, 0.75)
	)


func _puff(at: Vector3, drift: Vector3, size: float) -> void:
	_puff_at[_next_puff] = at
	_puff_drift[_next_puff] = drift
	_puff_size[_next_puff] = size
	_puff_age[_next_puff] = 0.0
	_next_puff = (_next_puff + 1) % PUFFS


func _age_puffs(delta: float) -> void:
	for index: int in PUFFS:
		var age: float = _puff_age[index]
		if age > PUFF_LIFE:
			continue
		age += delta
		_puff_age[index] = age
		_puff_at[index] += _puff_drift[index] * delta
		_puff_drift[index] *= maxf(1.0 - delta * 1.6, 0.0)
		var part: float = age / PUFF_LIFE
		var size: float = 0.0
		if part < 1.0:
			size = _puff_size[index] * minf(part * 7.0, 1.0) * (1.0 - part * part)
		var basis: Basis = Basis.from_scale(Vector3(size, size * 0.32, size))
		_puffs.set_instance_transform(index, Transform3D(basis, _puff_at[index]))


func _age_rings(delta: float) -> void:
	for index: int in _rings.size():
		_ring_age[index] += delta
		var age: float = _ring_age[index] / RING_LIFE
		_rings[index].visible = age < 1.0
		if age < 1.0:
			var size: float = _ring_size[index] * (0.9 + sqrt(age) * 3.6)
			_rings[index].scale = Vector3(size, 1.0, size)
			_fade(_rings[index], 1.0 - age)


func _ring(world: Vector3, size: float) -> void:
	if _rings.is_empty():
		return
	_rings[_next_ring].position = world
	_ring_size[_next_ring] = size
	_ring_age[_next_ring] = 0.0
	_next_ring = (_next_ring + 1) % _rings.size()


func _make_puffs() -> void:
	var tool: SurfaceTool = MeshKit.begin()
	MeshKit.blob(tool, Vector3.ZERO, Vector3.ONE, Color.WHITE, Basis.IDENTITY, 10, 7)
	var mesh: ArrayMesh = tool.commit()
	mesh.surface_set_material(0, _flat(Color.WHITE))
	_puffs.transform_format = MultiMesh.TRANSFORM_3D
	_puffs.mesh = mesh
	_puffs.instance_count = PUFFS
	_puff_at.resize(PUFFS)
	_puff_drift.resize(PUFFS)
	_puff_size.resize(PUFFS)
	_puff_age.resize(PUFFS)
	_puff_age.fill(9.0)
	var hidden: Transform3D = Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), Vector3.ZERO)
	for index: int in PUFFS:
		_puffs.set_instance_transform(index, hidden)
	var node: MultiMeshInstance3D = MultiMeshInstance3D.new()
	node.multimesh = _puffs
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# The puffs move every frame: never cull them by a stale box.
	node.custom_aabb = AABB(Vector3(-500.0, -60.0, -2000.0), Vector3(1000.0, 120.0, 4000.0))
	add_child(node)


func _quad(size: Vector2) -> MeshInstance3D:
	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = size
	var node: MeshInstance3D = MeshInstance3D.new()
	node.mesh = plane
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return node


func _drop_mesh() -> Mesh:
	var tool: SurfaceTool = MeshKit.begin()
	MeshKit.blob(tool, Vector3.ZERO, Vector3(0.055, 0.17, 0.055), Color.WHITE, Basis.IDENTITY, 6, 4)
	var mesh: ArrayMesh = tool.commit()
	var material: StandardMaterial3D = _flat(Color.WHITE)
	material.vertex_color_use_as_albedo = true
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mesh.surface_set_material(0, material)
	return mesh


func _make_wake() -> void:
	for arm: int in 2:
		var at: PackedVector3Array = PackedVector3Array()
		at.resize(WAKE_POINTS)
		_wake_at.append(at)
		var drift: PackedVector3Array = PackedVector3Array()
		drift.resize(WAKE_POINTS)
		_wake_drift.append(drift)
		var age: PackedFloat32Array = PackedFloat32Array()
		age.resize(WAKE_POINTS)
		age.fill(WAKE_LIFE + 1.0)
		_wake_age.append(age)
		var power: PackedFloat32Array = PackedFloat32Array()
		power.resize(WAKE_POINTS)
		_wake_power.append(power)
	_wake_material = StandardMaterial3D.new()
	_wake_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_wake_material.vertex_color_use_as_albedo = true
	_wake_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_wake_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_wake_material.no_depth_test = false
	var node: MeshInstance3D = MeshInstance3D.new()
	node.mesh = _wake
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb = AABB(Vector3(-500.0, -60.0, -2000.0), Vector3(1000.0, 120.0, 4000.0))
	add_child(node)


## Two arms of foam that leave the bow and spread out behind the boat as it moves.
func _follow_wake(
	snapshot: LegSnapshot, water: float, speed: float, floating: bool, delta: float
) -> void:
	if _wake_at.is_empty():
		return
	_wake_clock += delta
	var moving: bool = floating and speed > 0.6 and snapshot.phase != LegSim.Phase.DOCK
	if moving and _wake_clock > 0.07:
		_wake_clock = 0.0
		for arm: int in 2:
			var side: float = -1.0 if arm == 0 else 1.0
			var bow: Vector2 = snapshot.local_to_world(Vector2(side * 0.55, 2.6))
			var out: Vector2 = snapshot.boat_right() * side * (0.5 + speed * 0.18)
			_wake_at[arm][_wake_next] = Vector3(bow.x, water + 0.05, -bow.y)
			_wake_drift[arm][_wake_next] = Vector3(out.x, 0.0, -out.y)
			_wake_age[arm][_wake_next] = 0.0
			_wake_power[arm][_wake_next] = clampf(speed / 4.0, 0.25, 1.0)
		_wake_next = (_wake_next + 1) % WAKE_POINTS
	_wake.clear_surfaces()
	for arm: int in 2:
		var at: PackedVector3Array = _wake_at[arm]
		var age: PackedFloat32Array = _wake_age[arm]
		for index: int in WAKE_POINTS:
			if age[index] <= WAKE_LIFE:
				age[index] += delta
				at[index] += _wake_drift[arm][index] * delta
		_wake_at[arm] = at
		_wake_age[arm] = age
		_draw_arm(arm)


## One strip from the newest point to the oldest, wider and fainter as it gets older.
func _draw_arm(arm: int) -> void:
	var at: PackedVector3Array = _wake_at[arm]
	var age: PackedFloat32Array = _wake_age[arm]
	var points: PackedVector3Array = PackedVector3Array()
	var widths: PackedFloat32Array = PackedFloat32Array()
	var alphas: PackedFloat32Array = PackedFloat32Array()
	for step: int in WAKE_POINTS:
		var index: int = posmod(_wake_next - 1 - step, WAKE_POINTS)
		if age[index] > WAKE_LIFE:
			break
		var part: float = age[index] / WAKE_LIFE
		points.append(at[index])
		widths.append(0.16 + part * 0.75)
		alphas.append(_wake_power[arm][index] * (1.0 - part) * minf(part * 8.0, 1.0) * 0.9)
	if points.size() < 2:
		return
	_wake.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP, _wake_material)
	for index: int in points.size():
		var ahead: Vector3 = points[maxi(index - 1, 0)]
		var behind: Vector3 = points[mini(index + 1, points.size() - 1)]
		var along: Vector3 = behind - ahead
		along.y = 0.0
		var across: Vector3 = Vector3(-along.z, 0.0, along.x).normalized() * widths[index]
		var color: Color = Color(1.0, 1.0, 1.0, alphas[index])
		_wake.surface_set_color(color)
		_wake.surface_add_vertex(points[index] - across)
		_wake.surface_set_color(color)
		_wake.surface_add_vertex(points[index] + across)
	_wake.surface_end()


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


static func _burst(burst: CPUParticles3D, world: Vector3) -> void:
	burst.position = world
	burst.restart()
	burst.emitting = true


static func _flat(color: Color) -> StandardMaterial3D:
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 1.0
	# Half lit: white foam keeps some shape without turning grey.
	material.emission_enabled = true
	material.emission = color * 0.6
	return material


static func _fade(node: MeshInstance3D, fade: float) -> void:
	var material: ShaderMaterial = node.material_override
	material.set_shader_parameter("fade", fade)
