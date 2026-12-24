extends GdUnitTestSuite
## Many sounds at once stay readable (SoundCrowd).


func test_four_blades_at_once_are_one_sound() -> void:
	var crowd: SoundCrowd = SoundCrowd.new()
	assert_float(crowd.enter(&"dip", 1000)).is_equal(0.0)
	assert_float(crowd.enter(&"dip", 1010)).is_equal(SoundCrowd.SAME_DB)
	assert_float(crowd.enter(&"dip", 1020)).is_equal(SoundCrowd.SKIP)
	assert_float(crowd.enter(&"dip", 1200)).is_equal(0.0)


func test_a_loud_event_is_alone_for_a_moment() -> void:
	var crowd: SoundCrowd = SoundCrowd.new()
	assert_float(crowd.enter(&"thunk_big", 1000)).is_equal(0.0)
	assert_float(crowd.enter(&"creak_a", 1100)).is_equal(SoundCrowd.LOUD_DB)
	assert_float(crowd.enter(&"scream", 1100)).is_equal(0.0)
	assert_float(crowd.enter(&"creak_a", 1100 + SoundCrowd.LOUD_MSEC)).is_equal(0.0)


func test_small_sounds_share_the_room_and_are_never_lost() -> void:
	var crowd: SoundCrowd = SoundCrowd.new()
	var last: float = 0.0
	for index: int in 14:
		last = crowd.enter(StringName("small_%d" % index), 1000 + index)
		if index < SoundCrowd.ROOM + 1:
			assert_float(last).is_equal(0.0)
	assert_float(last).is_equal(SoundCrowd.LOWEST_DB)
	assert_float(crowd.enter(&"small_1", 2000)).is_equal(0.0)


func test_every_loud_sound_exists() -> void:
	for sound: StringName in SoundCrowd.LOUD:
		assert_bool(Audio.has_sound(sound)).is_true()


func test_the_own_stroke_is_never_made_quieter() -> void:
	var crowd: SoundCrowd = SoundCrowd.new()
	for index: int in 14:
		crowd.enter(StringName("small_%d" % index), 1000 + index)
	crowd.enter(&"scream", 1020)
	assert_float(crowd.enter(&"bite", 1021)).is_equal(0.0)
	assert_float(crowd.enter(&"bite", 1022)).is_equal(0.0)
