extends GdUnitTestSuite
## Arms, marks and crates in the air in a snapshot, and a new captain in the middle of them.


func _voyage(players: int = 2) -> VoyageSim:
	var voyage: VoyageSim = VoyageSim.new(2, players, 77)
	voyage.leg_index = 1
	voyage.start_leg()
	voyage.leg.river.troubles.clear()
	var inputs: Array[PlayerInput] = SimFixtures.inputs(players)
	for index: int in 3:
		voyage.leg.cargo.place_on_deck(voyage.leg.cargo.crates[index], CargoSim.deck_slot(index))
	voyage.leg.crew.seat_all(voyage.leg.cargo)
	SimFixtures.cast_off(voyage.leg, inputs)
	return voyage


func _throw(voyage: VoyageSim) -> int:
	var leg: LegSim = voyage.leg
	var member: CrewMember = leg.crew.members[0]
	member.state = CrewMember.State.STANDING
	member.position = Vector2(0.5, 0.0)
	member.facing = PI * 0.5
	leg.cargo.pick_up(leg.cargo.crates[0], 0)
	member.held = 0
	var inputs: Array[PlayerInput] = SimFixtures.inputs(2)
	inputs[0].row = 1.0
	for tick: int in 14:
		leg.step(inputs)
	inputs[0].row = 0.0
	for tick: int in 4:
		leg.step(inputs)
	return 0


func _picture(voyage: VoyageSim) -> LegSnapshot:
	var picture: LegSnapshot = LegSnapshot.new()
	picture.capture(voyage.leg, [], 0)
	picture.leg = voyage.leg_index
	return picture


func test_a_crate_in_the_air_travels() -> void:
	var voyage: VoyageSim = _voyage()
	_throw(voyage)
	assert_int(voyage.leg.cargo.crates[0].zone).is_equal(CrateState.Zone.AIR)
	voyage.leg.arms.fallen = 1
	voyage.leg.mail.served = 5
	voyage.leg.mail.earned = 321
	var sent: LegSnapshot = _picture(voyage)
	var back: LegSnapshot = SnapshotCodec.decode(SnapshotCodec.encode(sent))
	assert_int(back.throws.size()).is_equal(1)
	assert_int(back.throws[0].crate).is_equal(0)
	assert_int(back.throws[0].ticks).is_equal(sent.throws[0].ticks)
	assert_vector(back.throws[0].goal).is_equal_approx(sent.throws[0].goal, Vector2.ONE * 0.02)
	assert_int(back.crate_zone[0]).is_equal(CrateState.Zone.AIR)
	assert_int(back.marks).is_equal(sent.marks)
	assert_int(back.served).is_equal(5)
	assert_int(back.mail_pay).is_equal(321)
	assert_bool(ArmSim.is_fallen_in(back.arms, 0)).is_true()
	assert_object(back.throw_of(0)).is_not_null()
	assert_object(back.throw_of(1)).is_null()


func test_between_two_pictures_a_crate_is_between_them() -> void:
	var voyage: VoyageSim = _voyage()
	_throw(voyage)
	var a: LegSnapshot = _picture(voyage)
	voyage.leg.step(SimFixtures.inputs(2))
	var b: LegSnapshot = _picture(voyage)
	var mix: LegSnapshot = LegSnapshot.new()
	mix.blend(a, b, 0.5)
	var middle: float = (a.throws[0].share() + b.throws[0].share()) * 0.5
	assert_float(mix.throws[0].share()).is_equal_approx(middle, 0.001)
	assert_float(b.throws[0].late).is_equal(0.0)


func test_arms_that_go_back_travel_and_come_forward_again() -> void:
	var voyage: VoyageSim = _voyage()
	var picture: LegSnapshot = _picture(voyage)
	picture.player_state[1] = CrewMember.State.STANDING
	picture.player_held[1] = 2
	picture.player_charge[1] = 19
	var back: LegSnapshot = SnapshotCodec.decode(SnapshotCodec.encode(picture))
	assert_int(back.player_charge[1]).is_equal(19)
	assert_int(back.player_state[1]).is_equal(CrewMember.State.STANDING)
	assert_int(back.player_stun[1]).is_equal(0)
	assert_int(back.player_charge[0]).is_equal(0)


func test_a_new_captain_lets_it_land_where_it_was_going() -> void:
	var voyage: VoyageSim = _voyage()
	_throw(voyage)
	var goal: Vector2 = voyage.leg.throws.flying[0].goal
	var picture: LegSnapshot = SnapshotCodec.decode(SnapshotCodec.encode(_picture(voyage)))
	var other: VoyageSim = _voyage()
	LegResume.apply(other.leg, picture)
	assert_int(other.leg.throws.flying.size()).is_equal(1)
	assert_int(other.leg.cargo.crates[0].zone).is_equal(CrateState.Zone.AIR)
	var landed: Vector2 = Vector2.INF
	for tick: int in 60:
		other.leg.step(SimFixtures.inputs(2))
		for event: SimEvent in other.leg.events:
			if event.type == SimEvent.Type.CATCH:
				landed = event.position
	assert_vector(landed).is_equal_approx(goal, Vector2.ONE * 0.05)


func test_a_new_captain_knows_the_arm_and_what_hangs_in_it() -> void:
	var voyage: VoyageSim = _voyage()
	var fork: RiverFork = voyage.leg.river.forks[0]
	voyage.leg.river.wish = -1
	var y: float = (fork.start + fork.end) * 0.5
	voyage.leg.river.side = -1
	voyage.leg.boat.position = Vector2(voyage.leg.river.lane_x_at(y), y)
	var picture: LegSnapshot = SnapshotCodec.decode(SnapshotCodec.encode(_picture(voyage)))
	var other: VoyageSim = _voyage()
	LegResume.apply(other.leg, picture)
	assert_int(other.leg.river.side).is_equal(-1)
	assert_int(other.leg.cargo.crates.size()).is_equal(voyage.leg.cargo.crates.size())
	for crate: CrateState in voyage.leg.cargo.crates:
		var twin: CrateState = other.leg.cargo.crates[crate.id]
		assert_int(twin.arm).is_equal(crate.arm)
		if crate.zone == CrateState.Zone.MOORED:
			assert_vector(twin.position).is_equal_approx(crate.position, Vector2.ONE * 0.01)


func test_rubbish_does_not_become_a_throw() -> void:
	var rng: SimRng = SimRng.new(8)
	for attempt: int in 200:
		var data: StreamPeerBuffer = StreamPeerBuffer.new()
		for byte: int in ThrowRecord.BYTES:
			data.put_u8(rng.range_int(0, 255))
		data.seek(0)
		var made: ThrowRecord = ThrowRecord.read(data, Vector2.ZERO, 4)
		assert_int(made.crate).is_between(0, 3)
		assert_float(made.share()).is_between(0.0, 1.0)
	var cut: PackedByteArray = SnapshotCodec.encode(_picture(_voyage()))
	assert_object(SnapshotCodec.decode(cut.slice(0, cut.size() - 9))).is_null()
