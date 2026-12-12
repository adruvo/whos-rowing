extends GdUnitTestSuite


func test_same_seed_gives_same_sequence() -> void:
	var a: SimRng = SimRng.new(1234)
	var b: SimRng = SimRng.new(1234)
	for index: int in 50:
		assert_int(a.next_int()).is_equal(b.next_int())


func test_different_seeds_differ() -> void:
	var a: SimRng = SimRng.new(1)
	var b: SimRng = SimRng.new(2)
	var same: int = 0
	for index: int in 20:
		if a.next_int() == b.next_int():
			same += 1
	assert_int(same).is_less(20)


func test_reseed_restarts_sequence() -> void:
	var rng: SimRng = SimRng.new(77)
	var first: int = rng.next_int()
	rng.next_int()
	rng.reseed(77)
	assert_int(rng.next_int()).is_equal(first)
	assert_int(rng.get_seed()).is_equal(77)


func test_state_round_trip_continues_sequence() -> void:
	var rng: SimRng = SimRng.new(5)
	rng.next_int()
	var state: int = rng.get_state()
	var expected: int = rng.next_int()
	var restored: SimRng = SimRng.new(999)
	restored.set_state(state)
	assert_int(restored.next_int()).is_equal(expected)


func test_ranges_stay_in_bounds() -> void:
	var rng: SimRng = SimRng.new(3)
	for index: int in 200:
		assert_int(rng.range_int(-2, 4)).is_between(-2, 4)
		assert_float(rng.range_float(1.0, 2.0)).is_between(1.0, 2.0)
		assert_float(rng.next_float()).is_between(0.0, 1.0)


func test_chance_extremes() -> void:
	var rng: SimRng = SimRng.new(3)
	assert_bool(rng.chance(0.0)).is_false()
	assert_bool(rng.chance(1.0)).is_true()


func test_pick_index() -> void:
	var rng: SimRng = SimRng.new(3)
	assert_int(rng.pick_index(0)).is_equal(-1)
	for index: int in 50:
		assert_int(rng.pick_index(3)).is_between(0, 2)


func test_weighted_index_respects_zero_weights() -> void:
	var rng: SimRng = SimRng.new(8)
	var weights: PackedFloat32Array = PackedFloat32Array([0.0, 5.0, 0.0])
	for index: int in 50:
		assert_int(rng.weighted_index(weights)).is_equal(1)
	assert_int(rng.weighted_index(PackedFloat32Array([0.0, -1.0]))).is_equal(-1)
	assert_int(rng.weighted_index(PackedFloat32Array())).is_equal(-1)


func test_weighted_index_distribution() -> void:
	var rng: SimRng = SimRng.new(21)
	var heavy: int = 0
	for index: int in 1000:
		if rng.weighted_index(PackedFloat32Array([1.0, 9.0])) == 1:
			heavy += 1
	assert_int(heavy).is_between(840, 960)


func test_shuffle_is_deterministic_and_keeps_items() -> void:
	var a: Array = [1, 2, 3, 4, 5, 6, 7, 8]
	var b: Array = a.duplicate()
	SimRng.new(10).shuffle(a)
	SimRng.new(10).shuffle(b)
	assert_array(a).is_equal(b)
	var sorted: Array = a.duplicate()
	sorted.sort()
	assert_array(sorted).is_equal([1, 2, 3, 4, 5, 6, 7, 8])
	assert_array(a).is_not_equal([1, 2, 3, 4, 5, 6, 7, 8])


func test_seed_from_string_and_daily_seed() -> void:
	assert_int(SimRng.seed_from_string("abc")).is_equal(SimRng.seed_from_string("abc"))
	assert_int(SimRng.seed_from_string("abc")).is_not_equal(SimRng.seed_from_string("abd"))
	assert_int(SimRng.daily_seed(2026, 12, 12)).is_equal(SimRng.daily_seed(2026, 12, 12))
	assert_int(SimRng.daily_seed(2026, 12, 12)).is_not_equal(SimRng.daily_seed(2026, 12, 13))
