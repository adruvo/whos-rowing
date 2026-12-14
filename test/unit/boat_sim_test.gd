extends GdUnitTestSuite
## BoatSim: how the hull answers oar forces, the current, rocks, banks and waterfalls.

const NONE: PackedFloat32Array = [0.0, 0.0]


func _boat(river: River, y: float = 100.0) -> BoatSim:
	var boat: BoatSim = BoatSim.new()
	boat.position = Vector2(river.center_at(y), y)
	return boat


func _run(
	boat: BoatSim,
	river: River,
	forces: PackedFloat32Array,
	ticks: int,
	braces: PackedFloat32Array = NONE,
	spec: BoatSpec = null
) -> void:
	var used: BoatSpec = spec if spec != null else BoatSpec.new()
	for tick: int in ticks:
		boat.step(river, used, forces, braces, 0.0)


func test_a_boat_wedged_between_rocks_is_lifted_free_by_the_river() -> void:
	var river: River = SimFixtures.straight(300.0, 11.0, 2.0)
	river.rocks.append(Vector3(-2.5, 60.0, 1.2))
	river.rocks.append(Vector3(2.5, 60.0, 1.2))
	var boat: BoatSim = BoatSim.new()
	var spec: BoatSpec = BoatSpec.from_upgrades({}, 1)
	boat.position = Vector2(0.0, 57.0)
	boat.heading = PI * 0.5
	var idle: PackedFloat32Array = [0.0, 0.0]
	for tick: int in BoatSim.PINNED_TICKS:
		boat.step(river, spec, idle, idle, 0.0)
	assert_float(boat.position.y).is_less(60.0)
	for tick: int in 300:
		boat.step(river, spec, idle, idle, 0.0)
	assert_float(boat.position.y).is_greater(64.0)
	assert_float(boat.squeeze()).is_equal(0.0)


func test_axes_and_local_conversion() -> void:
	var boat: BoatSim = BoatSim.new()
	assert_vector(boat.forward()).is_equal_approx(Vector2(0.0, 1.0), Vector2(0.001, 0.001))
	assert_vector(boat.right()).is_equal_approx(Vector2(1.0, 0.0), Vector2(0.001, 0.001))
	boat.heading = PI * 0.5
	boat.position = Vector2(4.0, 9.0)
	assert_vector(boat.forward()).is_equal_approx(Vector2(1.0, 0.0), Vector2(0.001, 0.001))
	var world: Vector2 = boat.to_world(Vector2(1.0, 2.0))
	assert_vector(boat.to_local(world)).is_equal_approx(Vector2(1.0, 2.0), Vector2(0.001, 0.001))
	assert_vector(boat.direction_to_local(boat.forward())).is_equal_approx(
		Vector2(0.0, 1.0), Vector2(0.001, 0.001)
	)
	boat.turn_rate = 1.0
	assert_float(boat.point_velocity(Vector2(0.0, 2.0)).length()).is_equal_approx(2.0, 0.001)


func test_still_water_and_no_oars_means_no_motion() -> void:
	var river: River = SimFixtures.straight()
	var boat: BoatSim = _boat(river)
	_run(boat, river, NONE, 90)
	assert_vector(boat.position).is_equal_approx(Vector2(0.0, 100.0), Vector2(0.001, 0.001))
	assert_float(boat.heading).is_equal(0.0)


func test_both_oars_push_the_boat_straight_ahead() -> void:
	var river: River = SimFixtures.straight()
	var boat: BoatSim = _boat(river)
	_run(boat, river, [1.0, 1.0], 60)
	assert_float(boat.position.y).is_greater(103.0)
	assert_float(absf(boat.position.x)).is_less(0.01)
	assert_float(absf(boat.heading)).is_less(0.001)
	assert_float(boat.velocity.y).is_between(1.5, 8.0)


func test_one_oar_turns_the_boat_away_from_its_side() -> void:
	var river: River = SimFixtures.straight()
	var left_only: BoatSim = _boat(river)
	_run(left_only, river, [1.0, 0.0], 30)
	# The left oar (seat 0) swings the bow to the right, heading grows positive.
	assert_float(left_only.heading).is_greater(0.15)
	var right_only: BoatSim = _boat(river)
	_run(right_only, river, [0.0, 1.0], 30)
	assert_float(right_only.heading).is_equal_approx(-left_only.heading, 0.0001)


func test_opposite_strokes_spin_on_the_spot() -> void:
	var river: River = SimFixtures.straight()
	var boat: BoatSim = _boat(river)
	_run(boat, river, [1.0, -1.0], 30)
	assert_float(absf(boat.heading)).is_greater(0.4)
	assert_float(boat.position.distance_to(Vector2(0.0, 100.0))).is_less(0.5)


func test_stronger_force_and_lighter_boat_go_faster() -> void:
	var river: River = SimFixtures.straight()
	var gentle: BoatSim = _boat(river)
	_run(gentle, river, [0.5, 0.5], 45)
	var hard: BoatSim = _boat(river)
	_run(hard, river, [1.0, 1.0], 45)
	assert_float(hard.velocity.y).is_greater(gentle.velocity.y * 1.5)
	var loaded: BoatSim = _boat(river)
	var spec: BoatSpec = BoatSpec.new()
	for tick: int in 45:
		loaded.step(river, spec, [1.0, 1.0], NONE, 300.0)
	assert_float(loaded.velocity.y).is_less(hard.velocity.y)


func test_the_current_carries_an_idle_boat() -> void:
	var river: River = SimFixtures.straight(400.0, 11.0, 2.0)
	var boat: BoatSim = _boat(river)
	_run(boat, river, NONE, 240)
	assert_float(boat.velocity.y).is_equal_approx(2.0, 0.15)
	assert_float(boat.position.y).is_greater(110.0)


func test_bracing_slows_the_boat_and_one_sided_brace_turns_it() -> void:
	var river: River = SimFixtures.straight()
	var free: BoatSim = _boat(river)
	free.velocity = Vector2(0.0, 4.0)
	_run(free, river, NONE, 30)
	var braked: BoatSim = _boat(river)
	braked.velocity = Vector2(0.0, 4.0)
	_run(braked, river, NONE, 30, [1.0, 1.0])
	assert_float(braked.velocity.y).is_less(free.velocity.y * 0.6)
	var hooked: BoatSim = _boat(river)
	hooked.velocity = Vector2(0.0, 4.0)
	_run(hooked, river, NONE, 30, [1.0, 0.0])
	# Dragging the left blade pulls the bow to the left.
	assert_float(hooked.heading).is_less(-0.1)


func test_keel_resists_turning_and_sail_pushes() -> void:
	var river: River = SimFixtures.straight()
	var plain: BoatSim = _boat(river)
	_run(plain, river, [1.0, 0.0], 40)
	var keeled: BoatSim = _boat(river)
	_run(keeled, river, [1.0, 0.0], 40, NONE, BoatSpec.from_upgrades({"keel": 1}, 1))
	assert_float(keeled.heading).is_less(plain.heading)
	var sailing: BoatSim = _boat(river)
	_run(sailing, river, NONE, 60, NONE, BoatSpec.from_upgrades({"sail": 1}, 1))
	assert_float(sailing.position.y).is_greater(100.5)


func test_anchor_holds_an_idle_boat_against_the_current() -> void:
	var river: River = SimFixtures.straight(400.0, 11.0, 3.0)
	var spec: BoatSpec = BoatSpec.from_upgrades({"anchor": 1}, 1)
	var anchored: BoatSim = _boat(river)
	_run(anchored, river, NONE, 300, NONE, spec)
	var drifting: BoatSim = _boat(river)
	_run(drifting, river, NONE, 300)
	assert_bool(anchored.anchored).is_true()
	assert_bool(drifting.anchored).is_false()
	assert_float(anchored.position.y).is_less(drifting.position.y - 5.0)
	_run(anchored, river, [1.0, 1.0], 1, NONE, spec)
	assert_bool(anchored.anchored).is_false()


func test_hitting_a_rock_bounces_bumps_and_damages() -> void:
	var river: River = SimFixtures.straight()
	river.rocks.append(Vector3(0.3, 112.0, 1.2))
	var boat: BoatSim = _boat(river)
	boat.velocity = Vector2(0.0, 6.0)
	var biggest: float = 0.0
	for tick: int in 60:
		boat.step(river, BoatSpec.new(), NONE, NONE, 0.0)
		biggest = maxf(biggest, boat.bump)
	assert_float(biggest).is_greater(3.0)
	assert_float(boat.hull).is_less(BoatSpec.BASE_HULL)
	assert_float(boat.hull).is_greater(40.0)
	# The hull never ends up inside the rock.
	for along: float in BoatSim.HULL_OFFSETS:
		var point: Vector2 = boat.position + boat.forward() * along
		assert_float(point.distance_to(Vector2(0.3, 112.0))).is_greater_equal(
			BoatSim.HULL_RADIUS + 1.2 - 0.05
		)


func test_a_gentle_touch_does_no_damage() -> void:
	var river: River = SimFixtures.straight()
	river.rocks.append(Vector3(0.0, 108.0, 1.0))
	var boat: BoatSim = _boat(river)
	boat.velocity = Vector2(0.0, 1.2)
	_run(boat, river, NONE, 90)
	assert_float(boat.hull).is_equal(BoatSpec.BASE_HULL)
	assert_float(boat.position.y).is_less(108.0)


func test_banks_keep_the_boat_in_the_river() -> void:
	var river: River = SimFixtures.straight(400.0, 8.0)
	var boat: BoatSim = _boat(river)
	boat.position.x = 5.5
	boat.velocity = Vector2(7.0, 0.5)
	_run(boat, river, NONE, 120)
	assert_float(absf(boat.position.x)).is_less_equal(8.0 - BoatSim.HULL_RADIUS + 0.01)
	assert_float(boat.hull).is_less(BoatSpec.BASE_HULL)
	boat.hull = 1.0
	boat.position.x = 6.0
	boat.velocity = Vector2(9.0, 0.0)
	_run(boat, river, NONE, 60)
	assert_float(boat.hull).is_equal(0.0)


func test_waterfall_throws_the_boat_and_lands_it() -> void:
	var river: River = SimFixtures.straight(400.0, 11.0, 2.0)
	river.falls.append(110.0)
	var boat: BoatSim = _boat(river, 108.0)
	boat.velocity = Vector2(0.0, 4.0)
	var went_over: int = 0
	var landing: float = 0.0
	var air: int = 0
	for tick: int in 90:
		boat.step(river, BoatSpec.new(), NONE, NONE, 0.0)
		went_over += 1 if boat.went_over else 0
		air += 1 if boat.is_airborne() else 0
		landing = maxf(landing, boat.landing)
	assert_int(went_over).is_equal(1)
	assert_int(air).is_between(BoatSim.AIR_TICKS - 1, BoatSim.AIR_TICKS)
	assert_float(landing).is_greater(2.0)
	assert_float(boat.hull).is_less(BoatSpec.BASE_HULL)
	# Sideways over the edge lands harder.
	var sideways: BoatSim = _boat(river, 108.0)
	sideways.heading = PI * 0.5
	sideways.velocity = Vector2(0.0, 4.0)
	var hard: float = 0.0
	for tick: int in 90:
		sideways.step(river, BoatSpec.new(), NONE, NONE, 0.0)
		hard = maxf(hard, sideways.landing)
	assert_float(hard).is_greater(landing * 1.5)
	assert_float(sideways.drift_angle(river)).is_not_equal(0.0)


func test_speed_is_capped() -> void:
	var river: River = SimFixtures.straight(4000.0, 11.0)
	var boat: BoatSim = _boat(river)
	boat.velocity = Vector2(0.0, 90.0)
	_run(boat, river, NONE, 1)
	assert_float(boat.velocity.length()).is_less_equal(BoatSim.MAX_SPEED + 0.001)


func test_same_inputs_give_the_same_path() -> void:
	var river: River = RiverGen.generate(1, 1, 12)
	var paths: Array[Vector3] = []
	for run: int in 2:
		var boat: BoatSim = _boat(river, River.DOCK_Y)
		var rng: SimRng = SimRng.new(99)
		for tick: int in 900:
			var forces: PackedFloat32Array = [
				rng.range_float(-0.4, 1.0), rng.range_float(-0.4, 1.0)
			]
			boat.step(river, BoatSpec.new(), forces, NONE, 60.0)
		paths.append(Vector3(boat.position.x, boat.position.y, boat.heading))
	assert_vector(paths[0]).is_equal(paths[1])
	assert_float(paths[0].y).is_greater(River.DOCK_Y + 20.0)


func test_the_current_swings_a_backward_boat_around() -> void:
	var river: River = SimFixtures.straight(900.0, 11.0, 2.0)
	var boat: BoatSim = _boat(river, 60.0)
	boat.heading = 3.0
	_run(boat, river, NONE, 30 * 12)
	assert_float(absf(boat.drift_angle(river))).is_less(BoatSim.SWING_FULL)
	# A boat that only points a little aside is left to its crew.
	var calm: BoatSim = _boat(river, 60.0)
	calm.heading = BoatSim.SWING_FROM * 0.8
	_run(calm, river, NONE, 30)
	assert_float(calm.heading).is_equal_approx(BoatSim.SWING_FROM * 0.8, 0.1)


func test_hard_rowing_up_the_river_does_not_hold_the_boat() -> void:
	var river: River = SimFixtures.straight(900.0, 11.0, 2.0)
	var boat: BoatSim = _boat(river, 60.0)
	boat.heading = 3.0
	# Half of the full force is what steady strokes come to.
	_run(boat, river, [0.5, 0.5], 30 * 20)
	assert_float(boat.position.y).is_greater(64.0)
