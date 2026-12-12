class_name WorldView
extends Node3D
## Draws a leg in 3D from LegSnapshots: scenery, boat, oars, crew, crates, splashes and
## the chase camera. It only reads; rules live in src/sim.

const SPLASH_POOL: int = 10
const RING_POOL: int = 8
const DOCK_TOP: float = 0.42

var scenery: RiverScenery = RiverScenery.new()
var camera: Camera3D = Camera3D.new()
var boat_root: Node3D = Node3D.new()
var boat: BoatModel = BoatModel.new()
## Extra camera pull back, for the menu backdrop.
var camera_distance: float = 1.0
var camera_side: float = 0.0

var _river: River
var _shake: ScreenShake = ScreenShake.new()
var _players: Array[CharacterModel] = []
var _ducks: Array[CharacterModel] = []
var _crates: Array[CrateModel] = []
var _splashes: Array[CPUParticles3D] = []
var _chips: Array[CPUParticles3D] = []
var _rings: Array[MeshInstance3D] = []
var _ring_age: PackedFloat32Array = PackedFloat32Array()
var _next_splash: int = 0
var _next_chip: int = 0
var _next_ring: int = 0
var _hull_foam: MeshInstance3D
var _environment: Environment = Environment.new()
var _time: float = 0.0
var _jolt: float = 0.0
var _camera_yaw: float = 0.0
var _camera_ready: bool = false
var _crate_height: PackedFloat32Array = PackedFloat32Array()


func _ready() -> void:
	add_child(scenery)
	var world: WorldEnvironment = WorldEnvironment.new()
	_environment.background_mode = Environment.BG_COLOR
	_environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_environment.ambient_light_color = Color("dff3ff")
	_environment.ambient_light_energy = 0.55
	_environment.fog_enabled = true
	_environment.fog_density = 0.006
	world.environment = _environment
	add_child(world)
	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52.0, 38.0, 0.0)
	sun.light_energy = 0.82
	sun.light_color = Color("fff4d6")
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 70.0
	add_child(sun)
	camera.fov = 52.0
	camera.far = 420.0
	add_child(camera)
	camera.make_current()
	add_child(boat_root)
	boat_root.add_child(boat)
	for index: int in SPLASH_POOL:
		_splashes.append(_make_burst(Color.WHITE, 0.16, 16))
		_chips.append(_make_burst(Color("c58a4b"), 0.1, 10))


## Rebuilds the scenery for a leg.
func setup_leg(river: River) -> void:
	_river = river
	scenery.build(river)
	_environment.background_color = scenery.sky_color()
	_environment.fog_light_color = scenery.sky_color().lerp(Color.WHITE, 0.25)
	_setup_foam()
	_camera_ready = false


## Rebuilds the boat and the crew. hats: HatDefs id per player slot.
func setup_boat(seat_owner: PackedInt32Array, levels: Dictionary, hats: PackedStringArray) -> void:
	boat.build(seat_owner.size(), levels)
	for model: CharacterModel in _players + _ducks:
		if model != null:
			model.queue_free()
	_players.clear()
	_ducks.clear()
	for slot: int in hats.size():
		var person: CharacterModel = CharacterModel.new()
		add_child(person)
		person.build(slot, hats[slot], false)
		_players.append(person)
	for seat: int in seat_owner.size():
		var duck: CharacterModel = null
		if seat_owner[seat] < 0:
			duck = CharacterModel.new()
			boat_root.add_child(duck)
			duck.build(seat, "", true)
			var at: Vector2 = BoatSpec.seat_position(seat)
			duck.position = Vector3(at.x, BoatModel.DECK_Y + 0.34, -at.y)
		_ducks.append(duck)


func setup_crates(types: PackedByteArray) -> void:
	for crate: CrateModel in _crates:
		crate.queue_free()
	_crates.clear()
	_crate_height.resize(types.size())
	_crate_height.fill(0.0)
	for type: int in types:
		var crate: CrateModel = CrateModel.new()
		add_child(crate)
		crate.build(type)
		_crates.append(crate)


func crate_count() -> int:
	return _crates.size()


func sim_to_world(point: Vector2, lift: float = 0.0) -> Vector3:
	return RiverScenery.to_world(_river, point, lift)


## Screen position of a sim point, for popups.
func project(point: Vector2, lift: float = 1.5) -> Vector2:
	return camera.unproject_position(sim_to_world(point, lift))


func is_visible_point(point: Vector2) -> bool:
	return not camera.is_position_behind(sim_to_world(point))


func add_shake(amount: float) -> void:
	_shake.add_trauma(amount)
	_jolt = maxf(_jolt, amount)


## White water burst at a sim point. size 1 is a person falling in.
func splash(point: Vector2, size: float = 1.0) -> void:
	_emit(_splashes[_next_splash], sim_to_world(point, 0.1), size)
	_next_splash = (_next_splash + 1) % _splashes.size()
	_ring(sim_to_world(point, 0.08), size)


func splash_at(world: Vector3, size: float) -> void:
	_emit(_splashes[_next_splash], world, size)
	_next_splash = (_next_splash + 1) % _splashes.size()
	_ring(Vector3(world.x, RiverScenery.surface_height(_river, -world.z) + 0.08, world.z), size)


func chips(point: Vector2, size: float = 1.0) -> void:
	_emit(_chips[_next_chip], sim_to_world(point, 0.5), size)
	_next_chip = (_next_chip + 1) % _chips.size()


func squash_player(slot: int) -> void:
	if slot >= 0 and slot < _players.size():
		_players[slot].squash()


func squash_crate(id: int) -> void:
	if id >= 0 and id < _crates.size():
		_crates[id].kick()


func blade_position(seat: int) -> Vector3:
	return boat.blade_position(seat)


## Draws one blended snapshot. my_slot keeps the camera fair to the local player.
func render(snapshot: LegSnapshot, delta: float) -> void:
	if _river == null:
		return
	_time += delta
	_jolt = move_toward(_jolt, 0.0, delta * 2.5)
	var calm: bool = Juice.reduced_motion
	var bob: float = 0.0 if calm else sin(_time * 1.9) * 0.05
	var air: float = float(snapshot.air_ticks) / float(BoatSim.AIR_TICKS)
	var hop: float = sin(air * PI) * 1.1
	var at: Vector3 = sim_to_world(snapshot.boat_position, bob + hop)
	var roll: float = clampf(-snapshot.boat_turn * 0.16, -0.3, 0.3)
	if not calm:
		roll += sin(_time * 1.3) * 0.025 + sin(_time * 31.0) * _jolt * 0.08
	boat_root.position = at
	boat_root.rotation = Vector3(
		air * 0.45 + sin(_time * 1.1) * 0.012, -snapshot.boat_heading, roll
	)
	for seat: int in snapshot.oar_phase.size():
		var wobble: float = 0.0 if calm else sin(_time * 3.0 + float(seat)) * 0.02
		boat.pose_oar(
			seat,
			snapshot.oar_phase[seat],
			snapshot.oar_progress[seat],
			snapshot.oar_direction[seat],
			wobble
		)
		if seat < _ducks.size() and _ducks[seat] != null:
			_ducks[seat].pose(
				CrewMember.State.SEATED, _stroke_lean(snapshot, seat), false, false, false, delta
			)
	_render_players(snapshot, delta)
	_render_crates(snapshot, delta)
	_render_foam(snapshot, delta)
	_update_camera(snapshot, delta)


func _stroke_lean(snapshot: LegSnapshot, seat: int) -> float:
	var progress: float = snapshot.oar_progress[seat]
	match snapshot.oar_phase[seat]:
		OarSim.Phase.PULL:
			return lerpf(-1.0, 1.0, progress) * float(snapshot.oar_direction[seat])
		OarSim.Phase.BRACE:
			return 0.6
		OarSim.Phase.RECOVER:
			return lerpf(1.0, -1.0, progress) * float(snapshot.oar_direction[seat])
	return -1.0


func _render_players(snapshot: LegSnapshot, delta: float) -> void:
	for slot: int in mini(_players.size(), snapshot.player_state.size()):
		var model: CharacterModel = _players[slot]
		var state: int = snapshot.player_state[slot]
		var local: Vector2 = snapshot.player_position[slot]
		var target: Vector3
		var yaw: float = -snapshot.boat_heading - snapshot.player_facing[slot]
		if state == CrewMember.State.SWIMMING:
			target = sim_to_world(snapshot.boat_position + local, 0.0)
		else:
			var height: float = BoatModel.DECK_Y
			if local.x < -BoatSpec.HALF_WIDTH - 0.1 and snapshot.phase == LegSim.Phase.DOCK:
				height = DOCK_TOP - 0.02
			if state == CrewMember.State.SEATED:
				height += 0.34
			target = boat_root.to_global(Vector3(local.x, height, -local.y))
		var moved: float = model.position.distance_to(target)
		model.position = target
		model.rotation.y = lerp_angle(model.rotation.y, yaw, minf(delta * 14.0, 1.0))
		var seat_lean: float = (
			_stroke_lean(snapshot, slot) if slot < snapshot.oar_phase.size() else 0.0
		)
		model.pose(
			state,
			seat_lean,
			moved > 0.012,
			snapshot.player_held[slot] >= 0,
			snapshot.player_stun[slot] > 0,
			delta
		)


func _render_crates(snapshot: LegSnapshot, delta: float) -> void:
	for id: int in mini(_crates.size(), snapshot.crate_zone.size()):
		var crate: CrateModel = _crates[id]
		var zone: int = snapshot.crate_zone[id]
		crate.visible = zone != CrateState.Zone.LOST
		if not crate.visible:
			continue
		crate.animate(delta)
		var local: Vector2 = snapshot.crate_position[id]
		match zone:
			CrateState.Zone.DOCK:
				crate.position = boat_root.to_global(Vector3(local.x, DOCK_TOP, -local.y))
				crate.rotation = Vector3(0.0, boat_root.rotation.y, 0.0)
				_crate_height[id] = 0.0
			CrateState.Zone.DECK:
				var level: float = float(snapshot.crate_level[id]) * CrateModel.SIZE
				_crate_height[id] = move_toward(_crate_height[id], level, delta * 5.0)
				crate.position = boat_root.to_global(
					Vector3(local.x, BoatModel.DECK_Y + 0.04 + _crate_height[id], -local.y)
				)
				crate.rotation = boat_root.rotation
			CrateState.Zone.HELD:
				var holder: int = _holder_of(snapshot, id)
				if holder >= 0 and holder < _players.size():
					var lift: float = 1.75
					if snapshot.player_state[holder] == CrewMember.State.SWIMMING:
						lift = 0.5
					crate.position = _players[holder].position + Vector3(0.0, lift, 0.0)
					crate.rotation = Vector3(
						0.0, _players[holder].rotation.y, sin(_time * 9.0) * 0.06
					)
			CrateState.Zone.WATER:
				var bob: float = sin(_time * 2.4 + float(id)) * 0.08 - 0.42
				crate.position = sim_to_world(snapshot.boat_position + local, bob)
				crate.rotation = Vector3(
					sin(_time * 1.7 + float(id)) * 0.2, float(id) * 1.3 + _time * 0.3, 0.25
				)


func _holder_of(snapshot: LegSnapshot, id: int) -> int:
	for slot: int in snapshot.player_held.size():
		if snapshot.player_held[slot] == id:
			return slot
	return -1


func _setup_foam() -> void:
	if _hull_foam == null:
		var plane: PlaneMesh = PlaneMesh.new()
		plane.size = Vector2(4.6, 10.0)
		_hull_foam = MeshInstance3D.new()
		_hull_foam.mesh = plane
		_hull_foam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_hull_foam)
		_ring_age.resize(RING_POOL)
		_ring_age.fill(9.0)
		for index: int in RING_POOL:
			var ring_mesh: PlaneMesh = PlaneMesh.new()
			ring_mesh.size = Vector2.ONE
			var ring: MeshInstance3D = MeshInstance3D.new()
			ring.mesh = ring_mesh
			ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			ring.visible = false
			add_child(ring)
			_rings.append(ring)
	var hull_material: ShaderMaterial = scenery.foam_material().duplicate()
	hull_material.set_shader_parameter("inner", 0.62)
	_hull_foam.material_override = hull_material
	for ring: MeshInstance3D in _rings:
		var material: ShaderMaterial = scenery.foam_material().duplicate()
		material.set_shader_parameter("inner", 0.5)
		ring.material_override = material


func _render_foam(snapshot: LegSnapshot, delta: float) -> void:
	var water: float = RiverScenery.surface_height(_river, snapshot.boat_position.y)
	_hull_foam.visible = snapshot.air_ticks == 0
	_hull_foam.position = Vector3(boat_root.position.x, water + 0.06, boat_root.position.z)
	_hull_foam.rotation.y = -snapshot.boat_heading
	var speed: float = snapshot.boat_velocity.length()
	_set_fade(_hull_foam, clampf(0.35 + speed * 0.12, 0.0, 1.0))
	for index: int in _rings.size():
		_ring_age[index] += delta
		var age: float = _ring_age[index] / 0.9
		_rings[index].visible = age < 1.0
		if age < 1.0:
			var grow: float = _rings[index].get_meta(&"size", 1.0)
			var size: float = grow * (0.6 + age * 3.2)
			_rings[index].scale = Vector3(size, 1.0, size)
			_set_fade(_rings[index], 1.0 - age)


static func _set_fade(node: MeshInstance3D, fade: float) -> void:
	var material: ShaderMaterial = node.material_override
	material.set_shader_parameter("fade", fade)


func _ring(world: Vector3, size: float) -> void:
	if _rings.is_empty():
		return
	var ring: MeshInstance3D = _rings[_next_ring]
	ring.position = world
	ring.set_meta(&"size", size)
	_ring_age[_next_ring] = 0.0
	_next_ring = (_next_ring + 1) % _rings.size()


func _update_camera(snapshot: LegSnapshot, delta: float) -> void:
	var tangent: Vector2 = _river.tangent_at(snapshot.boat_position.y + 6.0)
	var yaw: float = atan2(tangent.x, tangent.y)
	var focus: Vector3 = sim_to_world(snapshot.boat_position, 0.0)
	var docked: bool = snapshot.phase == LegSim.Phase.DOCK
	var back: float = 9.5 if docked else 12.5
	var up: float = 9.0 if docked else 10.5
	var side: float = (-2.6 if docked else 0.0) + camera_side
	var ahead: float = 0.5 if docked else 4.5
	if not _camera_ready:
		_camera_yaw = yaw
	_camera_yaw = lerp_angle(_camera_yaw, yaw, minf(delta * 1.6, 1.0))
	var forward: Vector3 = Vector3(sin(_camera_yaw), 0.0, -cos(_camera_yaw))
	var right: Vector3 = Vector3(cos(_camera_yaw), 0.0, sin(_camera_yaw))
	var wanted: Vector3 = (
		focus - forward * back * camera_distance + Vector3.UP * up * camera_distance + right * side
	)
	var look: Vector3 = focus + forward * ahead + right * side * 0.8
	if _camera_ready:
		var follow: float = minf(delta * 5.0, 1.0)
		wanted = camera.position.lerp(wanted, follow)
	camera.position = wanted
	camera.look_at(look, Vector3.UP)
	_camera_ready = true
	_shake.strength = Settings.data.screen_shake
	var offset: Vector2 = _shake.update(delta) * 0.012
	camera.h_offset = offset.x
	camera.v_offset = offset.y


func _make_burst(color: Color, size: float, amount: int) -> CPUParticles3D:
	var burst: CPUParticles3D = CPUParticles3D.new()
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = Vector3.ONE * size
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = color
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mesh.material = material
	burst.mesh = mesh
	burst.amount = amount
	burst.one_shot = true
	burst.emitting = false
	burst.explosiveness = 0.95
	burst.lifetime = 0.75
	burst.direction = Vector3.UP
	burst.spread = 50.0
	burst.initial_velocity_min = 2.5
	burst.initial_velocity_max = 5.5
	burst.gravity = Vector3(0.0, -13.0, 0.0)
	burst.scale_amount_min = 0.6
	burst.scale_amount_max = 1.6
	burst.angular_velocity_min = -300.0
	burst.angular_velocity_max = 300.0
	burst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(burst)
	return burst


static func _emit(burst: CPUParticles3D, world: Vector3, size: float) -> void:
	burst.position = world
	burst.initial_velocity_max = 3.0 + 3.5 * size
	burst.scale_amount_max = 0.8 + size
	burst.restart()
	burst.emitting = true
