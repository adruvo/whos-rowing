extends GdUnitTestSuite
## The dock is short and nobody stands about: whoever sits rows crates aboard.


func _row(inputs: Array[PlayerInput], tick: int) -> void:
	for input: PlayerInput in inputs:
		input.row = 1.0 if tick % 30 < OarSim.PULL_TICKS else 0.0


func _leg(players: int) -> LegSim:
	var leg: LegSim = VoyageSim.new(0, players, 3).leg
	leg.crew.seat_all(leg.cargo)
	return leg


func test_a_seated_crew_rows_the_crates_aboard_and_leaves() -> void:
	var leg: LegSim = _leg(4)
	var inputs: Array[PlayerInput] = SimFixtures.inputs(4)
	var hoisted: int = 0
	while leg.phase == LegSim.Phase.DOCK and leg.tick < 1000:
		_row(inputs, leg.tick)
		leg.step(inputs)
		for event: SimEvent in leg.events:
			hoisted += 1 if event.type == SimEvent.Type.HOIST else 0
	assert_int(hoisted).is_equal(mini(leg.cargo.crates.size(), DockHand.ENOUGH))
	assert_int(leg.loaded).is_equal(hoisted)
	assert_int(leg.tick).is_less(12 * LegSim.TICKS_PER_SECOND)
	# What everybody rowed at the dock is no part of the leg.
	assert_int(leg.crew_log.count(CrewLog.Stat.STROKES, 0)).is_equal(0)
	assert_int(leg.rhythm.strokes_total).is_equal(0)


func test_a_seated_crew_that_does_not_row_leaves_with_what_is_aboard() -> void:
	var leg: LegSim = _leg(4)
	var inputs: Array[PlayerInput] = SimFixtures.inputs(4)
	leg.cargo.place_on_deck(leg.cargo.crates[0], CargoSim.deck_slot(0))
	SimFixtures.cast_off(leg, inputs)
	assert_int(leg.phase).is_equal(LegSim.Phase.RIVER)
	assert_int(leg.loaded).is_equal(LegSim.HELPER_CRATES)


func test_the_dock_waits_twenty_seconds_for_the_last_half() -> void:
	var leg: LegSim = _leg(2)
	var inputs: Array[PlayerInput] = SimFixtures.inputs(2)
	leg.crew.members[1].state = CrewMember.State.STANDING
	leg.cargo.place_on_deck(leg.cargo.crates[0], CargoSim.deck_slot(0))
	assert_int(leg.crew.seated_count()).is_equal(1)
	while leg.phase == LegSim.Phase.DOCK and leg.tick < 3000:
		leg.step(inputs)
	assert_int(leg.tick).is_between(DockHand.LAST_CALL - 2, DockHand.LAST_CALL + 2)


func test_a_pilot_that_hoists_sits_down_at_once() -> void:
	var leg: LegSim = VoyageSim.new(0, 2, 3).leg
	var pilots: Array[AutoPilot] = [AutoPilot.new(0, 1), AutoPilot.new(1, 1)]
	pilots[1].hoists = true
	var hoisted: int = 0
	while leg.phase == LegSim.Phase.DOCK and leg.tick < 3000:
		leg.step([pilots[0].step(leg), pilots[1].step(leg)])
		for event: SimEvent in leg.events:
			hoisted += 1 if event.type == SimEvent.Type.HOIST else 0
	assert_int(hoisted).is_greater(1)
	assert_int(leg.tick).is_less(12 * LegSim.TICKS_PER_SECOND)


func test_a_crew_that_promised_the_whole_load_gets_help_with_all_of_it() -> void:
	assert_int(DockHand.enough("")).is_equal(DockHand.ENOUGH)
	assert_int(ContractDefs.index_of("full_load")).is_greater_equal(0)
	var voyage: VoyageSim = VoyageSim.new(0, 4, 3)
	voyage.leg_index = 2
	voyage.contract = "full_load"
	voyage.start_leg()
	var leg: LegSim = voyage.leg
	leg.crew.seat_all(leg.cargo)
	assert_int(leg.cargo.crates.size()).is_greater(DockHand.ENOUGH)
	var inputs: Array[PlayerInput] = SimFixtures.inputs(4)
	while leg.phase == LegSim.Phase.DOCK and leg.tick < 1500:
		_row(inputs, leg.tick)
		leg.step(inputs)
	assert_int(leg.loaded).is_equal(leg.cargo.crates.size())
