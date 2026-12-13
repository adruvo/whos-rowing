extends GdUnitTestSuite


func test_the_band_follows_the_crew() -> void:
	var dock: Dictionary[StringName, float] = RiverMood.levels(false, 1.0, 1.0)
	assert_float(dock[&"drums"]).is_equal(0.0)
	assert_float(dock[&"rapids"]).is_equal(0.0)
	var chaos: Dictionary[StringName, float] = RiverMood.levels(true, 0.0, 0.0)
	var rhythm: Dictionary[StringName, float] = RiverMood.levels(true, 1.0, 0.0)
	assert_float(rhythm[&"drums"]).is_greater(chaos[&"drums"] + 0.5)
	assert_float(chaos[&"bells"]).is_equal(0.0)
	assert_float(rhythm[&"bells"]).is_equal(1.0)
	assert_float(rhythm[&"rapids"]).is_equal(0.0)


func test_rapids_take_over_in_wild_water() -> void:
	var wild: Dictionary[StringName, float] = RiverMood.levels(true, 0.5, 1.0)
	assert_float(wild[&"rapids"]).is_equal(1.0)
	assert_float(wild[&"drums"]).is_equal(1.0)
	assert_float(wild[&"tune"]).is_less(1.0)


func test_every_level_belongs_to_a_layer_of_the_theme() -> void:
	var theme: MusicTheme = MusicBook.crooked()
	var levels: Dictionary[StringName, float] = RiverMood.levels(true, 0.5, 0.5)
	assert_int(levels.size()).is_equal(theme.layers.size())
	for layer: StringName in levels:
		assert_int(theme.layer_index(layer)).is_greater_equal(0)


## A bar is the beat of a steady crew, so strokes and music keep their distance.
func test_a_bar_is_one_stroke_of_a_steady_crew() -> void:
	assert_int(MusicBook.STROKE_TICKS).is_equal(AutoPilot.BEAT)
	var seconds: float = float(AutoPilot.BEAT) / float(LegSim.TICKS_PER_SECOND)
	assert_float(MusicBook.crooked().bar_seconds).is_equal_approx(seconds, 0.0001)
