extends GdUnitTestSuite
## The map of what boat and oars do to the water: it follows the boat in whole pixels, is drawn only
## while something moves on it, and marks far away cost nothing.

var _marks: WaterMarks
var _clock: float


func before_test() -> void:
	_clock = WaterShape.clock
	_marks = auto_free(WaterMarks.new())
	add_child(_marks)
	_marks.follow(Vector2.ZERO)


func after_test() -> void:
	WaterShape.clock = _clock


func test_the_map_is_drawn_only_while_something_moves_on_it() -> void:
	assert_int(_marks.render_target_update_mode).is_equal(SubViewport.UPDATE_DISABLED)
	_marks.ring(Vector2(2.0, 1.0), Vector2.ZERO, 1.0, 0.2, 0.8, 1.5)
	_marks.follow(Vector2.ZERO)
	assert_int(_marks.render_target_update_mode).is_equal(SubViewport.UPDATE_ALWAYS)
	WaterShape.clock += 1.4
	_marks.follow(Vector2.ZERO)
	assert_int(_marks.render_target_update_mode).is_equal(SubViewport.UPDATE_ALWAYS)
	WaterShape.clock += 1.0
	_marks.follow(Vector2.ZERO)
	assert_int(_marks.render_target_update_mode).is_equal(SubViewport.UPDATE_DISABLED)


func test_marks_off_the_map_are_left_out() -> void:
	assert_bool(_marks.has(Vector2(0.0, 0.0))).is_true()
	assert_bool(_marks.has(Vector2(0.0, -300.0))).is_false()
	_marks.foam(Vector2(0.0, -300.0), Vector2.ZERO, 0.5, 0.5, 9.0)
	_marks.crest(Vector2(90.0, 0.0), Vector2.RIGHT, Vector2.ZERO, 1.0, 0.3, 0.5, 9.0)
	_marks.follow(Vector2.ZERO)
	assert_int(_marks.render_target_update_mode).is_equal(SubViewport.UPDATE_DISABLED)
	_marks.follow(Vector2(0.0, -300.0))
	assert_bool(_marks.has(Vector2(0.0, -300.0))).is_true()


## More marks than there is room for: the oldest make way and nothing breaks.
func test_the_newest_marks_win_and_a_new_leg_starts_clean() -> void:
	for index: int in WaterMarks.WAVES + 20:
		_marks.whirl(Vector2(1.0, 1.0), Vector2.ZERO, 1.0, 0.4, 0.8, 2.0)
	for index: int in WaterMarks.PATCHES + 20:
		_marks.foam(Vector2(1.0, 1.0), Vector2.ZERO, 0.4, 0.5, 2.0)
	_marks.clear()
	_marks.follow(Vector2.ZERO)
	assert_int(_marks.render_target_update_mode).is_equal(SubViewport.UPDATE_DISABLED)
