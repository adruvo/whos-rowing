extends GdUnitTestSuite
## The four places over the net: the tiller at 150 ms, a late joiner, somebody who leaves and a new
## captain, at every station.

const TICK_MSEC: float = 1000.0 / float(LegSim.TICKS_PER_SECOND)


func _held(row: float, move: Vector2 = Vector2.ZERO) -> PlayerInput:
	var input: PlayerInput = PlayerInput.new()
	input.row = row
	input.move = move
	return input


func _leg_at(at: Vector2) -> LegSim:
	var river: River = SimFixtures.straight(900.0, 24.0, 1.0)
	var leg: LegSim = SimFixtures.leg_on_river(river, 2, [0, 3])
	SimFixtures.cast_off(leg, SimFixtures.inputs(2))
	leg.crew.members[1].state = CrewMember.State.STANDING
	leg.crew.members[1].position = at
	return leg


func _picture(leg: LegSim, ack: int = 0) -> LegSnapshot:
	var picture: LegSnapshot = LegSnapshot.new()
	picture.capture(leg, leg.events, leg.tick)
	picture.player_ack[1] = ack
	return SnapshotCodec.decode(SnapshotCodec.encode(picture))


func test_the_lead_of_the_tiller_shrinks_as_the_captain_catches_up() -> void:
	var lead: TillerLead = TillerLead.new()
	assert_float(lead.lead(0.0)).is_equal(0.0)
	for number: int in range(1, 11):
		lead.step(number, 1.0, 3.0)
	var all: float = lead.lead(0.0)
	assert_float(all).is_greater(0.0)
	assert_float(lead.lead(5.0)).is_between(0.0, all)
	assert_float(lead.lead(10.0)).is_equal_approx(0.0, 0.0001)
	for number: int in range(11, 400):
		lead.step(number, 1.0, 3.0)
	assert_float(absf(lead.lead(311.0))).is_less_equal(TillerLead.MOST)
	lead.clear()
	assert_float(lead.lead(3.0)).is_equal(0.0)


## A guest with a round trip of 150 ms puts the tiller over: the picture has to turn on the next
## frames, not after the trip, and it has to turn on smoothly while the captain's word arrives.
func test_the_tiller_feels_direct_at_150_ms() -> void:
	var leg: LegSim = _leg_at(Station.TILLER_AT)
	leg.boat.velocity = Vector2(0.0, 3.0)
	var guest: GuestView = GuestView.new()
	guest.begin_leg(0, 1, leg.river, BoatSpec.new())
	guest.predictor.tiller.drag = leg.spec.drag_turn
	var queue: InputQueue = InputQueue.new()
	var up: NetConditions = NetConditions.new(150.0, 0.0, 0.0, 3)
	var down: NetConditions = NetConditions.new(150.0, 0.0, 0.0, 4)
	var shown: LegSnapshot = LegSnapshot.new()
	# The same hand without a net, for how fast a boat answers at all.
	var direct: LegSim = _leg_at(Station.TILLER_AT)
	direct.boat.velocity = Vector2(0.0, 3.0)
	var soonest: int = -1
	var first: int = -1
	var before: float = 0.0
	var last: float = 0.0
	var jumps: float = 0.0
	for now: int in range(1, 151):
		var msec: float = float(now) * TICK_MSEC
		var steer: float = 1.0 if now > 60 and now <= 105 else 0.0
		var input: PlayerInput = _held(1.0, Vector2(steer, 0.0))
		up.hold(2, PackedFloat32Array([float(now), steer]).to_byte_array(), false, msec)
		for packet: Dictionary in up.take_due(msec):
			var bytes: PackedByteArray = packet["bytes"]
			var parts: PackedFloat32Array = bytes.to_float32_array()
			queue.push(roundi(parts[0]), _held(1.0, Vector2(parts[1], 0.0)))
		leg.step([PlayerInput.new(), queue.pop()])
		direct.step([PlayerInput.new(), input])
		if now > 60 and soonest < 0 and absf(direct.boat.heading) > 0.01:
			soonest = now - 60
		var picture: LegSnapshot = LegSnapshot.new()
		picture.capture(leg, leg.events, now)
		picture.player_ack[1] = queue.acked
		down.hold(1, SnapshotCodec.encode(picture), false, msec)
		guest.pass_time(BoatSim.DT)
		for packet: Dictionary in down.take_due(msec):
			var bytes: PackedByteArray = packet["bytes"]
			guest.receive(bytes)
		guest.predictor.step(now, input)
		guest.show(shown, BoatSim.DT, 0.0)
		guest.take_events()
		if now == 60:
			before = shown.boat_heading
		if now > 60 and first < 0 and shown.boat_heading - before > 0.01:
			first = now - 60
		if now > 60:
			# Never against the hand, and no step bigger than a turning boat makes.
			jumps = maxf(jumps, absf(shown.boat_heading - last))
			if now <= 105:
				assert_float(shown.boat_heading - last).is_greater(-0.004)
		last = shown.boat_heading
	assert_int(soonest).is_greater(0)
	assert_int(first).is_less_equal(soonest + 1)
	assert_float(jumps).is_less(0.06)
	# In the end both have turned as far.
	assert_float(shown.boat_heading).is_equal_approx(leg.boat.heading, 0.05)


func test_a_late_joiner_sees_who_is_at_which_place() -> void:
	for job: Station.Job in [
		Station.Job.PUMP, Station.Job.POLE, Station.Job.TILLER, Station.Job.CARGO
	]:
		var at: Vector2 = Station.spot_of(job)
		var leg: LegSim = _leg_at(at)
		if job == Station.Job.CARGO:
			leg.cargo.crates[0].position = at + Vector2(0.9, 0.0)
		leg.step([PlayerInput.new(), _held(1.0)])
		assert_int(leg.crew.members[1].job).is_equal(job)
		assert_int(_picture(leg).player_job[1]).is_equal(job)


func test_a_new_captain_finds_every_place_as_it_was() -> void:
	for job: Station.Job in [Station.Job.PUMP, Station.Job.POLE, Station.Job.TILLER]:
		var old: LegSim = _leg_at(Station.spot_of(job))
		old.kits.golden = 1
		old.boat.broken = [2, 5]
		old.step([PlayerInput.new(), _held(1.0)])
		var next: LegSim = SimFixtures.leg_on_river(old.river, 2, [0, 3])
		assert_bool(LegResume.apply(next, _picture(old))).is_true()
		assert_int(next.kits.golden).is_equal(1)
		assert_array(next.boat.broken).is_equal(PackedInt32Array([2, 5]))
		next.step([PlayerInput.new(), _held(1.0)])
		assert_int(next.crew.members[1].job).is_equal(job)


func test_whoever_leaves_a_place_leaves_a_duck_at_the_oar() -> void:
	for job: Station.Job in [Station.Job.PUMP, Station.Job.POLE, Station.Job.TILLER]:
		var leg: LegSim = _leg_at(Station.spot_of(job))
		leg.step([PlayerInput.new(), _held(1.0)])
		leg.set_away(1, true)
		leg.step([PlayerInput.new(), _held(1.0)])
		assert_int(leg.crew.members[1].job).is_equal(Station.Job.NONE)
		assert_bool(leg.is_duck_at(1)).is_true()
		assert_bool(DoubleOar.is_double(leg, 0)).is_false()
		var back: LegSim = leg
		back.set_away(1, false)
		back.step(SimFixtures.inputs(2))
		assert_int(back.crew.members[1].job).is_equal(Station.Job.NONE)
