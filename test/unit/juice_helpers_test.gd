extends GdUnitTestSuite


func after_test() -> void:
	Juice.reduced_motion = false
	Engine.time_scale = 1.0


func _control() -> Control:
	var control: Control = auto_free(Control.new())
	add_child(control)
	return control


## The first frame after a hit stop. Not a timer of the scene tree: that one counts the frame it
## was made in, so after a long frame it runs out at once, in the middle of the stop.
func _stop_is_over() -> void:
	while HitStop.is_active():
		await get_tree().process_frame
	await get_tree().process_frame


func test_a_nudge_is_small_smooth_and_over_soon() -> void:
	var shake: ScreenShake = ScreenShake.new()
	assert_vector(shake.update(0.016)).is_equal(Vector2.ZERO)
	shake.nudge(5.0)
	assert_bool(shake.is_active()).is_true()
	var before: Vector2 = Vector2.ZERO
	var farthest: float = 0.0
	for frame: int in 120:
		var now: Vector2 = shake.update(0.004)
		assert_float(now.distance_to(before)).is_less(0.4)
		farthest = maxf(farthest, now.length())
		before = now
	assert_float(farthest).is_between(0.5, shake.max_offset)
	assert_bool(shake.is_active()).is_false()
	assert_vector(before).is_equal(Vector2.ZERO)


func test_many_nudges_never_keep_the_picture_moving() -> void:
	var shake: ScreenShake = ScreenShake.new()
	var moving: int = 0
	for frame: int in 60 * 60:
		shake.nudge(1.0)
		if shake.update(1.0 / 60.0) != Vector2.ZERO:
			moving += 1
	assert_int(moving).is_between(1, 60 * 4)


func test_no_nudge_with_the_setting_off_or_reduced_motion() -> void:
	var off: ScreenShake = ScreenShake.new()
	off.strength = 0.0
	off.nudge(1.0)
	assert_vector(off.update(0.05)).is_equal(Vector2.ZERO)
	Juice.reduced_motion = true
	var still: ScreenShake = ScreenShake.new()
	still.nudge(1.0)
	assert_vector(still.update(0.05)).is_equal(Vector2.ZERO)
	Juice.reduced_motion = false
	var half: ScreenShake = ScreenShake.new()
	half.strength = 0.5
	half.nudge(1.0)
	still.nudge(1.0)
	assert_float(half.update(0.05).length()).is_equal_approx(
		still.update(0.05).length() * 0.5, 0.001
	)
	still.stop()
	assert_vector(still.update(0.05)).is_equal(Vector2.ZERO)


func test_pop_ends_at_full_scale() -> void:
	var control: Control = _control()
	var tween: Tween = Juice.pop(control, 0.05, 0.5)
	assert_vector(control.scale).is_equal(Vector2(0.5, 0.5))
	await tween.finished
	assert_vector(control.scale).is_equal(Vector2.ONE)


func test_punch_returns_to_full_scale() -> void:
	var control: Control = _control()
	var tween: Tween = Juice.punch(control, 0.2, 0.05)
	assert_float(control.scale.x).is_equal_approx(1.2, 0.001)
	await tween.finished
	assert_vector(control.scale).is_equal(Vector2.ONE)


func test_reduced_motion_skips_scale_animation() -> void:
	Juice.reduced_motion = true
	var control: Control = _control()
	Juice.pop(control, 0.05, 0.5)
	assert_vector(control.scale).is_equal(Vector2.ONE)
	Juice.punch(control, 0.5, 0.05)
	assert_vector(control.scale).is_equal(Vector2.ONE)


func test_fades() -> void:
	var control: Control = _control()
	var fade_in: Tween = Juice.fade_in(control, 0.05)
	assert_float(control.modulate.a).is_equal(0.0)
	await fade_in.finished
	assert_float(control.modulate.a).is_equal(1.0)
	await Juice.fade_out(control, 0.05).finished
	assert_float(control.modulate.a).is_equal(0.0)


func test_slide_in_ends_at_rest_position() -> void:
	var control: Control = _control()
	control.position = Vector2(100.0, 50.0)
	var tween: Tween = Juice.slide_in(control, Vector2(-40.0, 0.0), 0.05)
	assert_float(control.modulate.a).is_equal(0.0)
	assert_vector(control.position).is_equal(Vector2(60.0, 50.0))
	await tween.finished
	assert_vector(control.position).is_equal(Vector2(100.0, 50.0))
	assert_float(control.modulate.a).is_equal(1.0)


func test_hit_stop_slows_then_restores_time() -> void:
	HitStop.trigger(get_tree(), 0.05, 0.1)
	assert_bool(HitStop.is_active()).is_true()
	assert_float(Engine.time_scale).is_equal_approx(0.1, 0.001)
	HitStop.trigger(get_tree(), 0.02, 0.5)
	assert_float(Engine.time_scale).is_equal_approx(0.1, 0.001)
	await _stop_is_over()
	assert_bool(HitStop.is_active()).is_false()
	assert_float(Engine.time_scale).is_equal(1.0)


func test_hit_stop_is_skipped_with_reduced_motion() -> void:
	Juice.reduced_motion = true
	HitStop.trigger(get_tree(), 0.05, 0.1)
	assert_float(Engine.time_scale).is_equal(1.0)


func test_hit_between_the_end_of_a_stop_and_the_next_frame_does_not_stay_slow() -> void:
	HitStop.trigger(get_tree(), 0.02, 0.1)
	while HitStop.is_active():
		OS.delay_msec(1)
	HitStop.trigger(get_tree(), 0.02, 0.1)
	await _stop_is_over()
	assert_bool(HitStop.is_active()).is_false()
	assert_float(Engine.time_scale).is_equal(1.0)


## A frame that takes a third of a second: the time is over in the middle of it, and the very next
## frame runs at full speed again.
func test_a_long_frame_does_not_make_a_stop_longer() -> void:
	HitStop.trigger(get_tree(), 0.02, 0.1)
	OS.delay_msec(330)
	await get_tree().process_frame
	assert_float(Engine.time_scale).is_equal(1.0)
