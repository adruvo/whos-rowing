extends GdUnitTestSuite
## The look of a river and the words on screen: every river dresses its banks its own way,
## nothing stands on the dock, long lines break, panels hide the rowing keys.


func _scenery(river_index: int) -> RiverScenery:
	var scenery: RiverScenery = auto_free(RiverScenery.new())
	add_child(scenery)
	scenery.build(RiverGen.generate(river_index, 1, 11))
	return scenery


func test_every_river_dresses_its_banks_its_own_way() -> void:
	var mellow: RiverScenery = _scenery(RiverDefs.IDS.find("mellow"))
	var floes: RiverScenery = _scenery(RiverDefs.IDS.find("floes"))
	var whirls: RiverScenery = _scenery(RiverDefs.IDS.find("whirls"))
	assert_int(mellow.dress.count(BankDress.Kind.FLOWER)).is_greater(50)
	assert_int(mellow.dress.count(BankDress.Kind.SNOW)).is_equal(0)
	assert_int(floes.dress.count(BankDress.Kind.SNOW)).is_greater(100)
	assert_int(floes.dress.count(BankDress.Kind.FLOWER)).is_equal(0)
	assert_int(whirls.dress.count(BankDress.Kind.LEAF)).is_greater(100)
	assert_object(whirls.woods.broadleaf).is_not_null()
	assert_object(floes.woods.broadleaf).is_null()
	# The marsh has its own reeds and willows.
	assert_object(_scenery(RiverDefs.IDS.find("murmur")).dress).is_null()


func test_a_river_built_in_pieces_is_the_river_built_at_once() -> void:
	var whole: RiverScenery = _scenery(0)
	var river: River = RiverGen.generate(0, 1, 11)
	var pieces: RiverScenery = auto_free(RiverScenery.new())
	add_child(pieces)
	var steps: Array[Callable] = pieces.steps(river)
	# Small pieces, so a frame behind the result panel stays short.
	assert_int(steps.size()).is_greater(6)
	for step: Callable in steps:
		step.call()
	for kind: int in BankDress.Kind.values():
		assert_int(pieces.dress.count(kind)).is_equal(whole.dress.count(kind))
	assert_int(pieces.trees.instance_count).is_equal(whole.trees.instance_count)
	assert_bool(pieces.is_built_for(RiverGen.generate(0, 1, 11))).is_true()
	assert_bool(pieces.is_built_for(RiverGen.generate(0, 2, 11))).is_false()
	assert_bool(pieces.is_built_for(RiverGen.generate(0, 1, 12))).is_false()


func test_dressing_stands_on_the_ground_of_the_bank() -> void:
	var scenery: RiverScenery = _scenery(0)
	var river: River = RiverGen.generate(0, 1, 11)
	for y: float in [20.0, 80.0, 140.0]:
		for offset: float in [0.5, 2.5, 6.0]:
			var ground: float = scenery.ground(1.0, offset, y)
			var plain: float = (
				RiverScenery.surface_height(river, y) + scenery.bank_height(offset, y)
			)
			# Bumps lift or lower the ground a little, never by a meter.
			assert_float(absf(ground - plain)).is_less(0.6)


func test_long_lines_break_and_short_ones_stay_whole() -> void:
	var hud: Hud = auto_free(Hud.new())
	add_child(hud)
	hud.set_banner("Short line.")
	await await_idle_frame()
	var short: float = hud.banner_rect().size.y
	var long: String = "This is a long sentence that would run across the screen if nobody broke it."
	hud.set_banner(long)
	await await_idle_frame()
	assert_float(hud.banner_rect().size.x).is_less(Hud.BANNER_WIDTH + 120.0)
	assert_float(hud.banner_rect().size.y).is_greater(short * 1.5)


func test_an_open_panel_hides_the_rowing_keys_and_the_line() -> void:
	var hud: Hud = auto_free(Hud.new())
	add_child(hud)
	var voyage: VoyageSim = VoyageSim.new(0, 1, 5)
	var snapshot: LegSnapshot = LegSnapshot.new()
	snapshot.capture(voyage.leg, [], 0)
	GameHints.apply(hud, snapshot, 0)
	assert_str(hud.banner_text()).is_not_empty()
	GameHints.apply(hud, snapshot, 0, PackedStringArray(), INF, null, true)
	assert_str(hud.banner_text()).is_empty()
	assert_str(hud.hint_id()).is_equal("panel")


func test_the_same_mishap_gets_other_words_in_turn() -> void:
	var feedback: GameFeedback = GameFeedback.new(null, null)
	var seen: Dictionary[String, bool] = {}
	for turn: int in GameFeedback.OUCH_KEYS.size():
		seen[feedback.next_key(GameFeedback.OUCH_KEYS)] = true
	assert_int(seen.size()).is_equal(GameFeedback.OUCH_KEYS.size())
	for key: String in GameFeedback.OUCH_KEYS + GameFeedback.SPLASH_KEYS:
		assert_str(tr(key)).is_not_equal(key)
