extends GdUnitTestSuite


func after_test() -> void:
	Juice.reduced_motion = false
	Engine.time_scale = 1.0


func _control() -> Control:
	var control: Control = auto_free(Control.new())
	add_child(control)
	return control


func test_screen_shake_decays_to_zero() -> void:
	var shake: ScreenShake = ScreenShake.new(1)
	assert_vector(shake.update(0.016)).is_equal(Vector2.ZERO)
	shake.add_trauma(0.8)
	assert_bool(shake.is_active()).is_true()
	assert_vector(shake.update(0.016)).is_not_equal(Vector2.ZERO)
	for frame: int in 120:
		shake.update(0.016)
	assert_float(shake.trauma()).is_equal(0.0)
	assert_vector(shake.update(0.016)).is_equal(Vector2.ZERO)


func test_screen_shake_respects_strength_setting() -> void:
	var off: ScreenShake = ScreenShake.new(1)
	off.strength = 0.0
	off.add_trauma(1.0)
	assert_bool(off.is_active()).is_false()
	assert_vector(off.update(0.016)).is_equal(Vector2.ZERO)
	var full: ScreenShake = ScreenShake.new(1)
	var half: ScreenShake = ScreenShake.new(1)
	half.strength = 0.5
	full.add_trauma(1.0)
	half.add_trauma(1.0)
	assert_float(half.update(0.016).length()).is_equal_approx(
		full.update(0.016).length() * 0.5, 0.001
	)


func test_screen_shake_offset_is_bounded_and_trauma_clamped() -> void:
	var shake: ScreenShake = ScreenShake.new(3)
	shake.add_trauma(5.0)
	assert_float(shake.trauma()).is_equal(1.0)
	var offset: Vector2 = shake.update(0.016)
	assert_float(absf(offset.x)).is_less_equal(shake.max_offset)
	assert_float(absf(offset.y)).is_less_equal(shake.max_offset)
	shake.stop()
	assert_float(shake.trauma()).is_equal(0.0)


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
	await get_tree().create_timer(0.3, true, false, true).timeout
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
	await get_tree().create_timer(0.2, true, false, true).timeout
	assert_bool(HitStop.is_active()).is_false()
	assert_float(Engine.time_scale).is_equal(1.0)
