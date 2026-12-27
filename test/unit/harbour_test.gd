extends GdUnitTestSuite
## The harbour that grows with every client (docs/season.md): what each of them opens, who stands
## there, and the voyages that know about it. And the pair of a daily river.


func _served(stages: PackedInt32Array) -> Dictionary:
	var saved: Dictionary = {}
	for stage: int in stages:
		saved = Season.with(saved, stage, StageDefs.ARRIVED)
	return saved


func test_every_client_opens_one_thing_and_no_two_the_same() -> void:
	assert_int(Harbour.GIFTS.size()).is_equal(StageDefs.count())
	assert_int(HarbourCrowd.HELP.size()).is_equal(StageDefs.count())
	var seen: Dictionary[String, bool] = {}
	for stage: int in StageDefs.count():
		seen[Harbour.GIFTS[stage]] = true
		assert_bool(Harbour.has({}, Harbour.GIFTS[stage])).is_false()
		assert_bool(Harbour.has(_served([stage]), Harbour.GIFTS[stage])).is_true()
		for key: String in [Harbour.gift_key(stage), Harbour.resident_key(stage)]:
			assert_str(tr(key)).is_not_equal(key)
	assert_int(seen.size()).is_equal(StageDefs.count())
	for gift: String in Harbour.BITS + Harbour.NEW_THINGS:
		assert_bool(seen.has(gift)).is_true()


func test_kits_open_one_after_another() -> void:
	assert_array(Harbour.kits({})).contains_exactly_in_any_order(KitDefs.FIRST)
	assert_array(Harbour.kits(_served([4]))).contains(["circus"])
	assert_int(Harbour.kits(_served([1, 3, 4, 6])).size()).is_equal(KitDefs.count())
	assert_int(Harbour.bits({})).is_equal(0)
	assert_int(Harbour.bits(_served([0, 2, 5, 7]))).is_equal(Harbour.LETTERS)
	assert_int(Harbour.bits(_served([9, 10]))).is_equal(Harbour.STEP | Harbour.YARD)
	assert_int(Season.clean({"had": 7})["had"]).is_equal(1)


func test_letters_come_in_bundles() -> void:
	assert_int(ErrandDefs.PACKS.size()).is_equal(ErrandDefs.count())
	for packs: int in [0, 1, 2]:
		for number: int in 12:
			var voyage: VoyageSim = VoyageSim.create(
				2, 4, 100 + number, 0, 0, 1, -1, true, PackedStringArray(), packs
			)
			for leg: int in 3:
				voyage.leg_index = leg
				voyage.start_leg()
				for slot: int in voyage.fault.errands.holders():
					var errand: int = voyage.fault.errands.errands[slot]
					assert_int(1 << ErrandDefs.PACKS[errand]).is_equal(packs)
				if packs == 0:
					assert_int(voyage.fault.errands.holders().size()).is_equal(0)


func test_the_last_gifts_reach_the_voyage_and_its_save() -> void:
	var gifts: int = Harbour.LETTERS | Harbour.STEP | Harbour.YARD
	var voyage: VoyageSim = VoyageSim.on_stage(0, 2, 5, 0, 1, KitDefs.FIRST, gifts)
	assert_int(KitDefs.step_of(voyage.upgrades, "tinker")).is_equal(2)
	var there: VoyageSim = VoyageSim.from_dict(voyage.to_dict(), 2)
	assert_int(there.gifts).is_equal(gifts)
	there.hull = 10.0
	there.leg = null
	there._open_yard()
	assert_float(there.hull).is_equal(there.hull_max())
	var plain: VoyageSim = VoyageSim.on_stage(0, 2, 5)
	assert_int(KitDefs.step_of(plain.upgrades, "tinker")).is_equal(1)
	# The daily river is the same for every crew.
	var daily: VoyageSim = VoyageSim.create(
		0, 2, 5, 0, 0, 1, 20500, true, PackedStringArray(), gifts
	)
	assert_int(daily.gifts).is_equal(Harbour.LETTERS)


func test_the_two_of_the_day_come_together_and_nobody_else() -> void:
	var seen: Dictionary[Vector2i, bool] = {}
	for day: int in range(20500, 20560):
		var pair: Vector2i = DailyDefs.pair_of(day)
		seen[pair] = true
		assert_int(pair.x).is_not_equal(pair.y)
		assert_int(TroubleDefs.HAS_PLACE[pair.y]).is_equal(0)
	assert_int(seen.size()).is_equal(DailyDefs.PAIRS.size())
	var voyage: VoyageSim = VoyageSim.create(0, 4, 0, 0, 0, 1, 20500)
	var today: Vector2i = DailyDefs.pair_of(20500)
	assert_int(voyage.leg.river.troubles.size()).is_greater(1)
	for index: int in voyage.leg.river.troubles.size():
		var place: Vector4 = voyage.leg.river.troubles[index]
		assert_int(roundi(place.x)).is_equal(today.x if index % 2 == 0 else today.y)
	var state: Dictionary = VoyageState.build(voyage, [], [])
	assert_array(VoyageState.river(state).troubles).is_equal(voyage.leg.river.troubles)
	assert_array(VoyageRiver.after(voyage.leg.river).troubles).is_equal(
		VoyageState.river(state, 1).troubles
	)
	for text: String in [DailyScreen.pair_text(20500), DailyScreen.kits_text(20500)]:
		assert_str(text).not_contains("{")
		assert_str(text).not_contains("_")


func test_everybody_who_was_served_stands_in_the_harbour() -> void:
	var river: River = RiverGen.generate(0, 0, 5)
	var scenery: RiverScenery = auto_free(RiverScenery.new())
	add_child(scenery)
	scenery.build(river)
	var crowd: HarbourCrowd = auto_free(HarbourCrowd.new())
	add_child(crowd)
	var all: PackedInt32Array = Harbour.residents(_served(PackedInt32Array(range(12))))
	assert_int(all.size()).is_equal(12)
	crowd.build(river, scenery, all)
	assert_int(crowd.count()).is_equal(12)
	for frame: int in 5:
		crowd.update(River.DOCK_Y, 0.1)
	assert_bool(crowd.visible).is_true()
	crowd.update(400.0, 0.1)
	assert_bool(crowd.visible).is_false()


func test_a_new_captain_only_picks_what_the_harbour_has() -> void:
	var before: Dictionary = Save.data.duplicate(true)
	Save.data = SaveMigrations.defaults()
	SaveProfile.record_voyage(Save.data, 10, 5, 0, 0, false)
	SaveProfile.set_kits(Save.data, PackedStringArray(["racer", "circus"]))
	var choice: VoyageChoice = auto_free(VoyageChoice.new())
	add_child(choice)
	choice.setup(0, 20500)
	choice.pick_long()
	assert_array(choice.kits()).contains_exactly_in_any_order(KitDefs.FIRST)
	SaveProfile.set_kits(Save.data, PackedStringArray(["racer", "circus"]))
	SaveProfile.add_seals(Save.data, 3, StageDefs.ARRIVED)
	var later: VoyageChoice = auto_free(VoyageChoice.new())
	add_child(later)
	later.setup(0, 20500)
	later.pick_long()
	assert_array(later.kits()).contains(["racer"])
	Save.data = before
