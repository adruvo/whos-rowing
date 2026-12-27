extends GdUnitTestSuite
## Throwing crates (ThrowAim, ThrowSim) and the parcels for the piers (Mail).


## A straight river with a pier on the right bank, two people on the deck, the first one with the
## marked crate in the hands.
func _leg(flow: float = 0.0) -> LegSim:
	var river: River = SimFixtures.straight(400.0, 11.0, flow)
	river.piers = PackedVector4Array([Vector4(8.6, 100.0, 1.0, 2.0)])
	var leg: LegSim = SimFixtures.leg_on_river(river, 2, PackedInt32Array([0, 3, 4]))
	SimFixtures.cast_off(leg, SimFixtures.inputs(2))
	leg.boat.position = Vector2(0.0, 100.0)
	leg.boat.velocity = Vector2.ZERO
	leg.boat.heading = 0.0
	var id: int = leg.mail.crate_for(river, 0, leg.cargo)
	var member: CrewMember = leg.crew.members[0]
	member.state = CrewMember.State.STANDING
	member.position = Vector2(0.5, 0.0)
	member.facing = PI * 0.5
	leg.cargo.pick_up(leg.cargo.crates[id], 0)
	member.held = id
	return leg


func _hold(leg: LegSim, ticks: int) -> void:
	var inputs: Array[PlayerInput] = SimFixtures.inputs(2)
	inputs[0].row = 1.0
	for tick: int in ticks:
		leg.step(inputs)


## Lets go and follows it down. The end of it.
func _let_go(leg: LegSim, ticks: int = 60) -> ThrowSim.End:
	var inputs: Array[PlayerInput] = SimFixtures.inputs(2)
	for tick: int in ticks:
		leg.step(inputs)
		for event: SimEvent in leg.events:
			if event.type == SimEvent.Type.CATCH:
				return ThrowSim.end_of(event.value)
	return ThrowSim.End.TUB


func test_the_longer_the_button_the_farther_it_goes() -> void:
	assert_float(ThrowAim.reach(1)).is_less(ThrowAim.reach(12))
	assert_float(ThrowAim.reach(ThrowAim.FULL)).is_equal(ThrowAim.FAR)
	assert_float(ThrowAim.reach(ThrowAim.FULL * 3)).is_equal(ThrowAim.FAR)
	for distance: float in [3.0, 6.5, 10.0]:
		assert_float(ThrowAim.reach(ThrowAim.charge_for(distance))).is_equal_approx(distance, 0.2)
	assert_float(ThrowRecord.lift(0.5, 8.0)).is_greater(1.5)
	assert_float(ThrowRecord.lift(1.0, 8.0)).is_equal_approx(0.0, 0.001)


func test_help_draws_a_near_throw_only() -> void:
	var near: PackedVector2Array = PackedVector2Array([Vector2(8.0, 0.0)])
	assert_float(ThrowAim.helped(Vector2(6.0, 0.0), near).x).is_greater(6.5)
	assert_float(ThrowAim.helped(Vector2(4.0, 0.0), near).x).is_equal(4.0)


func test_a_crate_keeps_the_speed_of_the_boat() -> void:
	var still: Vector2 = ThrowAim.goal(Vector2.ZERO, Vector2.RIGHT, 6.0, Vector2.ZERO)
	var moving: Vector2 = ThrowAim.goal(Vector2.ZERO, Vector2.RIGHT, 6.0, Vector2(0.0, 3.0))
	assert_vector(still).is_equal_approx(Vector2(6.0, 0.0), Vector2.ONE * 0.01)
	assert_float(moving.y).is_greater(1.5)


func test_one_crate_carries_the_mark_of_the_pier() -> void:
	var leg: LegSim = _leg()
	var marked: int = 0
	for id: int in leg.mail.marks.size():
		marked += 1 if leg.mail.marks[id] == 2 else 0
	assert_int(marked).is_equal(1)
	assert_int(Mail.mark_in(leg.mail.packed(), leg.crew.members[0].held)).is_equal(2)


func test_the_client_catches_pays_and_throws_the_next_one_back() -> void:
	var leg: LegSim = _leg()
	var id: int = leg.crew.members[0].held
	_hold(leg, ThrowAim.charge_for(8.1))
	assert_int(leg.crew.members[0].charge).is_greater(5)
	var end: ThrowSim.End = _let_go(leg)
	assert_int(end).is_equal(ThrowSim.End.RIGHT)
	assert_int(leg.mail.served).is_equal(1)
	assert_int(leg.mail.earned).is_greater_equal(Mail.TIP)
	assert_int(leg.mail.marks[id]).is_equal(0)
	assert_int(leg.cargo.crates[id].zone).is_equal(CrateState.Zone.AIR)
	for tick: int in 90:
		leg.boat.position = Vector2(0.0, 100.0)
		leg.step(SimFixtures.inputs(2))
	assert_bool(leg.cargo.crates[id].is_aboard()).is_true()


func test_the_wrong_crate_comes_back_and_pays_nothing() -> void:
	var leg: LegSim = _leg()
	leg.mail.marks[leg.crew.members[0].held] = 0
	_hold(leg, ThrowAim.charge_for(8.1))
	assert_int(_let_go(leg)).is_equal(ThrowSim.End.WRONG)
	assert_int(leg.mail.earned).is_equal(0)
	assert_int(leg.mail.served).is_equal(0)


func test_a_short_throw_is_a_miss_and_can_be_fished_out() -> void:
	var leg: LegSim = _leg()
	var id: int = leg.crew.members[0].held
	_hold(leg, 5)
	assert_int(_let_go(leg)).is_equal(ThrowSim.End.MISS)
	assert_int(leg.cargo.crates[id].zone).is_equal(CrateState.Zone.WATER)
	assert_int(leg.mail.tries).is_equal(1)


func test_a_friend_on_the_feet_catches_and_one_on_the_bench_wears_it() -> void:
	for is_up: bool in [true, false]:
		var leg: LegSim = _leg()
		var id: int = leg.crew.members[0].held
		var friend: CrewMember = leg.crew.members[1]
		if is_up:
			friend.state = CrewMember.State.STANDING
			friend.position = Vector2(0.0, -2.4)
		var way: Vector2 = friend.position - leg.crew.members[0].position
		leg.crew.members[0].facing = atan2(way.x, way.y)
		_hold(leg, ThrowAim.charge_for(way.length()))
		assert_int(_let_go(leg)).is_equal(ThrowSim.End.FRIEND if is_up else ThrowSim.End.HEAD)
		assert_int(friend.held).is_equal(id)
		assert_int(leg.cargo.crates[id].holder).is_equal(1)


func test_nobody_throws_at_the_dock_or_with_empty_hands() -> void:
	var member: CrewMember = CrewMember.new()
	assert_int(CrewMotion.swing(member, 1.0)).is_equal(0)
	assert_int(member.charge).is_equal(0)
	member.held = 2
	CrewMotion.swing(member, 1.0)
	assert_int(member.charge).is_equal(1)
	assert_int(CrewMotion.swing(member, 0.0)).is_equal(1)
	assert_int(member.charge).is_equal(0)


func test_a_miss_and_a_parcel_on_a_head_are_photographs() -> void:
	var faces: PackedVector2Array = PackedVector2Array([Vector2.ZERO, Vector2.ONE])
	var miss: SimEvent = SimEvent.create(
		SimEvent.Type.CATCH, 1, float(ThrowSim.End.MISS * SimEvent.DUCK + 1), Vector2.ZERO
	)
	assert_int(Incident.of(miss, faces, 5).kind).is_equal(Incident.Kind.MISS)
	assert_int(Incident.of(miss, faces, 5).who).is_equal(1)
	var head: SimEvent = SimEvent.create(
		SimEvent.Type.CATCH, 1, float(ThrowSim.End.HEAD * SimEvent.DUCK), Vector2.ZERO
	)
	assert_int(Incident.of(head, faces, 5).kind).is_equal(Incident.Kind.PARCEL)
	assert_int(Incident.of(head, faces, 5).who).is_equal(0)
	assert_int(Incident.of(head, faces, 5).by).is_equal(1)


func test_a_leg_pays_what_the_piers_paid() -> void:
	var result: LegResult = LegResult.new()
	result.mail_pay = 40
	assert_int(result.total()).is_equal(40)
	assert_int(LegResult.from_dict(result.to_dict()).mail_pay).is_equal(40)


func test_what_hangs_in_an_arm_is_not_missing_from_a_full_load() -> void:
	var leg: LegSim = _leg()
	for index: int in leg.cargo.crates.size():
		leg.cargo.place_on_deck(leg.cargo.crates[index], CargoSim.deck_slot(index))
	leg.contract = "full_load"
	leg.phase = LegSim.Phase.DONE
	leg.outcome = LegResult.Outcome.DELIVERED
	var find: PackedVector4Array = PackedVector4Array([Vector4(3.0, 50.0, 0.0, 5.0)])
	leg.cargo.moor(find)
	assert_int(Contract.pay(leg.contract, leg)).is_greater(0)


func test_jugglers_draw_a_throw_that_misses() -> void:
	var near: PackedVector2Array = PackedVector2Array([Vector2(8.0, 0.0)])
	assert_float(ThrowAim.helped(Vector2(4.0, 0.0), near, true).x).is_greater(6.9)
	assert_float(ThrowAim.helped(Vector2(3.0, 0.0), near, true).x).is_equal(3.0)
	for step: int in 4:
		assert_bool(BoatSpec.from_upgrades({"circus": step}, 2).has_jugglers).is_equal(step >= 2)
