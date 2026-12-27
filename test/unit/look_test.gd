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


func test_the_graphics_level_follows_the_card_unless_chosen() -> void:
	var auto: SettingsData.Graphics = SettingsData.Graphics.AUTO
	var discrete: RenderingDevice.DeviceType = RenderingDevice.DEVICE_TYPE_DISCRETE_GPU
	var integrated: RenderingDevice.DeviceType = RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU
	var software: RenderingDevice.DeviceType = RenderingDevice.DEVICE_TYPE_CPU
	assert_int(Look.level_for(auto, discrete)).is_equal(Look.Level.HIGH)
	assert_int(Look.level_for(auto, integrated)).is_equal(Look.Level.LOW)
	assert_int(Look.level_for(auto, software)).is_equal(Look.Level.LOW)
	assert_int(Look.level_for(SettingsData.Graphics.LOW, discrete)).is_equal(Look.Level.LOW)
	assert_int(Look.level_for(SettingsData.Graphics.HIGH, software)).is_equal(Look.Level.HIGH)


func test_a_steam_deck_draws_the_plain_level_sharp() -> void:
	assert_bool(Look.is_deck("1", "")).is_true()
	assert_bool(Look.is_deck("", "AMD Custom GPU 0405 (RADV VANGOGH)")).is_true()
	assert_bool(Look.is_deck("", "AMD Radeon(TM) Graphics")).is_false()
	assert_float(Look.scale_for(Look.Level.LOW, false)).is_less(1.0)
	assert_float(Look.scale_for(Look.Level.LOW, true)).is_equal(1.0)
	assert_float(Look.scale_for(Look.Level.HIGH, false)).is_equal(1.0)


func test_a_far_plant_is_far_lighter() -> void:
	for plant: LeafKit.Plant in [LeafKit.Plant.PINE, LeafKit.Plant.OAK, LeafKit.Plant.BIRCH]:
		var near: int = LeafKit.mesh(plant).surface_get_array_len(0)
		var far: int = LeafKit.mesh(plant, true).surface_get_array_len(0)
		assert_int(far * 3).is_less(near * 2)


func test_no_plant_grows_in_a_house_or_a_landmark() -> void:
	for river_index: int in RiverDefs.count():
		var river: River = RiverGen.generate(river_index, 1, 11)
		var place: Vector2 = BankLife.landmark_place(river)
		assert_bool(BankLife.is_built_on(river, place.x, BankLife.LANDMARK_OUT, place.y)).is_true()
		assert_bool(BankLife.is_built_on(river, place.x, 90.0, place.y)).is_false()


func test_every_part_of_the_boatyard_has_a_picture() -> void:
	for id: String in ShopCatalog.IDS:
		for step: int in KitDefs.STEPS:
			var part: String = StagePicture.STEPS[id][step] if StagePicture.STEPS.has(id) else id
			assert_bool(StagePicture.PARTS.has(part)).override_failure_message(part).is_true()


func test_the_water_lifts_what_floats_the_same_way_every_time() -> void:
	var river: River = RiverGen.generate(3, 1, 11)
	for y: float in [20.0, 90.0, 160.0]:
		var point: Vector2 = Vector2(river.center_at(y), y)
		assert_float(absf(WaterShape.height(river, point))).is_less(0.6)
		assert_float(WaterShape.rough_at(river, y)).is_between(0.0, 1.0)


func test_mellow_creek_is_grass_with_a_few_rocks() -> void:
	var river: River = RiverGen.generate(0, 3, 4242)
	assert_float(RiverScenery.softness(river)).is_equal(1.0)
	assert_float(RiverScenery.softness(RiverGen.generate(2, 3, 4242))).is_equal(0.0)
	var rock: int = 0
	var all: int = 0
	var y: float = 0.0
	while y < river.length:
		for side: float in [-1.0, 1.0]:
			all += 1
			rock += 1 if RiverScenery.outcrop(river, side, y) > 0.5 else 0
		y += 2.0
	assert_int(rock).is_greater(0)
	assert_int(rock * 2).is_less(all)


## Compatibility burns pale colors out where a shader forgets calm() (look.gdshaderinc).
func test_world_shaders_hold_pale_colors_down() -> void:
	for shader: String in ["ground", "water", "solid", "leaves", "life", "spume", "waterfall"]:
		var code: String = FileAccess.get_file_as_string("res://src/game/%s.gdshader" % shader)
		assert_bool(code.contains("ALBEDO = calm(")).override_failure_message(shader).is_true()
