extends GdUnitTestSuite
## The wake of the boat (WakeRibbon): it tells the speed, and it never draws a line across the map.

const TICK: float = 1.0 / 30.0


## A boat that goes up the river at one speed for some seconds. Returns the time it stopped at.
func _row(ribbon: WakeRibbon, way: float, seconds: float, now: float = 1.0) -> float:
	var at: Vector2 = Vector2.ZERO
	for tick: int in int(seconds / TICK):
		now += TICK
		at.y -= way * TICK
		ribbon.follow(at, Vector2.UP, way, Vector2.ZERO, now, true)
	return now


func test_the_wake_grows_with_the_speed() -> void:
	assert_float(WakeRibbon.power_of(0.2)).is_equal(0.0)
	assert_float(WakeRibbon.power_of(1.0)).is_less(WakeRibbon.power_of(2.0))
	# What a crew that rows well makes through the water has to be most of the wake already.
	assert_float(WakeRibbon.power_of(2.0)).is_greater(0.7)
	assert_float(WakeRibbon.life_of(0.3)).is_less(WakeRibbon.life_of(0.9))
	assert_float(WakeRibbon.opening(2.0, 0.0)).is_less(WakeRibbon.opening(2.0, 2.0))


func test_a_rowing_crew_leaves_a_wake_longer_than_the_boat() -> void:
	var ribbon: WakeRibbon = auto_free(WakeRibbon.new())
	_row(ribbon, 2.0, 10.0)
	var last: int = ribbon._at.size() - 1
	assert_float(ribbon._at[0].distance_to(ribbon._at[last])).is_greater(9.0)
	assert_int(ribbon._at.size()).is_less_equal(WakeRibbon.KEEP)


func test_a_boat_that_drifts_leaves_none_and_an_old_wake_ends() -> void:
	var ribbon: WakeRibbon = auto_free(WakeRibbon.new())
	_row(ribbon, 0.1, 4.0)
	assert_bool(ribbon.is_empty()).is_true()
	var now: float = _row(ribbon, 2.0, 4.0)
	assert_bool(ribbon.is_empty()).is_false()
	for tick: int in 400:
		now += TICK
		ribbon.follow(ribbon._last, Vector2.UP, 0.0, Vector2.ZERO, now, true)
	assert_bool(ribbon.is_empty()).is_true()


func test_a_boat_that_was_put_somewhere_else_starts_a_new_wake() -> void:
	var ribbon: WakeRibbon = auto_free(WakeRibbon.new())
	var now: float = _row(ribbon, 2.0, 5.0)
	ribbon.follow(Vector2(0.0, -400.0), Vector2.UP, 2.0, Vector2.ZERO, now + TICK, true)
	for place: Vector2 in ribbon._at:
		assert_float(place.y).is_equal(-400.0)


## Hundreds of frames a second do not need hundreds of new wakes.
func test_the_wake_is_not_worked_out_more_often_than_anybody_sees() -> void:
	var ribbon: WakeRibbon = auto_free(WakeRibbon.new())
	var now: float = _row(ribbon, 2.0, 5.0)
	var at: Vector2 = ribbon._last
	ribbon.paint(at, 12.0, 256.0, at, Vector2.UP, 2.0, now)
	var first: PackedVector2Array = ribbon._arms.duplicate()
	assert_int(first.size()).is_equal((ribbon._at.size() + 1) * 4)
	ribbon.paint(at, 12.0, 256.0, at, Vector2.UP, 2.0, now + 0.004)
	assert_bool(ribbon._arms == first).is_true()
	ribbon.paint(at, 12.0, 256.0, at, Vector2.UP, 2.0, now + 0.02)
	assert_bool(ribbon._arms == first).is_false()
