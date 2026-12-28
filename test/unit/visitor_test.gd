extends GdUnitTestSuite
## Visitors of the open river (docs/open-river.md): each wants one thing, gives something for it
## and comes when a crew has met nothing new for a while.

const TICKS: int = LegSim.TICKS_PER_SECOND


## A stretch with this visitor, the boat a few meters before it.
func _leg(who: int, players: int = 2) -> LegSim:
	var code: int = MixCode.make(
		Vector2i(0, 1), StageDefs.Rule.FRAGILE, TroubleDefs.Kind.NONE, -1, 0, 4
	)
	var voyage: VoyageSim = VoyageSim.on_stage(0, players, 4242)
	voyage.fault.is_on = false
	voyage.stage = MixCode.with_visitor(code, who)
	voyage.river_index = 0
	voyage.leg_index = 1
	voyage.start_leg()
	var leg: LegSim = voyage.leg
	leg.river.rocks = PackedVector3Array()
	for crate: CrateState in leg.cargo.crates:
		if crate.id < 4:
			leg.cargo.place_on_deck(crate, CargoSim.deck_slot(crate.id))
	leg.crew.seat_all(leg.cargo)
	leg.phase = LegSim.Phase.RIVER
	var place: Vector4 = Vector4.ZERO
	for one: Vector4 in leg.river.troubles:
		place = one if roundi(one.x) == TroubleDefs.Kind.VISITOR else place
	assert_float(place.z).is_greater(0.0)
	leg.boat.put_at(leg.river, Vector2(leg.river.lane_x_at(place.z - 12.0), place.z - 12.0))
	leg.troubles.start(leg, place)
	leg.river.troubles = PackedVector4Array()
	_step(leg, 2)
	assert_int(leg.troubles.active[0].now.phase).is_equal(TroubleRecord.Phase.HERE)
	return leg


func _step(leg: LegSim, ticks: int = 1) -> void:
	var inputs: Array[PlayerInput] = []
	for slot: int in leg.player_count():
		inputs.append(PlayerInput.new())
	for tick: int in ticks:
		leg.step(inputs)


func _visitor(leg: LegSim) -> TroubleVisitor:
	return leg.troubles.active[0]


func _content(leg: LegSim, one: TroubleVisitor) -> void:
	match one.want():
		VisitorDefs.Want.HONK:
			for honk: int in TroubleVisitor.HONKS:
				one.honked(leg, 0)
		VisitorDefs.Want.ALL:
			one.honked(leg, 0)
			assert_bool(one.now.is_over()).is_false()
			one.honked(leg, 1)
		VisitorDefs.Want.HANDS:
			var member: CrewMember = leg.crew.members[0]
			one.now.place = leg.boat.to_world(Vector2(2.7, 0.0))
			member.position = Vector2(-0.9, 0.0)
			assert_bool(one.grabbed(leg, member)).is_false()
			member.position = Vector2(0.9, 0.0)
			assert_bool(one.grabbed(leg, member)).is_true()
		VisitorDefs.Want.CRATE:
			one.fed(leg, leg.cargo.crates[0], 0)
		_:
			for tick: int in 20 * TICKS:
				if one.now.is_over():
					return
				_step(leg)


func test_everybody_wants_something_and_gives_something() -> void:
	for table: PackedByteArray in [VisitorDefs.WANTS, VisitorDefs.GIFTS]:
		assert_int(table.size()).is_equal(VisitorDefs.count())
	for who: int in VisitorDefs.count():
		var leg: LegSim = _leg(who)
		var one: TroubleVisitor = _visitor(leg)
		leg.boat.hull = 20.0
		leg.bilge.level = 0.5
		leg.cargo.crates[1].condition = 0.3
		var speed: float = leg.boat.velocity.length()
		_content(leg, one)
		var why: String = VisitorDefs.IDS[who]
		assert_int(one.now.phase).override_failure_message(why).is_equal(
			TroubleRecord.Phase.PLEASED
		)
		assert_int(leg.mail.earned).is_equal(TroubleVisitor.tip_of(who))
		assert_bool(TroubleVisitor.was_met(leg)).is_true()
		match VisitorDefs.gift(who):
			VisitorDefs.Gift.HULL:
				assert_float(leg.boat.hull).is_greater(40.0)
			VisitorDefs.Gift.DRY:
				assert_float(leg.bilge.level).is_less(0.05)
			VisitorDefs.Gift.FREIGHT:
				assert_float(leg.cargo.crates[1].condition).is_greater(0.5)
			VisitorDefs.Gift.PUSH:
				assert_float(leg.boat.velocity.length()).is_greater(speed + 1.0)


func test_a_wrong_answer_costs_nothing_but_the_gift() -> void:
	for who: int in VisitorDefs.count():
		var leg: LegSim = _leg(who)
		var one: TroubleVisitor = _visitor(leg)
		var hull: float = leg.boat.hull
		var aboard: int = leg.cargo.aboard_count()
		if one.want() == VisitorDefs.Want.QUIET:
			one.honked(leg, 1)
			assert_int(one.now.who).is_equal(1)
		else:
			for tick: int in 20 * TICKS:
				one.stroked(leg, 0, true)
				one.step(leg)
				if one.now.is_over():
					break
		assert_int(one.now.phase).is_equal(TroubleRecord.Phase.WON)
		assert_float(leg.boat.hull).is_equal(hull)
		assert_int(leg.cargo.aboard_count()).is_equal(aboard)
		assert_int(leg.mail.earned).is_equal(0)


func test_ducks_lift_their_oars_too() -> void:
	assert_bool(_leg(VisitorDefs.Who.BEAR).troubles.keeps_ducks_still(null)).is_true()
	var moose: LegSim = _leg(VisitorDefs.Who.MOOSE)
	assert_bool(moose.troubles.keeps_ducks_still(moose)).is_false()


func test_a_stretch_keeps_its_visitor() -> void:
	var code: int = MixCode.make(
		Vector2i(3, 2), StageDefs.Rule.NIGHT, TroubleDefs.Kind.LUNCH, 4, MixCode.Prize.BUOY, 17
	)
	assert_int(MixCode.visitor(code)).is_equal(-1)
	for stage: int in StageDefs.count():
		assert_int(MixCode.visitor(stage)).is_equal(-1)
	assert_int(MixCode.visitor(StageDefs.NONE)).is_equal(-1)
	for who: int in VisitorDefs.count():
		var with: int = MixCode.with_visitor(code, who)
		assert_bool(MixCode.is_mix(with)).is_true()
		assert_int(MixCode.visitor(with)).is_equal(who)
		assert_int(MixCode.pairing(with)).is_equal(MixCode.pairing(code))
		assert_int(MixCode.leg(with)).is_equal(2)
		assert_int(MixCode.number(with)).is_equal(17)
		assert_int(MixCode.pair_index(with)).is_equal(-1)
		assert_int(with).is_less(1 << 31)
	assert_bool(MixCode.is_mix(code | 15 << MixCode.VISITOR_AT)).is_false()


func test_somebody_comes_when_nothing_was_new() -> void:
	var met: PackedInt32Array = MixCode.pairings()
	var run: OpenRun = OpenRun.start(31, OpenRun.NO_WEEK, met)
	var waited: int = 0
	var longest: int = 0
	for stretch: int in 60:
		run.pick(stretch % 2)
		var who: int = MixCode.visitor(run.code())
		var is_new: bool = who >= 0 and not run.seen.has(VisitorDefs.MET_FROM + who)
		waited = 0 if is_new else waited + 1
		longest = maxi(longest, waited)
		if who >= 0:
			assert_bool(VisitorDefs.fits(who, MixCode.rule(run.code()), MixCode.big(run.code())))
		run.finish(true)
		if run.seen.size() == met.size() + VisitorDefs.count():
			break
	assert_int(run.seen.size()).is_greater_equal(met.size() + 7)
	assert_int(longest).is_less_equal(VisitorDefs.AFTER + 3)
	# A boat that sank before the visitor was in sight has not met it, and the wait goes on.
	var again: OpenRun = OpenRun.start(31, OpenRun.NO_WEEK, met, VisitorDefs.AFTER)
	again.pick(0 if MixCode.visitor(again.ways[0]) >= 0 else 1)
	assert_int(MixCode.visitor(again.code())).is_greater_equal(0)
	again.finish(false, false)
	assert_int(again.dry).is_equal(VisitorDefs.AFTER + 1)
	assert_int(again.seen.size()).is_equal(met.size())


func test_who_was_met_is_saved() -> void:
	var met: PackedInt32Array = [MixCode.pairings()[0], VisitorDefs.MET_FROM + 3]
	var saved: Dictionary = Season.clean(Season.with_open({}, 5, OpenRun.NO_WEEK, met, 4))
	assert_array(Season.met(saved)).is_equal(met)
	assert_int(Loose.number(saved, Season.DRY)).is_equal(4)
	# The river of the week has a count of its own.
	saved = Season.with_open(saved, 5, 900, met, 1)
	assert_int(Loose.number(saved, Season.DRY)).is_equal(4)
	assert_array(OpenRun.pairings_in([VisitorDefs.MET_FROM + 99, 5000])).is_empty()
	var run: OpenRun = OpenRun.start(9, OpenRun.NO_WEEK, met, 6)
	var back: OpenRun = OpenRun.from_dict(run.to_dict())
	assert_int(back.dry).is_equal(6)
	assert_array(back.ways).is_equal(run.ways)


func test_no_crowd_around_a_visitor() -> void:
	for river: int in RiverDefs.count():
		var code: int = MixCode.make(
			Vector2i(river, 2), StageDefs.Rule.NIGHT, TroubleDefs.Kind.NONE, -1, 0, 5
		)
		var made: River = RiverGen.generate(river, 2, 91, MixCode.with_visitor(code, 1))
		var spot: float = 0.0
		var last: float = 0.0
		for place: Vector4 in made.troubles:
			assert_float(place.z).is_greater_equal(last)
			last = place.z
			spot = place.z if roundi(place.x) == TroubleDefs.Kind.VISITOR else spot
		assert_float(spot).is_greater(0.0)
		for place: Vector4 in made.troubles:
			if place.z != spot:
				assert_float(absf(place.z - spot)).is_greater(TroubleDealer.LEAST)
		var record: TroubleRecord = TroubleRecord.new()
		var at: Vector2 = TroubleVisitor.spot_of(made, record, spot)
		assert_float(absf(at.x - made.center_at(spot))).is_less(made.half_width_at(spot))


func test_every_visitor_has_a_body_a_voice_and_words() -> void:
	var stage: TroubleStage = TroubleStage.new()
	stage.river = RiverGen.generate(0, 1, 77)
	stage.boat_root = auto_free(Node3D.new())
	add_child(stage.boat_root)
	stage.picture = LegSnapshot.new()
	var sounds: Array[StringName] = []
	for who: int in VisitorDefs.count():
		var record: TroubleRecord = TroubleRecord.new()
		record.kind = TroubleDefs.Kind.VISITOR
		record.count = who
		record.place = Vector2(1.0, 60.0)
		var actor: VisitorActor = VisitorActor.new()
		actor.sounded.connect(func(id: StringName, _vary: float) -> void: sounds.append(id))
		add_child(actor)
		actor.begin(record, stage)
		for phase: int in TroubleRecord.Phase.size():
			record.phase = phase as TroubleRecord.Phase
			for beat: int in Trouble.Beat.size():
				actor.hear(beat as Trouble.Beat, 0, 1, Vector2.ZERO)
				actor.play(record, 0.1)
		assert_float(actor.look().length()).is_equal_approx(1.0, 0.01)
		assert_int(actor.bodies().size()).is_equal(2)
		actor.free()
		for language: String in ["en", "sk"]:
			TranslationServer.set_locale(language)
			for end: String in ["", "GIFT", "MISSED"]:
				var key: String = VisitorDefs.key(who, end)
				assert_str(tr(key)).is_not_equal(key)
	TranslationServer.set_locale("en")
	for id: StringName in sounds:
		assert_bool(Audio.has_sound(id)).override_failure_message(String(id)).is_true()
	assert_array(VisitorKit.BUILDS).has_size(VisitorDefs.count())
	assert_array(VisitorProps.SEATS).has_size(VisitorDefs.count())
