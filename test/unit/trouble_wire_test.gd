extends GdUnitTestSuite
## One record for every trouble: how it travels, who joins or takes the helm in the middle of it,
## and what a hostile sender can do with it.


func _record(kind: int) -> TroubleRecord:
	var made: TroubleRecord = TroubleRecord.new()
	made.kind = kind
	made.twist = 3
	made.phase = TroubleRecord.Phase.HERE
	made.mood = TroubleRecord.Mood.WON
	made.who = 4
	made.goods = 7
	made.count = 15
	made.progress = 0.5
	made.place = Vector2(-3.25, 412.5)
	made.way = -1.5
	return made


## A leg in the middle of this trouble, rowed there by pilots who do nothing about it.
func _middle(kind: int, players: int = 2) -> VoyageSim:
	var voyage: VoyageSim = VoyageSim.new(2, players, 77)
	voyage.leg_index = 1
	voyage.start_leg()
	voyage.leg.river.troubles = PackedVector4Array([Vector4(float(kind), 0.0, 62.0, 0.0)])
	TroubleDealer.clear(voyage.leg.river, 62.0)
	var pilots: Array[AutoPilot] = []
	var inputs: Array[PlayerInput] = []
	for slot: int in players:
		pilots.append(AutoPilot.new(slot, 5 + slot))
		pilots[slot].trouble.answer = TroublePilot.Answer.NEVER
		pilots[slot].arms.throws = false
		inputs.append(PlayerInput.new())
	for tick: int in 200 * LegSim.TICKS_PER_SECOND:
		for slot: int in players:
			inputs[slot].copy_from(pilots[slot].step(voyage.leg))
		voyage.leg.step(inputs)
		var trouble: Trouble = voyage.leg.troubles.find(kind)
		if trouble != null and trouble.now.phase == TroubleRecord.Phase.HERE and trouble.ticks > 60:
			return voyage
	return null


func _picture(voyage: VoyageSim) -> LegSnapshot:
	var picture: LegSnapshot = LegSnapshot.new()
	picture.capture(voyage.leg, [], 0)
	picture.leg = voyage.leg_index
	return picture


func test_a_record_is_ten_bytes_and_comes_back() -> void:
	for kind: int in range(1, TroubleDefs.count()):
		var out: StreamPeerBuffer = StreamPeerBuffer.new()
		var boat: Vector2 = Vector2(1.0, 400.0)
		_record(kind).write(out, boat)
		assert_int(out.get_size()).is_equal(TroubleRecord.BYTES)
		out.seek(0)
		var back: TroubleRecord = TroubleRecord.read(out, boat, 4, 8)
		assert_int(back.kind).is_equal(kind)
		assert_int(back.twist).is_equal(3)
		assert_int(back.phase).is_equal(TroubleRecord.Phase.HERE)
		assert_int(back.mood).is_equal(TroubleRecord.Mood.WON)
		assert_int(back.who).is_equal(4)
		assert_int(back.goods).is_equal(7)
		assert_int(back.count).is_equal(15)
		assert_float(back.progress).is_equal_approx(0.5, 0.01)
		assert_vector(back.place).is_equal_approx(Vector2(-3.25, 412.5), Vector2(0.02, 0.02))
		assert_float(back.way).is_equal_approx(-1.5, 0.03)


func test_rubbish_is_clamped() -> void:
	var rng: SimRng = SimRng.new(5)
	for attempt: int in 300:
		var data: StreamPeerBuffer = StreamPeerBuffer.new()
		for byte: int in TroubleRecord.BYTES:
			data.put_u8(rng.range_int(0, 255))
		data.seek(0)
		var back: TroubleRecord = TroubleRecord.read(data, Vector2.ZERO, 2, 3)
		assert_int(back.kind).is_between(0, TroubleDefs.count() - 1)
		assert_int(back.who).is_between(-1, 4)
		assert_int(back.goods).is_between(-1, 2)
		assert_int(back.phase).is_between(0, TroubleRecord.Phase.WON)
		assert_bool(back.place.is_finite()).is_true()


func test_who_joins_late_sees_everybody_who_is_there() -> void:
	for kind: int in range(1, TroubleDefs.Kind.WEDDING):
		var voyage: VoyageSim = _middle(kind)
		(
			assert_object(voyage)
			. override_failure_message("%s never came" % TroubleDefs.IDS[kind])
			. is_not_null()
		)
		if voyage == null:
			continue
		voyage.leg.troubles.broken = 2
		var bytes: PackedByteArray = SnapshotCodec.encode(_picture(voyage))
		var seen: LegSnapshot = SnapshotCodec.decode(bytes)
		assert_int(seen.troubles.size()).is_equal(1)
		assert_int(seen.broken).is_equal(2)
		var now: TroubleRecord = voyage.leg.troubles.active[0].now
		assert_int(seen.troubles[0].kind).is_equal(kind)
		assert_int(seen.troubles[0].phase).is_equal(now.phase)
		assert_int(seen.troubles[0].goods).is_equal(now.goods)
		assert_float(seen.troubles[0].place.distance_to(now.place)).is_less(0.05)


func test_a_new_captain_goes_on_in_the_middle_of_each() -> void:
	for kind: int in range(1, TroubleDefs.Kind.WEDDING):
		var old: VoyageSim = _middle(kind)
		if old == null:
			fail("%s never came" % TroubleDefs.IDS[kind])
			continue
		var seen: LegSnapshot = SnapshotCodec.decode(SnapshotCodec.encode(_picture(old)))
		var voyage: VoyageSim = VoyageSim.handed_over(old.to_dict(), 2, 0, true, seen)
		assert_int(voyage.leg.troubles.active.size()).is_equal(1)
		var trouble: Trouble = voyage.leg.troubles.active[0]
		assert_int(trouble.now.kind).is_equal(kind)
		assert_int(trouble.now.phase).is_equal(TroubleRecord.Phase.HERE)
		var before: float = trouble.now.progress
		var inputs: Array[PlayerInput] = [PlayerInput.new(), PlayerInput.new()]
		for tick: int in 50 * LegSim.TICKS_PER_SECOND:
			voyage.leg.step(inputs)
			if trouble.now.is_over():
				break
		(
			assert_bool(trouble.now.is_over() or trouble.now.progress != before)
			. override_failure_message("%s stands still" % TroubleDefs.IDS[kind])
			. is_true()
		)


func test_only_the_same_one_is_blended() -> void:
	var from: TroubleRecord = _record(1)
	var to: TroubleRecord = _record(1)
	to.place.y += 2.0
	assert_float(TroubleRecord.blend(from, to, 0.5).place.y).is_equal_approx(413.5, 0.001)
	to.phase = TroubleRecord.Phase.WON
	assert_float(TroubleRecord.blend(from, to, 0.5).place.y).is_equal_approx(414.5, 0.001)
