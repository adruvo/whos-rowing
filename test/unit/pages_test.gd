extends GdUnitTestSuite
## No text runs out of its card, in no language: the pages that are put together from data, with
## everything that can stand on them.

const LabelCheck: GDScript = preload("res://tools/label_check.gd")
const LANGUAGES: PackedStringArray = ["en", "sk"]


func after_test() -> void:
	TranslationServer.set_locale("en")


func _faults(root: Node) -> PackedStringArray:
	return LabelCheck.call("find", root)


func test_the_check_finds_a_text_that_runs_out() -> void:
	var card: PanelContainer = auto_free(PanelContainer.new())
	add_child(card)
	card.size = Vector2(100.0, 50.0)
	var free: Control = Control.new()
	card.add_child(free)
	var label: Label = Label.new()
	free.add_child(label)
	label.text = "Also there: the Haddock Brothers and Lady Gertrude"
	await get_tree().process_frame
	assert_array(_faults(card)).has_size(1)
	label.text = "!"
	label.reset_size()
	assert_array(_faults(card)).is_empty()


func test_every_signpost_has_room_for_its_words() -> void:
	for language: String in LANGUAGES:
		TranslationServer.set_locale(language)
		var bigs: Array = [TroubleDefs.Kind.NONE] + Array(MixCode.BIGS)
		for index: int in 24:
			var rule: int = MixCode.RULES[index % MixCode.RULES.size()]
			var big: int = bigs[index % bigs.size()]
			var place: Vector2i = Vector2i(index % RiverDefs.count(), index / 6)
			var pair: int = index % DailyDefs.PAIRS.size()
			var prize: int = index % MixCode.Prize.size()
			await _hang(MixCode.make(place, rule, big, pair, prize, 9), "racer", 1)
		var code: int = MixCode.make(Vector2i.ZERO, 1, 0, 0, MixCode.Prize.KIT, 9)
		for kit: String in KitDefs.IDS:
			for step: int in range(1, KitDefs.STEPS + 1):
				await _hang(code, kit, step)


func _hang(code: int, kit: String, step: int) -> void:
	var board: WayBoard = WayBoard.new()
	add_child(board)
	board.setup(code, step % 2, kit, step)
	board.set_hands(
		[0, 1, 2, 3], ["Bartholomew", "Bartholomew", "Bartholomew", "Bartholomew"], true
	)
	await get_tree().process_frame
	assert_array(_faults(board)).is_empty()
	remove_child(board)
	board.free()


func test_the_crossroads_waits_only_for_who_has_not_pointed() -> void:
	for language: String in LANGUAGES:
		TranslationServer.set_locale(language)
		var place: Vector2i = Vector2i(1, 1)
		var quiet: int = MixCode.make(place, StageDefs.Rule.POST, 0, 5, MixCode.Prize.NONE, 4)
		var wild: int = MixCode.make(
			Vector2i(4, 2), StageDefs.Rule.FRAGILE, TroubleDefs.Kind.BELL, 1, 4, 4
		)
		var state: Dictionary = {
			"names": ["Ann", "Bartholomew", "Cid", "Dan"],
			"hats": ["sailor", "bucket", "chef", "straw"],
			"players": 4,
			"bucket": 1,
			"away": [0, 0, 0, 0],
			"ready": [0, 0, 0, 0],
			"points": [0, 1, -1, 1],
			"hurry": 12.0,
			"open": {"number": 4, "buoys": 2, "ways": [quiet, wild]},
		}
		var page: CrossroadsPanel = CrossroadsPanel.new()
		page.setup(state)
		add_child(page)
		await get_tree().process_frame
		await get_tree().process_frame
		assert_array(_faults(page)).is_empty()
		var waiting: Label = page.get("_waiting")
		assert_str(waiting.text).contains("Cid").not_contains("Ann")
		state["points"] = [0, 1, 0, 1]
		page.refresh(state)
		assert_bool(waiting.visible).is_false()
		remove_child(page)
		page.free()
