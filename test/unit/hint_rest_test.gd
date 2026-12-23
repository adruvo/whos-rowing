extends GdUnitTestSuite
## The line of keys leaves when it has been read and comes back when it is needed (HintRest).

const STEP: float = 0.1


func _pass(rest: HintRest, id: String, leg: int, seconds: float, idle: bool = false) -> float:
	var alpha: float = 1.0
	for step: int in roundi(seconds / STEP):
		alpha = rest.advance(id, leg, false, idle, STEP)
	return alpha


func test_keys_leave_when_they_have_been_read() -> void:
	var rest: HintRest = HintRest.new()
	assert_float(_pass(rest, "row", 1, 5.0)).is_equal(1.0)
	assert_float(_pass(rest, "row", 1, 8.0)).is_equal(0.0)


func test_new_keys_and_an_idle_rower_bring_them_back() -> void:
	var rest: HintRest = HintRest.new()
	_pass(rest, "row", 1, 14.0)
	assert_float(_pass(rest, "walk", 1, 1.0)).is_equal(1.0)
	assert_float(_pass(rest, "row", 1, 1.0)).is_equal(0.0)
	assert_float(_pass(rest, "row", 1, 7.0, true)).is_equal(1.0)


func test_a_new_leg_shows_them_for_a_moment() -> void:
	var rest: HintRest = HintRest.new()
	_pass(rest, "row", 0, 40.0)
	assert_float(_pass(rest, "row", 1, 2.0)).is_equal(1.0)
	assert_float(_pass(rest, "row", 1, 6.0)).is_equal(0.0)


func test_at_the_dock_they_stay() -> void:
	var rest: HintRest = HintRest.new()
	_pass(rest, "sit", 1, 20.0)
	for step: int in 20:
		rest.advance("sit", 1, true, false, STEP)
	assert_float(rest.advance("sit", 1, true, false, STEP)).is_equal(1.0)
