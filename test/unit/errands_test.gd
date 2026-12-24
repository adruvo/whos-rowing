extends GdUnitTestSuite
## The secret errands: what counts as done, who may get which, and that nothing tells on anybody.


func _leg(players: int = 3, types: PackedInt32Array = [0, 1, 9, 3]) -> LegSim:
	var leg: LegSim = SimFixtures.leg_on_river(SimFixtures.straight(), players, types)
	SimFixtures.cast_off(leg, SimFixtures.inputs(players))
	return leg


func _errands(leg: LegSim, slot: int, errand: int) -> ErrandSim:
	var errands: ErrandSim = ErrandSim.new(leg.player_count())
	errands.give(slot, errand)
	errands.watch(leg)
	return errands


func _event(leg: LegSim, type: int, who: int, value: float = 0.0) -> void:
	leg.events.clear()
	leg.events.append(SimEvent.create(type, who, value, Vector2.ZERO))


func test_the_table_is_whole() -> void:
	assert_int(ErrandDefs.count()).is_equal(ErrandDefs.Errand.size())
	assert_int(ErrandDefs.count()).is_greater_equal(16)
	for table: PackedByteArray in [
		ErrandDefs.KINDS, ErrandDefs.CREW, ErrandDefs.GOALS, ErrandDefs.EASY
	]:
		assert_int(table.size()).is_equal(ErrandDefs.count())
	for kind: int in ErrandDefs.Kind.size():
		assert_int(ErrandDefs.KINDS.count(kind)).is_greater_equal(3)
	for errand: int in ErrandDefs.count():
		assert_str(tr(ErrandDefs.text_key(errand))).is_not_equal(ErrandDefs.text_key(errand))


func test_events_finish_the_right_errand_of_the_right_player() -> void:
	var cases: Array[Array] = [
		[ErrandDefs.Errand.CASTAWAY, SimEvent.Type.PULL, 1, 2.0],
		[ErrandDefs.Errand.EAR, SimEvent.Type.PRANK, 0, Pranks.pack(Pranks.Trick.EAR, 1)],
		[ErrandDefs.Errand.HEAD, SimEvent.Type.PRANK, 0, Pranks.pack(Pranks.Trick.HEAD, 1)],
		[ErrandDefs.Errand.OVERBOARD, SimEvent.Type.PLACE, 1, Incident.OVER_THE_RAIL],
	]
	for case: Array in cases:
		var errand: int = case[0]
		var type: int = case[1]
		var who: int = case[2]
		var value: float = case[3]
		var leg: LegSim = _leg()
		var errands: ErrandSim = ErrandSim.new(3)
		errands.give(1, errand)
		errands.give(2, errand)
		_event(leg, type, who, value)
		errands.watch(leg)
		assert_bool(errands.is_done(1)).is_true()
		assert_bool(errands.is_done(2)).is_false()


func test_troublemakers_have_errands_too() -> void:
	var leg: LegSim = _leg(2)
	leg.river.troubles = PackedVector4Array([Vector4(TroubleDefs.Kind.TROLL, 0.0, 200.0, 0.0)])
	assert_bool(ErrandSim.fits(ErrandDefs.Errand.SOLO, leg, 2)).is_true()
	assert_bool(ErrandSim.fits(ErrandDefs.Errand.BITTEN, leg, 2)).is_false()
	assert_bool(ErrandSim.fits(ErrandDefs.Errand.BRIBE, leg, 2)).is_true()
	var cases: Array[Array] = [
		[ErrandDefs.Errand.SOLO, TroubleDefs.Kind.TROLL, Trouble.Beat.SLIP, 1, -1],
		[ErrandDefs.Errand.BITTEN, TroubleDefs.Kind.GOOSE, Trouble.Beat.HURT, 1, -1],
		[ErrandDefs.Errand.BRIBE, TroubleDefs.Kind.GOOSE, Trouble.Beat.PLEASED, -1, 1],
	]
	for case: Array in cases:
		var errand: int = case[0]
		var kind: int = case[1]
		var beat: int = case[2]
		var who: int = case[3]
		var by: int = case[4]
		leg.troubles.active.clear()
		var made: Trouble = leg.troubles.start(leg, Vector4(float(kind), 0.0, 60.0, 0.0))
		made.now.goods = 0
		var errands: ErrandSim = ErrandSim.new(2)
		errands.give(1, errand)
		_event(leg, SimEvent.Type.TROUBLE, Trouble.pack_who(who, by), Trouble.pack(kind, beat))
		errands.watch(leg)
		assert_bool(errands.is_done(1)).is_true()


func test_praise_counts_right_after_a_knock() -> void:
	var leg: LegSim = _leg()
	var errands: ErrandSim = _errands(leg, 0, ErrandDefs.Errand.NICE)
	errands.heard(0, CallDefs.Call.NICE, leg)
	assert_bool(errands.is_done(0)).is_false()
	_event(leg, SimEvent.Type.BUMP, -1)
	errands.watch(leg)
	errands.heard(0, CallDefs.Call.OOPS, leg)
	assert_bool(errands.is_done(0)).is_false()
	leg.tick += ErrandSim.APPLAUSE + 1
	errands.heard(0, CallDefs.Call.NICE, leg)
	assert_bool(errands.is_done(0)).is_false()
	leg.tick -= 60
	errands.heard(0, CallDefs.Call.NICE, leg)
	assert_bool(errands.is_done(0)).is_true()


func test_a_castaway_is_done_after_a_while_or_when_pulled_out() -> void:
	var leg: LegSim = _leg()
	var errands: ErrandSim = _errands(leg, 0, ErrandDefs.Errand.CASTAWAY)
	leg.crew.members[0].state = CrewMember.State.SWIMMING
	for tick: int in ErrandSim.SECOND * 8 - 1:
		errands.watch(leg)
	assert_bool(errands.is_done(0)).is_false()
	errands.watch(leg)
	assert_bool(errands.is_done(0)).is_true()


func test_a_bath_counts_only_without_help() -> void:
	var leg: LegSim = _leg()
	var errands: ErrandSim = _errands(leg, 0, ErrandDefs.Errand.BATH)
	_event(leg, SimEvent.Type.SPLASH, 0)
	errands.watch(leg)
	_event(leg, SimEvent.Type.PULL, 0, 1.0)
	errands.watch(leg)
	_event(leg, SimEvent.Type.CLIMB, 0)
	errands.watch(leg)
	assert_bool(errands.is_done(0)).is_false()
	_event(leg, SimEvent.Type.SPLASH, 0)
	errands.watch(leg)
	_event(leg, SimEvent.Type.CLIMB, 0)
	errands.watch(leg)
	assert_bool(errands.is_done(0)).is_true()


func test_seconds_count_only_without_a_break() -> void:
	var leg: LegSim = _leg()
	var errands: ErrandSim = _errands(leg, 0, ErrandDefs.Errand.NAP)
	var goal: int = ErrandDefs.GOALS[ErrandDefs.Errand.NAP] * LegSim.TICKS_PER_SECOND
	leg.events.clear()
	for tick: int in goal - 10:
		errands.watch(leg)
	assert_int(errands.steps(0)).is_equal(ErrandDefs.GOALS[ErrandDefs.Errand.NAP] - 1)
	_event(leg, SimEvent.Type.STROKE, 0, 1.0)
	errands.watch(leg)
	assert_int(errands.steps(0)).is_equal(0)
	leg.events.clear()
	for tick: int in goal:
		errands.watch(leg)
	assert_bool(errands.is_done(0)).is_true()


func test_staring_and_cuddling_and_the_bow() -> void:
	var leg: LegSim = _leg()
	var me: CrewMember = leg.crew.members[0]
	me.state = CrewMember.State.STANDING
	leg.events.clear()
	var places: Dictionary[int, Vector2] = {
		ErrandDefs.Errand.STARE: BoatSpec.seat_position(1) - Vector2(1.0, 0.0),
		ErrandDefs.Errand.CUDDLE: Vector2.ZERO,
		ErrandDefs.Errand.FIGUREHEAD: Vector2(0.0, 3.0),
	}
	for errand: int in places:
		me.position = places[errand]
		me.facing = PI * 0.5
		me.held = 0 if errand == ErrandDefs.Errand.CUDDLE else -1
		var errands: ErrandSim = _errands(leg, 0, errand)
		for tick: int in ErrandDefs.GOALS[errand] * LegSim.TICKS_PER_SECOND:
			errands.watch(leg)
		assert_bool(errands.is_done(0)).is_true()
	me.facing = -PI * 0.5
	me.held = -1
	me.position = places[ErrandDefs.Errand.STARE]
	var turned: ErrandSim = _errands(leg, 0, ErrandDefs.Errand.STARE)
	for tick: int in 400:
		turned.watch(leg)
	assert_bool(turned.is_done(0)).is_false()


func test_an_answer_makes_the_chorus() -> void:
	var leg: LegSim = _leg()
	var errands: ErrandSim = _errands(leg, 0, ErrandDefs.Errand.CHORUS)
	for round_number: int in 3:
		leg.tick += 100
		_event(leg, SimEvent.Type.HONK, 0)
		errands.watch(leg)
		leg.tick += 40
		_event(leg, SimEvent.Type.HONK, 1)
		errands.watch(leg)
		# The same honk is answered once.
		_event(leg, SimEvent.Type.HONK, 2)
		errands.watch(leg)
		assert_int(errands.steps(0)).is_equal(round_number + 1)
	assert_bool(errands.is_done(0)).is_true()


func test_stop_and_nobody_rows() -> void:
	var leg: LegSim = _leg()
	var errands: ErrandSim = _errands(leg, 0, ErrandDefs.Errand.STANDSTILL)
	leg.events.clear()
	for tick: int in 200:
		errands.watch(leg)
	assert_bool(errands.is_done(0)).is_false()
	errands.heard(0, CallDefs.Call.STOP, leg)
	_event(leg, SimEvent.Type.STROKE, 1, 1.0)
	errands.watch(leg)
	leg.events.clear()
	for tick: int in 3 * LegSim.TICKS_PER_SECOND:
		leg.tick += 1
		errands.watch(leg)
	assert_bool(errands.is_done(0)).is_true()


func test_a_whole_leg_finds_the_last_seat_and_the_finish_on_foot() -> void:
	var leg: LegSim = SimFixtures.leg_on_river(SimFixtures.straight(), 2, [0])
	leg.crew.members[1].state = CrewMember.State.STANDING
	leg.crew.members[1].position = Vector2(0.4, 1.9)
	var errands: ErrandSim = ErrandSim.new(2)
	errands.give(1, ErrandDefs.Errand.LAST_SEAT)
	var inputs: Array[PlayerInput] = SimFixtures.inputs(2)
	for tick: int in 200:
		if tick == 20:
			inputs[1].press_interact()
		leg.step(inputs)
		errands.watch(leg)
	assert_int(leg.phase).is_equal(LegSim.Phase.RIVER)
	assert_bool(errands.is_done(1)).is_true()
	errands.give(0, ErrandDefs.Errand.ON_FOOT)
	leg.crew.members[0].state = CrewMember.State.STANDING
	_event(leg, SimEvent.Type.FINISH, -1)
	errands.watch(leg)
	assert_bool(errands.is_done(0)).is_true()


func test_only_what_can_be_done_is_asked_for() -> void:
	var leg: LegSim = _leg(2)
	assert_bool(ErrandSim.fits(ErrandDefs.Errand.UNDER_BRIDGE, leg, 2)).is_false()
	leg.river.bridges = [100.0]
	assert_bool(ErrandSim.fits(ErrandDefs.Errand.UNDER_BRIDGE, leg, 2)).is_true()
	assert_bool(ErrandSim.fits(ErrandDefs.Errand.PET_SWIM, leg, 2)).is_true()
	assert_bool(ErrandSim.fits(ErrandDefs.Errand.PET_SWIM, _leg(2, [0, 1, 3]), 2)).is_false()
	assert_bool(ErrandSim.fits(ErrandDefs.Errand.NAP, leg, 2)).is_false()
	assert_bool(ErrandSim.fits(ErrandDefs.Errand.NAP, leg, 3)).is_true()
	assert_bool(ErrandSim.fits(ErrandDefs.Errand.HAT, leg, 1)).is_false()
	leg.crew.pranks.bare.fill(1)
	assert_bool(ErrandSim.fits(ErrandDefs.Errand.HAT, leg, 2)).is_false()


func test_the_draw_is_fair_and_not_the_same_twice() -> void:
	var leg: LegSim = _leg(4)
	var times: PackedInt32Array = [0, 0, 0, 0]
	var legs_with: int = 0
	for secret: int in range(1, 41):
		var fault: WhoseFault = WhoseFault.new()
		fault.secret = secret * 7919
		fault.begin_leg(leg, 0, PackedByteArray([0, 0, 0, 0]))
		assert_bool(fault.errands.holders().is_empty()).is_true()
		var seen: PackedInt32Array = PackedInt32Array()
		for index: int in range(1, 5):
			fault.begin_leg(leg, index, PackedByteArray([0, 0, 0, 1]))
			var holders: PackedInt32Array = fault.errands.holders()
			assert_int(holders.size()).is_less_equal(2)
			legs_with += 0 if holders.is_empty() else 1
			for slot: int in holders:
				var errand: int = fault.errands.errands[slot]
				assert_bool(seen.has(errand)).is_false()
				seen.append(errand)
				times[slot] += 1
				if index == 1:
					assert_int(ErrandDefs.EASY[errand]).is_equal(1)
	# A leg without any letter happens: nobody can be sure that there is one.
	assert_int(legs_with).is_between(125, 150)
	# Nobody who is away gets one, the others about the same number.
	assert_int(times[3]).is_equal(0)
	for slot: int in 3:
		assert_int(times[slot]).is_between(55, 105)


func test_switched_off_there_is_nothing() -> void:
	var leg: LegSim = _leg(4)
	var fault: WhoseFault = WhoseFault.new()
	fault.secret = 5
	fault.is_on = false
	fault.bucket = 2
	fault.begin_leg(leg, 2, PackedByteArray([0, 0, 0, 0]))
	_event(leg, SimEvent.Type.BONK, 1)
	fault.watch(leg)
	fault.end_leg(true, PackedByteArray([0, 0, 0, 0]))
	assert_bool(fault.is_sitting()).is_false()
	assert_int(fault.bucket).is_equal(CourtSim.NOBODY)
	assert_bool(fault.errands.holders().is_empty()).is_true()


## Everything a guest ever gets apart from the own letter. A guest who reads every packet must not
## find an errand, nor anything to compute one from.
func test_nothing_public_tells_of_an_errand() -> void:
	var states: PackedStringArray = PackedStringArray()
	for secret: int in [11, 222, 3333]:
		var voyage: VoyageSim = VoyageSim.new(0, 4, 99)
		voyage.fault.secret = secret
		voyage.leg_index = 1
		voyage.start_leg()
		assert_bool(voyage.fault.errands.holders().is_empty()).is_false()
		var state: Dictionary = VoyageState.build(voyage, ["none"], ["A"])
		states.append(str(state))
		assert_str(states[-1]).not_contains(str(secret))
	assert_str(states[1]).is_equal(states[0])
	assert_str(states[2]).is_equal(states[0])


func test_the_letter_travels_and_clamps() -> void:
	var errands: ErrandSim = ErrandSim.new(2)
	errands.give(1, ErrandDefs.Errand.BACKWARDS)
	errands.progress[1] = 3
	var full: PackedByteArray = SecretLetter.create(errands, 1, 2).to_bytes()
	var empty: PackedByteArray = SecretLetter.create(errands, 0, 2).to_bytes()
	assert_int(full.size()).is_equal(empty.size())
	var letter: SecretLetter = SecretLetter.read(full)
	assert_int(letter.errand).is_equal(ErrandDefs.Errand.BACKWARDS)
	assert_int(letter.steps).is_equal(3)
	assert_int(letter.leg).is_equal(2)
	assert_bool(letter.is_done).is_false()
	assert_bool(SecretLetter.read(empty).is_empty()).is_true()
	assert_object(SecretLetter.read(PackedByteArray([1, 2, 3]))).is_null()
	assert_object(SecretLetter.read(PackedByteArray([1, 200, 3, 0]))).is_null()
	assert_int(SecretLetter.read(PackedByteArray([1, 1, 250, 0])).steps).is_equal(1)
