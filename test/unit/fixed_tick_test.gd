extends GdUnitTestSuite


func test_one_tick_per_tick_duration() -> void:
	var ticker: FixedTick = FixedTick.new(60)
	assert_int(ticker.advance(1.0 / 60.0)).is_equal(1)
	assert_int(ticker.tick_count).is_equal(1)


func test_small_deltas_accumulate() -> void:
	var ticker: FixedTick = FixedTick.new(10)
	assert_int(ticker.advance(0.04)).is_equal(0)
	assert_float(ticker.alpha()).is_equal_approx(0.4, 0.001)
	assert_int(ticker.advance(0.04)).is_equal(0)
	assert_int(ticker.advance(0.04)).is_equal(1)
	assert_float(ticker.alpha()).is_equal_approx(0.2, 0.001)


func test_large_delta_gives_several_ticks() -> void:
	var ticker: FixedTick = FixedTick.new(10, 5)
	assert_int(ticker.advance(0.35)).is_equal(3)


func test_stall_is_clamped_and_time_dropped() -> void:
	var ticker: FixedTick = FixedTick.new(10, 5)
	assert_int(ticker.advance(10.0)).is_equal(5)
	assert_float(ticker.alpha()).is_equal_approx(0.0, 0.001)
	assert_int(ticker.advance(0.0)).is_equal(0)


func test_same_total_time_gives_same_ticks_at_any_frame_rate() -> void:
	var fast: FixedTick = FixedTick.new(60)
	var slow: FixedTick = FixedTick.new(60)
	for frame: int in 240:
		fast.advance(1.0 / 240.0)
	for frame: int in 30:
		slow.advance(1.0 / 30.0)
	assert_int(fast.tick_count).is_equal(60)
	assert_int(slow.tick_count).is_equal(60)


func test_negative_delta_is_ignored_and_reset_clears() -> void:
	var ticker: FixedTick = FixedTick.new(60)
	assert_int(ticker.advance(-1.0)).is_equal(0)
	ticker.advance(0.5)
	ticker.reset()
	assert_int(ticker.tick_count).is_equal(0)
	assert_float(ticker.alpha()).is_equal(0.0)


func test_a_rushed_tick_comes_early_and_keeps_the_pace() -> void:
	var ticker: FixedTick = FixedTick.new(30)
	var frame: float = 1.0 / 120.0
	assert_int(ticker.advance(frame)).is_equal(0)
	assert_bool(ticker.rush()).is_true()
	assert_bool(ticker.rush()).is_false()
	assert_float(ticker.alpha()).is_equal(0.0)
	var ticks: int = 1
	for step: int in 119:
		ticks += ticker.advance(frame)
	assert_int(ticks).is_between(29, 30)


func test_invalid_rates_are_made_safe() -> void:
	var ticker: FixedTick = FixedTick.new(0, 0)
	assert_float(ticker.tick_seconds).is_equal(1.0)
	assert_int(ticker.max_ticks_per_frame).is_equal(1)
