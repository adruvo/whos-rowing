extends GdUnitTestSuite

const RIVER: RiverMood.Place = RiverMood.Place.RIVER


func test_the_band_follows_the_crew() -> void:
	var chaos: Dictionary[StringName, float] = RiverMood.levels(RIVER, 0, 0.0, 0.0)
	var rhythm: Dictionary[StringName, float] = RiverMood.levels(RIVER, 0, 1.0, 0.0)
	assert_float(rhythm[&"drums"]).is_greater(chaos[&"drums"] + 0.5)
	assert_float(chaos[&"bells"]).is_equal(0.0)
	assert_float(rhythm[&"bells"]).is_equal(1.0)
	assert_float(rhythm[&"rapids"]).is_equal(0.0)


func test_dock_and_yard_hear_the_tune_half_asleep() -> void:
	assert_int(RiverMood.place_of(true, true)).is_equal(RiverMood.Place.PANEL)
	assert_int(RiverMood.place_of(false, false)).is_equal(RiverMood.Place.DOCK)
	assert_int(RiverMood.place_of(true, false)).is_equal(RIVER)
	for place: RiverMood.Place in [RiverMood.Place.DOCK, RiverMood.Place.PANEL]:
		var levels: Dictionary[StringName, float] = RiverMood.levels(place, 2, 1.0, 1.0)
		assert_float(levels[&"quiet"]).is_equal(1.0)
		for layer: StringName in [&"tune", &"second", &"bells", &"drums", &"rapids"]:
			assert_float(levels[layer]).is_equal(0.0)
	assert_float(RiverMood.levels(RIVER, 2, 1.0, 1.0)[&"quiet"]).is_equal(0.0)


func test_rapids_take_over_in_wild_water() -> void:
	var wild: Dictionary[StringName, float] = RiverMood.levels(RIVER, 0, 0.5, 1.0)
	assert_float(wild[&"rapids"]).is_equal(1.0)
	assert_float(wild[&"drums"]).is_equal(1.0)
	assert_float(wild[&"tune"]).is_less(1.0)


## Four legs, four ways to play the same melody, and somebody always plays it.
func test_no_two_legs_of_a_voyage_sound_the_same() -> void:
	var heard: Dictionary[Vector2, bool] = {}
	for leg: int in RiverDefs.LEGS_PER_RIVER:
		var levels: Dictionary[StringName, float] = RiverMood.levels(RIVER, leg, 0.5, 0.0)
		assert_float(maxf(levels[&"tune"], levels[&"second"])).is_greater(0.8)
		heard[Vector2(levels[&"tune"], levels[&"second"])] = true
	assert_int(heard.size()).is_equal(RiverDefs.LEGS_PER_RIVER)


## A bar is the beat of a steady crew, so strokes and music keep their distance.
func test_a_bar_is_one_stroke_of_a_steady_crew() -> void:
	assert_int(RiverTune.STROKE_TICKS).is_equal(AutoPilot.BEAT)
