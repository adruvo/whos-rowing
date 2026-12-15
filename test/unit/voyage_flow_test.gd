extends GdUnitTestSuite
## How a crew gets from one leg and one voyage to the next.


func test_after_the_end_the_crew_votes_for_another_voyage() -> void:
	var voyage: VoyageSim = VoyageSim.new(0, 3, 11)
	voyage.set_ready(0)
	assert_bool(voyage.is_everyone_ready()).is_false()
	voyage.phase = VoyageSim.Phase.ENDED
	voyage.set_ready(0)
	voyage.set_ready(1)
	assert_bool(voyage.is_everyone_ready()).is_false()
	voyage.away[2] = 1
	assert_bool(voyage.is_everyone_ready()).is_true()
	voyage.away.fill(1)
	assert_bool(voyage.is_everyone_ready()).is_false()


func test_the_yard_patches_a_wreck_for_free_but_only_to_the_half() -> void:
	for hull: float in [5.0, 90.0]:
		var voyage: VoyageSim = VoyageSim.new(0, 1, 11)
		voyage.phase = VoyageSim.Phase.RESULT
		voyage.hull = hull
		voyage.leg.boat.hull = hull
		voyage.set_ready(0)
		assert_int(voyage.phase).is_equal(VoyageSim.Phase.SHOP)
		var least: float = voyage.hull_max() * DifficultyDefs.yard_hull(DifficultyDefs.Level.NORMAL)
		assert_float(voyage.hull_now()).is_equal_approx(maxf(hull, least), 0.01)
