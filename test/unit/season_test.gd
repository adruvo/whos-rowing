extends GdUnitTestSuite
## The map of the season (docs/season.md): twelve stages that are different evenings, three seals,
## what opens what, and what a save file or a host may say about it.


func test_every_stage_is_whole_and_no_two_are_alike() -> void:
	var many: int = StageDefs.count()
	assert_int(many).is_equal(12)
	for table: Variant in [
		StageDefs.RIVERS,
		StageDefs.FROM_LEG,
		StageDefs.WISHES,
		StageDefs.FOLLIES,
		StageDefs.LENT,
		StageDefs.CARGO
	]:
		assert_int(len(table)).is_equal(many)
	assert_int(StageDefs.Rule.size()).is_equal(many)
	var wishes: Dictionary[String, bool] = {}
	var follies: Dictionary[String, bool] = {}
	for stage: int in many:
		assert_int(RiverDefs.index_of(StageDefs.RIVERS[stage])).is_greater_equal(0)
		assert_int(StageDefs.last_leg(stage)).is_less(RiverDefs.LEGS_PER_RIVER)
		assert_int(ContractDefs.index_of(StageDefs.wish(stage))).is_greater_equal(0)
		assert_bool(Folly.is_known(StageDefs.folly(stage))).is_true()
		wishes[StageDefs.wish(stage)] = true
		follies[StageDefs.folly(stage)] = true
		for id: String in StageDefs.CARGO[stage].split(" ", false):
			assert_int(CrateDefs.index_of(id)).is_greater_equal(0)
		for key: String in [
			StageDefs.name_key(stage),
			StageDefs.client_key(stage),
			StageDefs.rule_key(stage),
			Folly.name_key(StageDefs.folly(stage))
		]:
			assert_str(tr(key)).is_not_equal(key)
	assert_int(wishes.size()).is_equal(many)
	assert_int(follies.size()).is_equal(many)


func test_every_chapter_ends_with_a_big_one() -> void:
	var kinds: Dictionary[int, bool] = {}
	for stage: int in StageDefs.count():
		assert_bool(StageDefs.is_big(stage)).is_equal(stage % 3 == 2)
		var last: int = StageDefs.last_leg(stage)
		var kind: int = StageDefs.big_kind(stage, last)
		assert_bool(TroubleDefs.is_big(kind)).is_equal(StageDefs.is_big(stage))
		assert_int(StageDefs.big_kind(stage, last - 1)).is_equal(TroubleDefs.Kind.NONE)
		if kind != TroubleDefs.Kind.NONE:
			kinds[kind] = true
	assert_int(kinds.size()).is_equal(4)


func test_an_arrival_opens_the_next_stage_and_nothing_else_does() -> void:
	var saved: Dictionary = {}
	assert_bool(Season.is_open(saved, 0)).is_true()
	assert_bool(Season.is_open(saved, 1)).is_false()
	saved = Season.with(saved, 0, StageDefs.WISH)
	assert_bool(Season.is_open(saved, 1)).is_false()
	saved = Season.with(saved, 0, StageDefs.ARRIVED)
	assert_bool(Season.is_open(saved, 1)).is_true()
	assert_int(Season.seals(saved, 0)).is_equal(StageDefs.ARRIVED | StageDefs.WISH)
	assert_int(Season.next(saved)).is_equal(1)
	# A friend's stage far down the river counts, and opens the one after it.
	saved = Season.with(saved, 8, StageDefs.ARRIVED)
	assert_bool(Season.is_open(saved, 8)).is_true()
	assert_bool(Season.is_open(saved, 9)).is_true()
	assert_bool(Season.is_open(saved, 7)).is_false()
	assert_bool(Season.is_open(saved, 1, false)).is_false()
	assert_bool(Season.is_open(saved, 0, false)).is_true()
	assert_bool(Season.is_open(saved, -1)).is_false()


func test_tonight_and_the_season_always_have_a_goal() -> void:
	var saved: Dictionary = {}
	for stage: int in StageDefs.count():
		var goal: Vector2i = Season.tonight(saved)
		assert_int(goal.y).is_equal(stage)
		assert_int(goal.x).is_equal(
			Season.Goal.BIG if StageDefs.is_big(stage) else Season.Goal.ARRIVE
		)
		assert_int(Season.big_ahead(saved)).is_equal(StageDefs.big_of(stage))
		_expect_words(saved)
		saved = Season.with(saved, stage, StageDefs.ARRIVED)
	assert_int(Season.tonight(saved).x).is_equal(Season.Goal.WISH)
	_expect_words(saved)
	for stage: int in StageDefs.count():
		saved = Season.with(saved, stage, StageDefs.WISH)
	assert_int(Season.tonight(saved).x).is_equal(Season.Goal.FOLLY)
	for stage: int in StageDefs.count():
		saved = Season.with(saved, stage, StageDefs.FOLLY)
	assert_int(Season.tonight(saved).x).is_equal(Season.Goal.DONE)
	assert_int(Season.total(saved)).is_equal(Season.most())
	_expect_words(saved)
	# The demo has one stage, and that one has three seals.
	assert_int(Season.tonight(Season.with({}, 0, 1), false).x).is_equal(Season.Goal.WISH)


func _expect_words(saved: Dictionary) -> void:
	for text: String in [SeasonNews.tonight(saved, true), SeasonNews.season(saved, true)]:
		assert_str(text).is_not_empty()
		assert_str(text).not_contains("{")
		assert_str(text).not_contains("GOAL_")
		assert_str(text).not_contains("STAGE_")


func test_rubbish_in_the_save_is_left_out() -> void:
	var saved: Dictionary = Season.clean(
		{"parcels": 255, "wedding": "yes", "nowhere": 3, "free": 99, "bell": 2.0}
	)
	assert_int(Season.seals(saved, 0)).is_equal(7)
	assert_int(Season.seals(saved, 2)).is_equal(0)
	assert_int(Season.seals(saved, 8)).is_equal(StageDefs.WISH)
	assert_bool(saved.has("nowhere")).is_false()
	assert_bool(Season.is_open(saved, 11)).is_true()
	assert_int(Season.seals(saved, 99)).is_equal(0)


func test_rivers_won_before_the_map_open_their_stages() -> void:
	assert_dict(Season.from_old({})).is_empty()
	assert_bool(Season.is_open(Season.from_old({"voyages_won": 1}), 0)).is_true()
	assert_bool(Season.is_open(Season.from_old({"voyages_won": 1}), 1)).is_false()
	var far: Dictionary = Season.from_old({"voyages_won": 2, "won_whirls": 1})
	assert_bool(Season.is_open(far, 11)).is_true()
	assert_int(Season.total(far)).is_equal(0)


func test_the_plan_of_the_captain_names_the_stage() -> void:
	var plan: Dictionary = NetWire.read_plan(NetWire.plan(1, 0, 1, -1, -1, KitDefs.FIRST, 2))
	assert_int(VoyageState.stage(plan)).is_equal(2)
	var lines: PackedStringArray = VoyageChoice.describe(plan)
	assert_str(lines[0]).contains(tr("STAGE_WEDDING"))
	assert_str(lines[2]).is_equal(tr("STAGE_WEDDING_RULE"))
	assert_int(VoyageState.stage(NetWire.read_plan(NetWire.plan(1, 0, 1, -1, -1)))).is_equal(-1)
	var bent: PackedByteArray = NetWire.plan(1, 0, 1, -1, -1, KitDefs.FIRST, 2)
	bent[11] = 77
	assert_int(VoyageState.stage(NetWire.read_plan(bent))).is_equal(-1)


func test_the_map_picks_a_stage_and_the_card_tells_about_it() -> void:
	var saved: Dictionary = Season.with({}, 0, 7)
	var map: SeasonMap = auto_free(SeasonMap.new())
	add_child(map)
	map.setup(saved, true, 1)
	var heard: Array[int] = []
	map.stage_picked.connect(func(stage: int) -> void: heard.append(stage))
	assert_bool(map.stone(1).is_picked).is_true()
	map.stone(3).pressed.emit()
	map.stone(3).pressed.emit()
	assert_array(heard).is_equal([3])
	assert_bool(map.stone(1).is_picked).is_false()
	assert_bool(map.stone(3).is_open).is_false()
	for stage: int in StageDefs.count():
		var at: Rect2 = Rect2(map.stone(stage).position, StageStone.EXTENT)
		(
			assert_bool(
				Rect2(Vector2(-10.0, -10.0), SeasonMap.EXTENT + Vector2(20.0, 20.0)).encloses(at)
			)
			. is_true()
		)
		for other: int in stage:
			var away: float = SeasonMap.stop(stage).distance_to(SeasonMap.stop(other))
			assert_float(away).is_greater(80.0)
	var card: StageCard = auto_free(StageCard.new())
	add_child(card)
	card.show_stage(0, saved, true)
	for seal: int in [StageDefs.ARRIVED, StageDefs.WISH, StageDefs.FOLLY]:
		assert_object(card.find_child("Seal%d" % seal, false, false)).is_not_null()
	card.show_stage(4, saved, true)
	assert_object(card.find_child("Locked", false, false)).is_not_null()
	var wax: WaxSeal = auto_free(WaxSeal.create(StageDefs.FOLLY, true))
	assert_bool(wax.is_earned).is_true()


func test_the_choice_rows_a_stage_or_a_long_voyage() -> void:
	var before: Dictionary = Save.data.duplicate(true)
	Save.data = SaveMigrations.defaults()
	SaveProfile.add_seals(Save.data, 3, StageDefs.ARRIVED)
	var choice: VoyageChoice = auto_free(VoyageChoice.new())
	add_child(choice)
	choice.setup(0, 20500)
	assert_bool(choice.is_stage()).is_true()
	assert_int(choice.stage).is_equal(0)
	choice.pick_stage(4)
	assert_int(choice.river()).is_equal(StageDefs.river(4))
	# The vet lends the circus.
	assert_bool(choice.kits().has("circus")).is_true()
	assert_int(VoyageState.stage(NetWire.read_plan(choice.plan()))).is_equal(4)
	choice.apply()
	assert_int(GameSession.stage).is_equal(4)
	assert_int(GameSession.new_voyage(0, true).stage).is_equal(4)
	choice.pick_long()
	assert_bool(choice.is_stage()).is_false()
	assert_int(VoyageState.stage(NetWire.read_plan(choice.plan()))).is_equal(-1)
	choice.apply()
	assert_int(GameSession.stage).is_equal(StageDefs.NONE)
	GameSession.leave()
	Save.data = before


func test_a_lost_stage_opens_the_next_one_without_its_seal() -> void:
	var saved: Dictionary = Season.with_loss({}, 0)
	assert_bool(Season.is_open(saved, 1)).is_true()
	assert_bool(Season.is_open(saved, 2)).is_false()
	assert_int(Season.seals(saved, 0)).is_equal(0)
	assert_int(Season.total(saved)).is_equal(0)
	# On to what nobody has seen yet, then back for what is owed.
	assert_int(Season.next(saved)).is_equal(1)
	for stage: int in StageDefs.count():
		saved = Season.with_loss(saved, stage)
	assert_int(Season.next(saved)).is_equal(0)
	assert_int(Season.next(Season.with(saved, 0, StageDefs.ARRIVED))).is_equal(1)
	assert_dict(Season.clean(saved)).is_equal(saved)
	assert_dict(Season.clean({"lost": 1 << 20})).is_empty()
	assert_dict(Season.with_loss({}, StageDefs.NONE)).is_empty()
	assert_bool(Season.is_open(Season.with_loss({}, 0), 1, false)).is_false()
