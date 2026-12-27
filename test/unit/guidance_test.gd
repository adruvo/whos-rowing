extends GdUnitTestSuite
## What tells a new crew where to go: the course line on the water, the arrow at the first
## dock, the dock banner, the recommended parts and the next hat.


func _docked(players: int = 2) -> LegSnapshot:
	var voyage: VoyageSim = VoyageSim.new(0, players, 5)
	var snapshot: LegSnapshot = LegSnapshot.new()
	snapshot.capture(voyage.leg, [], 0)
	return snapshot


func test_the_course_is_straight_and_bends_with_the_turn() -> void:
	var river: River = SimFixtures.straight(300.0, 11.0, 2.0)
	var course: BoatCourse = BoatCourse.new()
	course.predict(river, Vector2(0.0, 100.0), Vector2(0.0, 4.0), 0.0, 0.0)
	assert_int(course.points.size()).is_equal(BoatCourse.POINTS)
	assert_float(course.points[-1].x).is_equal_approx(0.0, 0.01)
	assert_float(course.points[-1].y).is_greater(course.points[0].y + 5.0)
	assert_int(course.hit).is_equal(-1)
	course.predict(river, Vector2(0.0, 100.0), Vector2(0.0, 4.0), 0.0, 0.6)
	assert_float(course.points[-1].x).is_greater(0.5)


func test_the_course_of_a_boat_that_lies_across_points_down_the_river() -> void:
	var river: River = SimFixtures.straight(300.0, 11.0, 2.0)
	var course: BoatCourse = BoatCourse.new()
	course.predict(river, Vector2(0.0, 100.0), Vector2(0.0, 2.0), PI * 0.5, 0.0)
	assert_float(course.headings[-1]).is_equal_approx(0.0, 0.1)


func test_the_course_sees_a_rock_but_not_through_the_fog() -> void:
	var river: River = SimFixtures.straight(300.0, 11.0, 2.0)
	river.rocks.append(Vector3(0.0, 111.0, 1.2))
	var course: BoatCourse = BoatCourse.new()
	course.predict(river, Vector2(0.0, 100.0), Vector2(0.0, 4.0), 0.0, 0.0)
	assert_int(course.hit).is_greater_equal(0)
	course.predict(river, Vector2(0.0, 100.0), Vector2(0.0, 4.0), 0.0, 0.0, 5.0)
	assert_int(course.hit).is_equal(-1)
	assert_bool(BoatCourse.is_blocked(river, Vector2(10.9, 50.0))).is_true()
	assert_bool(BoatCourse.is_blocked(river, Vector2(0.0, 50.0))).is_false()


func test_the_dock_arrow_goes_from_crate_to_deck_to_seat() -> void:
	var snapshot: LegSnapshot = _docked()
	var crate: Vector2 = DockGuide.target(snapshot, 1)
	assert_bool(Array(snapshot.crate_position).has(crate)).is_true()
	snapshot.player_held[1] = 0
	snapshot.crate_zone[0] = CrateState.Zone.HELD
	assert_vector(DockGuide.target(snapshot, 1)).is_equal(CargoSim.deck_slot(0))
	snapshot.player_held[1] = -1
	snapshot.crate_zone.fill(CrateState.Zone.DECK)
	assert_vector(DockGuide.target(snapshot, 1)).is_equal(BoatSpec.seat_position(1))
	snapshot.player_state[1] = CrewMember.State.SEATED
	assert_bool(DockGuide.target(snapshot, 1).is_finite()).is_false()
	assert_bool(DockGuide.target(snapshot, 9).is_finite()).is_false()
	snapshot.player_state[1] = CrewMember.State.STANDING
	snapshot.leg = 1
	assert_bool(DockGuide.target(snapshot, 1).is_finite()).is_false()


func test_the_dock_banner_follows_what_the_player_can_do() -> void:
	var hud: Hud = auto_free(Hud.new())
	add_child(hud)
	var names: PackedStringArray = ["Ann", "Bob"]
	var snapshot: LegSnapshot = _docked()
	var load_first: String = GameHints.dock_text(hud, snapshot, 1, names)
	snapshot.crate_zone[0] = CrateState.Zone.DECK
	var more: String = GameHints.dock_text(hud, snapshot, 1, names)
	assert_str(more).is_not_equal(load_first)
	snapshot.player_state[1] = CrewMember.State.SEATED
	# Who sits already hoists what is left, and then reads who is missing.
	assert_str(GameHints.dock_text(hud, snapshot, 1, names)).is_not_equal(more)
	assert_str(GameHints.dock_text(hud, snapshot, 1, names)).not_contains("Ann")
	snapshot.crate_zone.fill(CrateState.Zone.DECK)
	assert_str(GameHints.dock_text(hud, snapshot, 1, names)).contains("Ann")
	assert_str(GameHints.dock_text(hud, snapshot, 0, names)).is_not_equal(more)


func test_the_yard_recommends_a_few_parts_that_can_be_paid() -> void:
	var rich: PackedStringArray = ShopCatalog.picks({}, 9999, 0.0)
	assert_int(rich.size()).is_equal(ShopCatalog.PICKS)
	assert_bool(rich.has("repair")).is_false()
	assert_str(ShopCatalog.picks({}, 9999, 40.0)[0]).is_equal("repair")
	var owned: Dictionary = {"high_rails": ShopCatalog.max_level("high_rails")}
	assert_bool(ShopCatalog.picks(owned, 9999, 0.0).has("high_rails")).is_false()
	for id: String in ShopCatalog.PICK_ORDER:
		assert_bool(ShopCatalog.IDS.has(id)).is_true()
	var coins: int = 60
	var picks: PackedStringArray = ShopCatalog.picks({}, coins, 0.0)
	var dear: bool = false
	for id: String in picks:
		if ShopCatalog.cost(id) > coins:
			dear = true
		else:
			assert_bool(dear).is_false()


func test_the_next_hat_is_the_closest_one() -> void:
	var goal: Dictionary = HatDefs.next_goal({"crates_delivered": 11, "swims": 1}, true)
	assert_str(str(goal["id"])).is_equal("duck")
	assert_int(goal["now"]).is_equal(11)
	assert_int(goal["goal"]).is_equal(12)
	var all: Dictionary = {
		"crates_delivered": 12, "swims": 8, "synced_strokes": 150, "voyages_won": 1
	}
	# The demo never points at a hat it cannot give: eight more swims make the snorkel.
	assert_str(str(HatDefs.next_goal(all, false)["id"])).is_equal("snorkel")
	assert_str(str(HatDefs.next_goal(all, true)["id"])).is_equal("pirate")


func test_crate_labels_shrink_until_the_longest_word_fits() -> void:
	assert_int(CrateModel.fitting_size("TNT")).is_equal(CrateModel.LABEL_SIZE)
	for text: String in ["FIREWORKS", "VOĽNÉ PONOŽKY", "OHŇOSTROJ"]:
		var font_size: int = CrateModel.fitting_size(text)
		for word: String in text.split(" "):
			var wide: float = (
				CrateModel.FONT.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
			)
			assert_float(wide).is_less_equal(CrateModel.LABEL_WIDTH)


func test_the_walking_keys_are_shown_together() -> void:
	assert_str(InputGlyphs.move_text(InputGlyphs.Device.GAMEPAD)).is_equal("LS")
	assert_int(InputGlyphs.move_text(InputGlyphs.Device.KEYBOARD).length()).is_greater_equal(4)


func test_loose_numbers_survive_rubbish() -> void:
	var data: Dictionary = {"a": 3, "b": 4.0, "c": "many", "d": null}
	var read: Array[int] = []
	for key: String in ["a", "b", "c", "d", "e"]:
		read.append(Loose.number(data, key))
	assert_array(read).is_equal([3, 4, 0, 0, 0])


func test_names_that_are_close_step_aside() -> void:
	var plates: Array[Rect2] = [
		Rect2(100.0, 100.0, 120.0, 46.0),
		Rect2(150.0, 110.0, 120.0, 46.0),
		Rect2(160.0, 300.0, 120.0, 46.0),
	]
	var moved: Array[Rect2] = CrewTags.spread(plates)
	assert_bool(moved[0].intersects(moved[1])).is_false()
	assert_float(moved[0].position.y).is_equal(100.0)
	assert_bool(moved[2] == plates[2]).is_true()
	assert_float(moved[0].position.x).is_less(moved[1].position.x)


func test_the_name_of_a_leg_makes_room_for_the_lesson() -> void:
	var hud: Hud = auto_free(Hud.new())
	add_child(hud)
	hud.announce_leg("WONDER_CART")
	await get_tree().process_frame
	assert_float(hud.card().offset_top).is_equal(LegCard.TOP)
	hud.set_banner("Together: straight.\nAlone: you turn.")
	await get_tree().process_frame
	await get_tree().process_frame
	assert_float(hud.card().offset_top).is_greater_equal(hud.banner_rect().end.y)
	hud.set_banner("")
	assert_float(hud.card().offset_top).is_equal(LegCard.TOP)
	var over: LegSnapshot = LegSnapshot.new()
	over.phase = LegSim.Phase.DONE
	assert_bool(hud.card().visible).is_true()
	hud.update_leg(over, 1.0, -1)
	assert_bool(hud.card().visible).is_false()


func test_the_keys_never_push_the_bars_off_a_small_screen() -> void:
	var actions: Array[StringName] = [
		&"action_primary", &"action_secondary", &"interact", &"call_wheel"
	]
	var labels: Array[String] = ["HINT_ROW", "HINT_BACK_PADDLE", "HINT_STAND_BAIL", "HINT_CALLS"]
	# The small screen is as wide as the bars at the top need, whatever the font measures here.
	var narrow: int = 0
	for wide: int in [2400, 0]:
		wide = maxi(wide, narrow)
		var screen: SubViewport = auto_free(SubViewport.new())
		screen.size = Vector2i(wide, 900)
		add_child(screen)
		var hud: Hud = Hud.new()
		screen.add_child(hud)
		hud.set_hints("row", actions, labels)
		await await_idle_frame()
		await await_idle_frame()
		var bar: HintBar = hud.find_children("*", "HintBar", true, false)[0] as HintBar
		var row: Control = bar.get_parent().get_parent() as Control
		var margin: Control = row.get_parent() as Control
		assert_float(row.get_global_rect().end.x).is_less_equal(float(wide))
		if narrow == 0:
			assert_int(bar.get_child_count()).is_equal(12)
			var top: Control = margin.get_child(0) as Control
			var sides: float = float(wide) - row.size.x
			narrow = ceili(top.get_combined_minimum_size().x + sides)
		else:
			assert_int(bar.get_child_count()).is_greater_equal(6)
