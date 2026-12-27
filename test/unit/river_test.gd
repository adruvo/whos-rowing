extends GdUnitTestSuite
## River and RiverGen: seeded generation, sampling and the safe lane.


func test_same_seed_gives_the_same_river() -> void:
	var a: River = RiverGen.generate(1, 2, 77)
	var b: River = RiverGen.generate(1, 2, 77)
	assert_float(a.length).is_equal(b.length)
	assert_array(Array(a.center)).is_equal(Array(b.center))
	assert_array(Array(a.rocks)).is_equal(Array(b.rocks))
	assert_array(Array(a.lane)).is_equal(Array(b.lane))


func test_other_seed_or_leg_gives_another_river() -> void:
	var a: River = RiverGen.generate(0, 1, 77)
	var b: River = RiverGen.generate(0, 1, 78)
	assert_bool(Array(a.center) == Array(b.center)).is_false()
	assert_int(RiverGen.leg_seed(0, 1, 77)).is_not_equal(RiverGen.leg_seed(0, 2, 77))
	assert_int(RiverGen.leg_seed(0, 1, 77)).is_not_equal(RiverGen.leg_seed(1, 1, 77))


func test_samples_cover_the_length_and_values_are_sane() -> void:
	for river_index: int in RiverDefs.count():
		for leg: int in RiverDefs.leg_count(river_index):
			var river: River = RiverGen.generate(river_index, leg, 5)
			assert_int(river.river_index).is_equal(river_index)
			assert_int(river.leg_index).is_equal(leg)
			assert_float(river.length).is_between(250.0, 1100.0)
			var samples: int = river.center.size()
			assert_int(samples).is_greater_equal(int(river.length / River.STEP))
			assert_int(river.half_width.size()).is_equal(samples)
			assert_int(river.current.size()).is_equal(samples)
			assert_int(river.lane.size()).is_equal(samples)
			assert_int(river.kinds.size()).is_equal(samples)
			for index: int in samples:
				# Around an island there are two rivers side by side.
				var is_split: bool = river.is_forked(float(index) * River.STEP, 8.0)
				is_split = is_split or river.kinds[index] == RiverDefs.Seg.FORK
				var widest: float = 18.5 if is_split else 14.0
				assert_float(river.half_width[index]).is_between(5.0, widest)
				assert_float(river.current[index]).is_between(1.0, 4.5)
				assert_float(absf(river.lane[index])).is_less(river.half_width[index])
			assert_float(river.finish_y()).is_less(river.length)
			assert_float(river.finish_y()).is_greater(river.length - 60.0)


func test_rocks_are_sorted_inside_the_banks_and_off_the_lane() -> void:
	var river: River = RiverGen.generate(1, 2, 9)
	assert_int(river.rocks.size()).is_greater(8)
	var last_y: float = -1.0
	for rock: Vector3 in river.rocks:
		assert_float(rock.y).is_greater_equal(last_y)
		last_y = rock.y
		assert_float(absf(rock.x - river.center_at(rock.y))).is_less(river.half_width_at(rock.y))
		var clearance: float = absf(rock.x - river.lane_x_at(rock.y)) - rock.z
		assert_float(clearance).is_greater(BoatSpec.HALF_WIDTH)
	assert_bool(river.rocks[0].y > River.DOCK_Y + 20.0).is_true()


func test_first_rock_at_finds_by_position() -> void:
	var river: River = RiverGen.generate(1, 2, 9)
	assert_int(river.first_rock_at(-50.0)).is_equal(0)
	assert_int(river.first_rock_at(river.length + 10.0)).is_equal(river.rocks.size())
	var middle: int = river.first_rock_at(river.rocks[5].y - 0.01)
	assert_float(river.rocks[middle].y).is_greater_equal(river.rocks[5].y - 0.01)
	assert_int(middle).is_less_equal(5)


func test_bridges_and_falls_follow_the_plan() -> void:
	var calm: River = RiverGen.generate(0, 0, 3)
	assert_int(calm.bridges.size()).is_equal(0)
	assert_int(calm.falls.size()).is_equal(0)
	var bridged: River = RiverGen.generate(0, 1, 3)
	assert_int(bridged.bridges.size()).is_equal(1)
	var falling: River = RiverGen.generate(0, 2, 3)
	assert_int(falling.falls.size()).is_equal(1)
	var fall_y: float = falling.falls[0]
	assert_float(falling.height_at(fall_y - 5.0)).is_equal(0.0)
	assert_float(falling.height_at(fall_y + 10.0)).is_equal_approx(-River.FALL_DROP, 0.001)


func test_sampling_clamps_outside_the_river() -> void:
	var river: River = RiverGen.generate(0, 0, 3)
	assert_float(river.center_at(-100.0)).is_equal(river.center[0])
	assert_float(river.center_at(99999.0)).is_equal(river.center[river.center.size() - 1])
	assert_int(river.kind_at(-5.0)).is_equal(RiverDefs.Seg.CALM)
	assert_int(river.kind_at(99999.0)).is_equal(RiverDefs.Seg.CALM)
	var between: float = river.center_at(River.STEP * 10.5)
	var low: float = minf(river.center[10], river.center[11])
	var high: float = maxf(river.center[10], river.center[11])
	assert_float(between).is_between(low - 0.001, high + 0.001)


func test_water_flows_downstream_at_the_current_speed() -> void:
	var river: River = RiverGen.generate(0, 0, 3)
	var y: float = 120.0
	var tangent: Vector2 = river.tangent_at(y)
	assert_float(tangent.length()).is_equal_approx(1.0, 0.001)
	assert_float(tangent.y).is_greater(0.7)
	var water: Vector2 = river.water_velocity(Vector2(river.center_at(y), y))
	assert_float(water.length()).is_equal_approx(river.current_at(y), 0.001)
	assert_float(water.y).is_greater(0.5)
	assert_float(River.new().center_at(5.0)).is_equal(0.0)


func test_dock_stretch_is_straight_and_calm() -> void:
	for seed_value: int in 6:
		var river: River = RiverGen.generate(2, 3, seed_value)
		assert_int(river.kind_at(River.DOCK_Y)).is_equal(RiverDefs.Seg.CALM)
		assert_float(absf(river.center_at(River.DOCK_Y))).is_less(1.5)
		assert_int(river.first_rock_at(River.DOCK_Y + 20.0)).is_equal(0)
