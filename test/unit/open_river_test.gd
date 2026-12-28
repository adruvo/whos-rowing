extends GdUnitTestSuite
## The open river (docs/open-river.md): what is mixed, how a voyage on it goes on and ends, what the
## save and the crew get to know, and the two big ones that only live there.

const TICKS: int = LegSim.TICKS_PER_SECOND


func _voyage(players: int = 2, new_seed: int = 11, week: int = OpenRun.NO_WEEK) -> VoyageSim:
	var voyage: VoyageSim = OpenWater.voyage(players, new_seed, week, PackedInt32Array())
	voyage.fault.is_on = false
	return voyage


func _end_leg(voyage: VoyageSim, is_won: bool) -> void:
	voyage.leg.outcome = LegResult.Outcome.DELIVERED if is_won else LegResult.Outcome.SUNK
	if is_won:
		for crate: CrateState in voyage.leg.cargo.crates:
			voyage.leg.cargo.place_on_deck(crate, CargoSim.deck_slot(crate.id % 6))
		voyage.leg.troubles.diary = PackedInt32Array()
		var big: int = MixCode.big(voyage.stage)
		if big != TroubleDefs.Kind.NONE:
			voyage.leg.troubles.diary.append(big * 16 + TroubleRecord.Phase.BEATEN)
	voyage._finish_leg()


func _to_the_yard(voyage: VoyageSim) -> void:
	for slot: int in voyage.player_count:
		voyage.set_ready(slot)


## A leg of the open river with only this big one on it, everybody seated at y.
func _with(kind: int, players: int, y: float = 60.0) -> LegSim:
	var leg: LegSim = _voyage(players).leg
	leg.river.rocks = PackedVector3Array()
	leg.river.troubles = PackedVector4Array()
	for crate: CrateState in leg.cargo.crates:
		if crate.id < 6:
			leg.cargo.place_on_deck(crate, CargoSim.deck_slot(crate.id))
	leg.crew.seat_all(leg.cargo)
	leg.phase = LegSim.Phase.RIVER
	leg.boat.put_at(leg.river, Vector2(leg.river.center_at(y), y))
	leg.troubles.start(leg, Vector4(float(kind), 0.0, y, 0.0))
	return leg


func _step(leg: LegSim, ticks: int) -> void:
	var inputs: Array[PlayerInput] = []
	for slot: int in leg.player_count():
		inputs.append(PlayerInput.new())
	for tick: int in ticks:
		leg.step(inputs)


func test_a_stretch_is_one_number() -> void:
	var code: int = MixCode.make(
		Vector2i(3, 2), StageDefs.Rule.HUSH, TroubleDefs.Kind.CATFISH, 4, MixCode.Prize.BUOY, 17
	)
	assert_bool(MixCode.is_mix(code)).is_true()
	assert_int(MixCode.river(code)).is_equal(3)
	assert_int(MixCode.leg(code)).is_equal(2)
	assert_int(MixCode.number(code)).is_equal(17)
	assert_int(MixCode.pair_index(code)).is_equal(4)
	assert_int(MixCode.prize(code)).is_equal(MixCode.Prize.BUOY)
	assert_int(StageDefs.rule(code)).is_equal(StageDefs.Rule.HUSH)
	assert_str(StageDefs.rule_key(code)).is_equal("STAGE_HUSH_RULE")
	assert_array(StageDefs.weights(code)).is_equal(StageDefs.weights(StageDefs.index_of("hush")))
	assert_int(StageDefs.big_kind(code, 2)).is_equal(TroubleDefs.Kind.CATFISH)
	for wrong: int in [-1, 0, 5, StageDefs.OPEN, 1 << 40, code | 15]:
		assert_bool(MixCode.is_mix(wrong)).is_false()


func test_ten_voyages_have_no_two_stretches_in_common() -> void:
	var met: PackedInt32Array = PackedInt32Array()
	var waters: PackedInt32Array = PackedInt32Array()
	for number: int in 10:
		var run: OpenRun = OpenRun.start(500 + number, OpenRun.NO_WEEK, met)
		for stretch: int in 6:
			run.pick(stretch % 2)
			assert_bool(MixCode.is_mix(run.code())).is_true()
			assert_array(waters).not_contains([run.water()])
			waters.append(run.water())
			var last: int = run.code()
			run.finish(true)
			for way: int in run.ways:
				assert_int(MixCode.leg(way)).is_not_equal(MixCode.leg(last))
		met = run.seen
	# There is something new in every one of them, and a lot is left for the evenings after.
	assert_int(met.size()).is_greater(20)
	assert_int(met.size()).is_less(MixCode.pairings().size() - 5)


func test_every_third_crossroads_has_a_big_one_on_both_ways() -> void:
	var run: OpenRun = OpenRun.start(77, OpenRun.NO_WEEK, PackedInt32Array())
	for number: int in range(1, 13):
		var bigs: int = 0
		for way: int in run.ways:
			bigs += 1 if MixCode.big(way) != TroubleDefs.Kind.NONE else 0
			var place: Vector2i = Vector2i(MixCode.river(way), MixCode.leg(way))
			assert_bool(MixCode.fits(place, MixCode.rule(way), MixCode.big(way))).is_true()
		assert_int(bigs).is_equal(2 if number % Mixer.GATE == 0 else (0 if number == 1 else 1))
		run.finish(true)


func test_the_river_rises() -> void:
	assert_int(Mixer.level(1)).is_equal(DifficultyDefs.Level.NORMAL)
	assert_int(DifficultyDefs.tide(Mixer.level(Mixer.TIDE_FROM))).is_equal(1)
	assert_int(DifficultyDefs.tide(Mixer.level(40))).is_equal(7)
	assert_float(Mixer.share(1)).is_equal(Mixer.NEEDS)
	assert_float(Mixer.share(60)).is_equal(Mixer.NEEDS_MOST)


func test_a_lost_stretch_costs_a_lifebuoy_and_the_last_one_ends_it() -> void:
	var voyage: VoyageSim = _voyage()
	_end_leg(voyage, true)
	assert_int(voyage.phase).is_equal(VoyageSim.Phase.RESULT)
	assert_int(voyage.open.number).is_equal(2)
	for left: int in range(OpenRun.BUOYS - 1, -1, -1):
		_to_the_yard(voyage)
		_to_the_yard(voyage)
		assert_int(voyage.phase).is_equal(VoyageSim.Phase.LEG)
		_end_leg(voyage, false)
		assert_int(voyage.open.buoys).is_equal(left)
		assert_float(voyage.hull).is_greater_equal(voyage.hull_max() * OpenRun.RAISED)
	assert_int(voyage.phase).is_equal(VoyageSim.Phase.ENDED)
	assert_int(voyage.open.behind()).is_equal(1)
	assert_bool(voyage.won).is_false()


func test_the_yard_has_two_ways_and_one_is_always_taken() -> void:
	var voyage: VoyageSim = _voyage()
	_end_leg(voyage, true)
	_to_the_yard(voyage)
	assert_int(voyage.phase).is_equal(VoyageSim.Phase.SHOP)
	assert_int(voyage.offers.size()).is_equal(2)
	assert_str(voyage.contract).is_equal("way0")
	assert_str(voyage.choose_contract("way1")).is_equal("")
	assert_str(voyage.choose_contract("way1")).is_equal("")
	assert_str(voyage.contract).is_equal("way1")
	var code: int = voyage.open.ways[1]
	_to_the_yard(voyage)
	assert_int(voyage.stage).is_equal(code)
	assert_int(voyage.leg.river.stage).is_equal(code)
	assert_int(voyage.leg_index).is_equal(MixCode.leg(code))


func test_it_can_be_saved_and_everybody_makes_the_same_river() -> void:
	var voyage: VoyageSim = _voyage(3)
	_end_leg(voyage, true)
	_to_the_yard(voyage)
	voyage.choose_contract("way1")
	var kept: Dictionary = str_to_var(var_to_str(voyage.to_dict()))
	var back: VoyageSim = VoyageSim.from_dict(kept, 3)
	assert_object(back).is_not_null()
	assert_int(back.phase).is_equal(VoyageSim.Phase.SHOP)
	assert_str(back.contract).is_equal("way1")
	assert_array(back.open.ways).is_equal(voyage.open.ways)
	_to_the_yard(voyage)
	_to_the_yard(back)
	assert_array(back.leg.river.troubles).is_equal(voyage.leg.river.troubles)
	var state: Dictionary = VoyageState.build(voyage, [], [])
	assert_array(VoyageState.river(state).troubles).is_equal(voyage.leg.river.troubles)
	assert_bool(OpenNews.is_open(state)).is_true()
	assert_str(OpenNews.title(state)).is_not_empty()
	(
		assert_object(VoyageSim.from_dict({"seed": 1, "leg": 0, "river": "murmur", "open": {}}))
		. is_null()
	)


func test_the_river_of_the_week_is_the_same_for_everybody() -> void:
	var monday: int = OpenRun.week_of(1798416000)
	assert_int(OpenRun.week_of(1798416000 + 6 * 86400)).is_equal(monday)
	assert_int(OpenRun.week_of(1798416000 + 7 * 86400)).is_equal(monday + 1)
	var met: PackedInt32Array = MixCode.pairings().slice(0, 9)
	var one: OpenRun = OpenRun.start(1, monday, met)
	var other: OpenRun = OpenRun.start(2, monday, PackedInt32Array())
	assert_array(one.ways).is_equal(other.ways)
	assert_int(one.seed_value).is_equal(other.seed_value)


func test_the_save_keeps_how_far_it_was() -> void:
	var pairs: PackedInt32Array = MixCode.pairings().slice(0, 2)
	var saved: Dictionary = Season.with_open({}, 5, 900, pairs)
	saved = Season.with_open(saved, 3, 901, pairs)
	saved = Season.clean(saved)
	assert_int(Season.open_best(saved)).is_equal(5)
	assert_int(Season.open_best(saved, 901)).is_equal(3)
	assert_int(Season.open_best(saved, 900)).is_equal(0)
	assert_array(Season.met(saved)).is_equal(pairs)
	assert_bool(Season.has_open_water({}, true)).is_false()
	assert_bool(Season.has_open_water({"wedding": 1}, true)).is_true()
	assert_bool(Season.has_open_water(Season.with_loss({}, StageDefs.OPEN_FROM), true)).is_true()
	assert_bool(Season.has_open_water({"wedding": 1}, false)).is_false()


func test_the_crew_hears_what_the_captain_picked() -> void:
	for picked: int in [StageDefs.OPEN, StageDefs.OPEN_WEEK]:
		var plan: Dictionary = NetWire.read_plan(
			NetWire.plan(0, 1, 1, -1, -1, KitDefs.FIRST, picked)
		)
		assert_int(Loose.number(plan, "stage")).is_equal(picked)
		assert_int(VoyageChoice.describe(plan).size()).is_equal(3)


func test_a_prize_is_paid_once() -> void:
	var voyage: VoyageSim = _voyage()
	var before: int = voyage.coins
	voyage.open.ways[0] = MixCode.make(
		Vector2i(0, 0), StageDefs.Rule.FRAGILE, 0, -1, MixCode.Prize.COINS, 1
	)
	_end_leg(voyage, true)
	assert_int(voyage.coins).is_equal(before + voyage.last_result.total() + OpenRun.COINS)
	var state: Dictionary = VoyageState.build(voyage, [], [])
	assert_int(VoyageState.number(OpenNews.run(state), "prize")).is_equal(MixCode.Prize.COINS)


func test_nobody_moves_an_oar_while_the_inspector_looks() -> void:
	var leg: LegSim = _with(TroubleDefs.Kind.CUSTOMS, 2)
	var customs: TroubleCustoms = leg.troubles.active[0]
	_step(leg, 2)
	customs.stroked(leg, 0, true)
	assert_int(customs.now.count).is_equal(0)
	while not TroubleCustoms.is_looking(customs.now):
		_step(leg, 1)
	customs.stroked(leg, 0, true)
	customs.stroked(leg, 1, true)
	assert_int(customs.now.count).is_equal(1)
	assert_int(customs.now.who).is_equal(0)
	# A present for the inspector.
	var crate: CrateState = leg.cargo.crates[0]
	customs.fed(leg, crate, 1)
	assert_int(customs.now.count).is_equal(0)
	assert_int(crate.zone).is_equal(CrateState.Zone.LOST)
	assert_bool(customs.now.is_over()).is_false()


func test_too_many_marks_and_he_takes_a_crate() -> void:
	var leg: LegSim = _with(TroubleDefs.Kind.CUSTOMS, 2)
	var customs: TroubleCustoms = leg.troubles.active[0]
	var aboard: int = leg.cargo.aboard_count()
	for look: int in TroubleCustoms.marks(2):
		customs.now.phase = TroubleRecord.Phase.BUSY
		customs.now.progress = 1.0
		customs._is_marked = false
		customs.stroked(leg, 1, true)
	assert_int(customs.now.phase).is_equal(TroubleRecord.Phase.WON)
	assert_int(leg.cargo.aboard_count()).is_equal(aboard - 1)
	assert_int(customs.now.goods).is_greater_equal(0)


func test_only_the_oars_of_his_side_tire_the_catfish() -> void:
	var leg: LegSim = _with(TroubleDefs.Kind.CATFISH, 4)
	var gustav: TroubleCatfish = leg.troubles.active[0]
	assert_int(TroubleCatfish.pull_of(gustav.now)).is_equal(0)
	_step(leg, TroubleCatfish.FOLLOWS + 3)
	assert_int(gustav.now.phase).is_equal(TroubleRecord.Phase.HERE)
	gustav.now.progress = 0.5
	var side: int = TroubleCatfish.pull_of(gustav.now)
	var right: int = 0 if BoatSpec.seat_side(0) == side else 1
	gustav.stroked(leg, 1 - right, true)
	assert_float(gustav.now.progress).is_less(0.5)
	for stroke: int in 20:
		gustav.stroked(leg, right, true)
	assert_int(gustav.now.phase).is_equal(TroubleRecord.Phase.BEATEN)


func test_the_catfish_takes_the_rope_when_nobody_rows() -> void:
	var leg: LegSim = _with(TroubleDefs.Kind.CATFISH, 4)
	var gustav: TroubleCatfish = leg.troubles.active[0]
	for second: int in 200:
		if gustav.now.is_over():
			break
		gustav.step(leg)
		_step(leg, TICKS)
	assert_int(gustav.now.phase).is_equal(TroubleRecord.Phase.WON)


func test_a_card_says_who_waits_there() -> void:
	var card: WayCard = auto_free(WayCard.new())
	add_child(card)
	var code: int = MixCode.make(
		Vector2i(1, 1), StageDefs.Rule.NIGHT, TroubleDefs.Kind.CUSTOMS, 2, MixCode.Prize.BUOY, 4
	)
	card.setup(code, 0)
	card.set_taken(true)
	assert_bool(card.is_taken()).is_true()
	assert_str(WayCard.big_text(code)).is_not_equal(
		WayCard.big_text(MixCode.make(Vector2i.ZERO, 1, 0, -1, 0, 1))
	)
	assert_str(WayCard.prize_text(code)).is_not_empty()
	assert_object(card.find_child("Prize", true, false)).is_not_null()
	assert_object(VoyageSave.unpack({}, 1)).is_null()
	assert_object(auto_free(CustomsKit.inspector())).is_not_null()
