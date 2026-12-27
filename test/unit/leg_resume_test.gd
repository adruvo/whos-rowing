extends GdUnitTestSuite
## A guest takes the helm: the leg goes on from the last picture (LegResume), the voyage from the
## last state (VoyageSim.handed_over).


## A voyage rowed for so many seconds of its second leg by two pilots.
func _rowed(seconds: int) -> VoyageSim:
	var voyage: VoyageSim = VoyageSim.new(0, 2, 77)
	voyage.leg_index = 1
	voyage.coins = 123
	voyage.upgrades = {"racer": 2}
	voyage.start_leg()
	var pilots: Array[AutoPilot] = [AutoPilot.new(0, 5), AutoPilot.new(1, 5)]
	for tick: int in seconds * LegSim.TICKS_PER_SECOND:
		voyage.leg.step([pilots[0].step(voyage.leg), pilots[1].step(voyage.leg)])
	return voyage


func _picture(voyage: VoyageSim) -> LegSnapshot:
	var picture: LegSnapshot = LegSnapshot.new()
	picture.capture(voyage.leg, [], 0)
	picture.leg = voyage.leg_index
	return picture


func test_the_boat_goes_on_exactly_where_it_was() -> void:
	var old: VoyageSim = _rowed(30)
	var picture: LegSnapshot = _picture(old)
	assert_int(old.leg.phase).is_equal(LegSim.Phase.RIVER)
	picture.water = 0.4
	picture.ducklings = 5
	var voyage: VoyageSim = VoyageSim.handed_over(old.to_dict(), 2, 0, true, picture)
	assert_int(voyage.phase).is_equal(VoyageSim.Phase.LEG)
	assert_int(voyage.leg_index).is_equal(1)
	assert_int(voyage.coins).is_equal(123)
	assert_int(voyage.level("racer")).is_equal(2)
	var leg: LegSim = voyage.leg
	var y: float = old.leg.boat.position.y
	assert_float(leg.boat.position.y).is_equal_approx(y, 0.01)
	assert_float(leg.boat.position.x).is_equal_approx(old.leg.boat.position.x, 0.01)
	assert_float(leg.boat.heading).is_equal_approx(old.leg.boat.heading, 0.001)
	for seat: int in leg.oars.size():
		assert_int(leg.oars[seat].phase).is_equal(old.leg.oars[seat].phase)
	assert_int(leg.phase).is_equal(LegSim.Phase.RIVER)
	assert_int(leg.river_ticks).is_between(old.leg.river_ticks - 2, old.leg.river_ticks + 2)
	assert_int(leg.cargo.aboard_count()).is_equal(old.leg.cargo.aboard_count())
	assert_int(leg.loaded).is_equal(old.leg.loaded)
	assert_float(leg.bilge.level).is_equal_approx(0.4, 0.001)
	assert_int(leg.ducklings).is_equal(5 & Ducklings.ALL)
	for member: CrewMember in leg.crew.members:
		assert_int(member.state).is_equal(old.leg.crew.members[member.slot].state)
	assert_array(leg.river.rocks).is_equal(old.leg.river.rocks)


func test_at_the_dock_the_load_and_the_time_stay() -> void:
	var old: VoyageSim = _rowed(4)
	assert_int(old.leg.phase).is_equal(LegSim.Phase.DOCK)
	var voyage: VoyageSim = VoyageSim.handed_over(old.to_dict(), 2, 0, true, _picture(old))
	assert_int(voyage.leg.phase).is_equal(LegSim.Phase.DOCK)
	assert_int(voyage.leg.dock_ticks_left).is_equal(old.leg.dock_ticks_left)
	assert_int(voyage.leg.cargo.aboard_count()).is_equal(old.leg.cargo.aboard_count())
	var held: int = old.leg.cargo.count_in(CrateState.Zone.HELD)
	assert_int(voyage.leg.cargo.count_in(CrateState.Zone.HELD)).is_equal(held)


func test_who_stands_or_carries_goes_on_standing_and_carrying() -> void:
	var old: VoyageSim = _rowed(30)
	var picture: LegSnapshot = _picture(old)
	picture.player_state[1] = CrewMember.State.STANDING
	picture.player_position[1] = Vector2(0.2, 1.0)
	picture.player_held[1] = 0
	picture.crate_zone[0] = CrateState.Zone.HELD
	picture.crate_zone[1] = CrateState.Zone.HELD
	var leg: LegSim = VoyageSim.handed_over(old.to_dict(), 2, 0, true, picture).leg
	assert_int(leg.crew.members[1].state).is_equal(CrewMember.State.STANDING)
	assert_int(leg.crew.members[1].held).is_equal(0)
	assert_int(leg.cargo.crates[0].holder).is_equal(1)
	# Nobody in the picture has the other one: it lies on the deck.
	assert_int(leg.cargo.crates[1].zone).is_equal(CrateState.Zone.DECK)


func test_the_yard_is_handed_over_as_a_yard_and_a_foreign_picture_is_not_used() -> void:
	var old: VoyageSim = _rowed(1)
	var picture: LegSnapshot = _picture(old)
	old.phase = VoyageSim.Phase.SHOP
	var yard: VoyageSim = VoyageSim.handed_over(old.to_dict(), 2, 0, false, picture)
	assert_int(yard.phase).is_equal(VoyageSim.Phase.SHOP)
	assert_int(yard.coins).is_equal(123)
	var next: VoyageSim = VoyageSim.handed_over(old.to_dict(), 2, 0, true, picture)
	assert_int(next.leg_index).is_equal(2)
	assert_int(next.leg.tick).is_equal(0)
	assert_bool(LegResume.apply(next.leg, null)).is_false()
	assert_object(VoyageSim.handed_over({}, 2, 0, true, picture)).is_null()


func test_a_failed_contract_does_not_come_back_to_life() -> void:
	var old: VoyageSim = _rowed(30)
	var picture: LegSnapshot = _picture(old)
	picture.contract = Contract.State.FAILED
	var voyage: VoyageSim = _rowed(1)
	voyage.leg.contract = "dry"
	assert_bool(LegResume.apply(voyage.leg, picture)).is_true()
	assert_str(voyage.leg.contract).is_empty()


func test_stolen_hats_stay_and_the_letters_are_void() -> void:
	var old: VoyageSim = _rowed(60)
	old.fault.bucket = 1
	old.leg.crew.pranks.hat_at[0] = 1
	var picture: LegSnapshot = _picture(old)
	assert_int(picture.player_hat[0]).is_equal(1)
	var next: VoyageSim = VoyageSim.handed_over(old.to_dict(), 2, 0, true, picture)
	assert_array(Array(next.leg.crew.pranks.hat_at)).is_equal([1, 1])
	assert_bool(next.leg.crew.pranks.wears_other(1)).is_true()
	assert_int(next.fault.bucket).is_equal(1)
	assert_bool(next.fault.is_void).is_true()
	assert_bool(next.fault.errands.has(0) or next.fault.errands.has(1)).is_false()
	# The new captain has a secret of its own from the next leg on.
	next.fault.secret = 99
	next.leg_index = 2
	next.start_leg()
	assert_bool(next.fault.is_void).is_false()
