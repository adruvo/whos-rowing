extends GdUnitTestSuite
## The high water (DifficultyDefs): seven steps for a crew that has seen every river. Each one
## keeps the rules of the steps before it and adds one.


func test_every_step_is_as_hard_as_the_one_before_or_harder() -> void:
	for level: int in range(DifficultyDefs.Level.TIDE + 1, DifficultyDefs.count()):
		var before: int = level - 1
		assert_float(DifficultyDefs.damage(level)).is_greater_equal(DifficultyDefs.damage(before))
		assert_float(DifficultyDefs.leak(level)).is_greater_equal(DifficultyDefs.leak(before))
		assert_float(DifficultyDefs.yard_hull(level)).is_less_equal(
			DifficultyDefs.yard_hull(before)
		)
		assert_float(DifficultyDefs.off_beat(level)).is_less_equal(DifficultyDefs.off_beat(before))
		assert_int(DifficultyDefs.dock_seconds(level)).is_less_equal(
			DifficultyDefs.dock_seconds(before)
		)
		assert_int(DifficultyDefs.bonus(level, 1000)).is_greater(DifficultyDefs.bonus(before, 1000))
		(
			assert_bool(DifficultyDefs.has_arrows(level) and not DifficultyDefs.has_arrows(before))
			. is_false()
		)
		(
			assert_bool(DifficultyDefs.is_alive(before) and not DifficultyDefs.is_alive(level))
			. is_false()
		)
	assert_int(DifficultyDefs.tide(DifficultyDefs.Level.WILD)).is_equal(0)
	assert_int(DifficultyDefs.tide(DifficultyDefs.count() - 1)).is_equal(7)


func test_a_step_opens_when_the_one_before_is_won() -> void:
	var plain: int = DifficultyDefs.Level.TIDE
	assert_int(DifficultyDefs.open_count({"voyages_won": 2}, true)).is_equal(plain)
	assert_int(DifficultyDefs.open_count({"voyages_won": 3}, true)).is_equal(plain + 1)
	assert_int(DifficultyDefs.open_count({"voyages_won": 9}, false)).is_equal(plain)
	assert_int(DifficultyDefs.open_count({"voyages_won": 9, "tide": 3}, true)).is_equal(plain + 4)
	assert_int(DifficultyDefs.open_count({"voyages_won": 9, "tide": 7}, true)).is_equal(
		DifficultyDefs.count()
	)


func test_a_won_step_is_kept_and_a_lower_one_does_not_take_it_away() -> void:
	var data: Dictionary = SaveMigrations.defaults()
	for level: int in [DifficultyDefs.Level.TIDE + 2, DifficultyDefs.Level.TIDE]:
		SaveProfile.add_stats(data, SaveProfile.voyage_facts(0, 0, level, true, false, 4, 100))
	assert_int(Loose.number(SaveProfile.stats(data), "tide")).is_equal(3)
	var lost: Dictionary = SaveProfile.voyage_facts(
		0, 0, DifficultyDefs.Level.TIDE + 5, false, false, 4, 100
	)
	assert_bool(lost.has("tide")).is_false()


func test_the_rules_reach_the_river() -> void:
	var top: int = DifficultyDefs.count() - 1
	var voyage: VoyageSim = VoyageSim.create(0, 2, 5, 0, 0, top)
	assert_int(voyage.leg.dock_ticks_left).is_equal(25 * LegSim.TICKS_PER_SECOND)
	assert_bool(voyage.has_arrows()).is_false()
	for crate: CrateState in voyage.leg.cargo.crates:
		assert_array(DailyDefs.ZOO).contains([CrateDefs.IDS[crate.type]])
	var inputs: Array[PlayerInput] = SimFixtures.inputs(2)
	voyage.leg.crew.seat_all(voyage.leg.cargo)
	voyage.leg.cargo.place_on_deck(voyage.leg.cargo.crates[0], CargoSim.deck_slot(0))
	SimFixtures.cast_off(voyage.leg, inputs)
	for tick: int in 10 * LegSim.TICKS_PER_SECOND:
		voyage.leg.step(inputs)
	assert_float(voyage.leg.bilge.level).is_greater(0.05)
	var saved: VoyageSim = VoyageSim.from_dict(voyage.to_dict(), 2)
	assert_int(saved.difficulty).is_equal(top)
