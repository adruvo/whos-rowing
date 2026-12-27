extends GdUnitTestSuite
## The river court: which pictures, who gets the bucket, what is paid and when it is over.

const HERE: PackedByteArray = [0, 0, 0, 0]


func _picture(kind: Incident.Kind, who: int, by: int = -1, tick: int = 100) -> Incident:
	return Incident.create(kind, who, by, tick)


func _court(errands: ErrandSim = null, had: int = 0, away: PackedByteArray = HERE) -> CourtSim:
	var pictures: Array[Incident] = [
		_picture(Incident.Kind.BONK, 1), _picture(Incident.Kind.HAT, 2, 1)
	]
	return CourtSim.new(pictures, errands, away, had)


## Steps until the next part, returns the seconds it took.
func _next(court: CourtSim) -> float:
	var spent: float = 0.0
	while spent < 60.0:
		spent += 0.1
		if court.step(0.1):
			break
	return spent


func test_the_verdict_is_what_most_point_at() -> void:
	var court: CourtSim = _court()
	for slot: int in [0, 1, 3]:
		assert_bool(court.point(slot, 2)).is_true()
	assert_bool(court.point(2, CourtSim.DUCK)).is_true()
	_next(court)
	assert_int(court.stage).is_equal(CourtSim.Stage.VERDICT)
	assert_int(court.guilty).is_equal(2)
	assert_int(court.wears).is_equal(2)


func test_a_point_can_be_changed_but_not_faked() -> void:
	var court: CourtSim = _court(null, 0, PackedByteArray([0, 0, 0, 1]))
	assert_bool(court.point(0, 1)).is_true()
	assert_bool(court.point(0, 2)).is_true()
	assert_int(court.points[0]).is_equal(2)
	for wrong: int in [-1, 3, 4, 6, 99]:
		assert_bool(court.point(0, wrong)).is_false()
	assert_bool(court.point(3, 1)).is_false()
	assert_bool(court.point(9, 1)).is_false()
	_next(court)
	assert_bool(court.point(1, 0)).is_false()


func test_a_tie_goes_to_who_is_in_more_pictures_or_to_the_duck() -> void:
	var court: CourtSim = _court()
	court.point(0, 1)
	court.point(1, 2)
	_next(court)
	assert_bool(court.was_tie).is_true()
	assert_int(court.guilty).is_equal(1)
	court = _court()
	court.point(1, 0)
	court.point(0, 3)
	_next(court)
	assert_int(court.guilty).is_equal(CourtSim.DUCK)
	# Nobody pointed at anybody.
	court = _court()
	_next(court)
	assert_int(court.guilty).is_equal(CourtSim.DUCK)


## The same one is pointed at after every leg. The bucket still goes around.
func test_nobody_wears_the_bucket_twice_before_everybody_had_it() -> void:
	var had: int = 0
	var worn: Array[int] = []
	var last: int = -9
	for leg: int in 8:
		var court: CourtSim = _court(null, had)
		for slot: int in [1, 2, 3]:
			court.point(slot, 0)
		court.point(0, 1 + leg % 3)
		_next(court)
		assert_int(court.guilty).is_equal(0)
		assert_int(court.wears).is_not_equal(last)
		last = court.wears
		worn.append(last)
		had = court.had_after()
	assert_int(worn.count(0)).is_less_equal(3)


func test_all_have_pointed_ends_it_early_and_nobody_waits_long() -> void:
	var court: CourtSim = _court()
	assert_float(_next(court)).is_equal_approx(CourtSim.POINTING, 0.3)
	court = _court()
	for slot: int in 4:
		court.point(slot, CourtSim.DUCK)
	assert_float(_next(court)).is_less(5.0)
	for slot: int in 4:
		court.skip(slot)
	assert_float(_next(court)).is_less(0.3)
	assert_bool(court.is_over()).is_true()


func test_the_longest_court_is_under_twenty_five_seconds() -> void:
	var errands: ErrandSim = ErrandSim.new(4)
	errands.give(0, 3)
	var court: CourtSim = _court(errands)
	var spent: float = 0.0
	while not court.is_over():
		spent += _next(court)
	assert_float(spent).is_less(20.0)


func test_an_errand_nobody_noticed_pays_double() -> void:
	var errands: ErrandSim = ErrandSim.new(4)
	for slot: int in [0, 1, 2]:
		errands.give(slot, slot)
	errands.done[0] = 1
	errands.done[1] = 1
	var court: CourtSim = _court(errands)
	court.point(0, 2)
	court.point(1, 2)
	court.point(2, 1)
	court.point(3, 1)
	_next(court)
	# 0 did it unseen, 1 was caught by 2 and 3, the errand of 2 was not done.
	assert_array(Array(court.tickets)).is_equal([2, 1, 1, 1])
	var lost: CourtSim = CourtSim.new([], errands, HERE, 0, false)
	_next(lost)
	assert_int(lost.tickets[0]).is_equal(0)


func test_the_state_tells_nothing_before_its_time() -> void:
	var errands: ErrandSim = ErrandSim.new(4)
	errands.give(3, 5)
	var court: CourtSim = _court(errands)
	court.point(0, 2)
	var early: Dictionary = court.to_state()
	assert_bool(early.has("points") or early.has("letters") or early.has("guilty")).is_false()
	assert_array(early["pointed"]).is_equal([1, 0, 0, 0])
	# Whether the letters come at all is not told either.
	assert_str(str(early)).is_equal(str(_same_without_errands().to_state()))
	_next(court)
	assert_bool(court.to_state().has("letters")).is_false()
	_next(court)
	assert_array(court.to_state()["letters"]).is_equal([[3, 5, 0, 0]])
	_next(court)
	assert_bool(court.is_over()).is_true()


func _same_without_errands() -> CourtSim:
	var court: CourtSim = _court()
	court.point(0, 2)
	return court


func test_alone_the_duck_points_at_you() -> void:
	var court: CourtSim = CourtSim.new(
		[_picture(Incident.Kind.SWIM, 0)], null, PackedByteArray([0]), 0
	)
	court.point(0, CourtSim.DUCK)
	assert_float(_next(court)).is_less(4.0)
	assert_int(court.guilty).is_equal(0)
	# And the next time it is the turn of the duck.
	var again: CourtSim = CourtSim.new(
		[_picture(Incident.Kind.SWIM, 0)], null, PackedByteArray([0]), court.had_after()
	)
	_next(again)
	assert_int(again.wears).is_equal(CourtSim.DUCK)


func test_somebody_who_leaves_is_no_suspect_and_nobody_waits() -> void:
	var court: CourtSim = _court()
	court.point(0, 1)
	court.point(2, 3)
	court.point(3, 0)
	court.set_away(1, true)
	assert_int(court.points[0]).is_equal(CourtSim.NOBODY)
	court.point(0, 3)
	assert_float(_next(court)).is_less(5.0)
	assert_int(court.guilty).is_equal(3)
	# Somebody who joins now has a voice.
	court = _court(null, 0, PackedByteArray([0, 0]))
	court.set_away(2, false)
	assert_bool(court.point(2, 0)).is_true()


func test_the_court_shows_what_there_is_a_photograph_of() -> void:
	var diary: IncidentLog = IncidentLog.new()
	diary.note(_picture(Incident.Kind.BONK, 0, -1, 100))
	diary.note(_picture(Incident.Kind.SWIM, 1, -1, 400))
	diary.note(_picture(Incident.Kind.CRASH, 2, -1, 900))
	var here: PackedInt32Array = PackedInt32Array([0, 1, 2])
	var good: Callable = func(incident: Incident) -> bool: return incident.who == 1
	var chosen: Array[Incident] = diary.choose(3, here, -1, good)
	assert_int(chosen.size()).is_equal(1)
	assert_int(chosen[0].who).is_equal(1)
	# None at all is a machine that takes no pictures: the lines are still told.
	var none: Callable = func(_incident: Incident) -> bool: return false
	assert_int(diary.choose(3, here, -1, none).size()).is_equal(3)


func test_pictures_are_of_different_people_and_things() -> void:
	var diary: IncidentLog = IncidentLog.new()
	for tick: int in 5:
		diary.note(_picture(Incident.Kind.BONK, 0, -1, 100 + tick * 200))
	diary.note(_picture(Incident.Kind.SWIM, 1, -1, 50))
	diary.note(_picture(Incident.Kind.CRASH, 2, -1, 2000))
	var chosen: Array[Incident] = diary.choose(3, PackedInt32Array([0, 1, 2]))
	assert_int(chosen.size()).is_equal(3)
	assert_int(chosen[0].who).is_equal(1)
	assert_int(chosen[2].who).is_equal(2)
	# The same thing to the same one again would be the same words twice.
	assert_int(diary.choose(3, PackedInt32Array([0])).size()).is_equal(1)
	# Who is not here any more is in no picture.
	for picture: Incident in diary.choose(3, PackedInt32Array([1, 2])):
		assert_int(picture.who).is_not_equal(0)


func test_a_bridge_and_its_splash_are_one_moment() -> void:
	var diary: IncidentLog = IncidentLog.new()
	diary.note(_picture(Incident.Kind.BONK, 0, -1, 100))
	diary.note(_picture(Incident.Kind.SWIM, 0, -1, 100))
	assert_int(diary.incidents.size()).is_equal(1)
	diary.note(_picture(Incident.Kind.SWIM, 1, -1, 100))
	diary.note(_picture(Incident.Kind.TIP, 1, -1, 101))
	assert_int(diary.incidents.size()).is_equal(2)
	assert_int(diary.incidents[1].kind).is_equal(Incident.Kind.TIP)
	for tick: int in 60:
		diary.note(_picture(Incident.Kind.CRASH, 0, -1, 1000 + tick * 100))
	assert_int(diary.incidents.size()).is_equal(IncidentLog.MOST)


## Rowing badly is never in a picture.
func test_no_picture_of_a_bad_stroke() -> void:
	var faces: PackedVector2Array = [Vector2.ZERO, Vector2(1.0, 0.0)]
	for type: int in [
		SimEvent.Type.CRAB, SimEvent.Type.SLIP, SimEvent.Type.STROKE, SimEvent.Type.DENY
	]:
		assert_object(Incident.of(SimEvent.create(type, 1, 1.0, Vector2.ZERO), faces, 5)).is_null()
	assert_int(Incident.IDS.size()).is_equal(Incident.Kind.size())
	assert_int(Incident.WEIGHTS.size()).is_equal(Incident.Kind.size())
	assert_int(PhotoBooth.DELAYS.size()).is_equal(Incident.Kind.size())
	assert_int(PhotoBooth.PATIENCE.size()).is_equal(Incident.Kind.size())
	assert_int(Incident.WEIGHTS.size()).is_equal(Incident.Kind.size())
	var crash: SimEvent = SimEvent.create(SimEvent.Type.BUMP, -1, 3.0, Vector2(1.2, 0.0))
	assert_int(Incident.of(crash, faces, 5).who).is_equal(1)
	for kind: int in Incident.Kind.size():
		assert_str(tr(Incident.text_key(kind))).is_not_equal(Incident.text_key(kind))


func test_the_voyage_holds_the_court_before_the_pay_slip() -> void:
	var voyage: VoyageSim = VoyageSim.new(0, 2, 11)
	voyage.fault.diary.note(_picture(Incident.Kind.BONK, 1))
	voyage.leg.cargo.crates[0].zone = CrateState.Zone.DECK
	voyage.leg.phase = LegSim.Phase.DONE
	voyage.leg.outcome = LegResult.Outcome.DELIVERED
	voyage._finish_leg()
	assert_int(voyage.phase).is_equal(VoyageSim.Phase.RESULT)
	assert_bool(voyage.fault.is_sitting()).is_true()
	# A click on "go on" does not open the yard behind the court.
	voyage.set_ready(0)
	voyage.set_ready(1)
	assert_int(voyage.phase).is_equal(VoyageSim.Phase.RESULT)
	assert_int(voyage.ready.count(1)).is_equal(0)
	voyage.fault.court.point(0, 1)
	voyage.fault.court.point(1, 1)
	for tick: int in 400:
		voyage.wait(0.05)
	assert_bool(voyage.fault.is_sitting()).is_false()
	assert_int(voyage.fault.bucket).is_equal(1)
	assert_array(VoyageState.build(voyage, ["crown", "fez"], ["A", "B"])["hats"]).is_equal(
		["crown", "bucket"]
	)
	# The next captain knows who wears it, and nothing else.
	var data: Dictionary = voyage.to_dict()
	assert_int(VoyageSim.from_dict(data, 2).fault.bucket).is_equal(1)
	data["fault"] = {"bucket": 77, "had": -5}
	assert_int(VoyageSim.from_dict(data, 2).fault.bucket).is_equal(CourtSim.NOBODY)
	voyage.set_ready(0)
	voyage.set_ready(1)
	assert_int(voyage.phase).is_equal(VoyageSim.Phase.SHOP)


func test_bots_point_at_somebody_else() -> void:
	var dice: SimRng = SimRng.new(4)
	var hits: int = 0
	for turn: int in 200:
		var at: int = ErrandPilot.suspect_of(_court().to_state(), 0, dice)
		assert_int(at).is_not_equal(0)
		hits += 1 if at == 1 else 0
	assert_int(hits).is_between(70, 170)


func test_troublemakers_come_into_the_court() -> void:
	var faces: PackedVector2Array = [Vector2(0.0, 5.0), Vector2(1.0, 0.0)]
	var cases: Array[Array] = [
		[TroubleDefs.Kind.GOOSE, Trouble.Beat.HURT, 1, Incident.Kind.BITE],
		[TroubleDefs.Kind.BEAVERS, Trouble.Beat.SLIP, 1, Incident.Kind.SLAP],
		[TroubleDefs.Kind.TROLL, Trouble.Beat.SLIP, 1, Incident.Kind.NOTE],
		[TroubleDefs.Kind.HADDOCK, Trouble.Beat.HURT, -1, Incident.Kind.THEFT],
		[TroubleDefs.Kind.NET, Trouble.Beat.SLIP, 1, Incident.Kind.NET],
		[TroubleDefs.Kind.KRAKEN, Trouble.Beat.HERE, 3, Incident.Kind.HUG],
	]
	for case: Array in cases:
		var kind: int = case[0]
		var beat: int = case[1]
		var who: int = case[2]
		var event: SimEvent = SimEvent.create(
			SimEvent.Type.TROUBLE,
			Trouble.pack_who(who, -1),
			Trouble.pack(kind, beat),
			Vector2(1.2, 0.0)
		)
		var made: Incident = Incident.of(event, faces, 50)
		assert_int(made.kind).is_equal(case[3])
		assert_int(made.who).is_equal(1)
		assert_int(Incident.guest_of(made.kind)).is_equal(kind)
	assert_bool(Incident.names_someone(Incident.Kind.THEFT)).is_false()
