extends GdUnitTestSuite
## PopBoard: floating texts never cover each other.

const AREA: Rect2 = Rect2(20.0, 130.0, 1240.0, 500.0)
const SIZE: Vector2 = Vector2(220.0, 48.0)


func test_texts_at_the_same_spot_do_not_overlap() -> void:
	var board: PopBoard = PopBoard.new()
	var rng: SimRng = SimRng.new(5)
	for index: int in 200:
		var at: Vector2 = Vector2(rng.range_float(-200.0, 1500.0), rng.range_float(0.0, 900.0))
		if index % 3 > 0:
			at = Vector2(640.0, 300.0)
		board.add("text %d" % index, at, SIZE, AREA, index * 100)
		assert_int(board.pops.size()).is_less_equal(PopBoard.MAX_SHOWN)
		for first: int in board.pops.size():
			assert_bool(AREA.encloses(board.pops[first].rect)).is_true()
			for second: int in first:
				var rect: Rect2 = board.pops[first].rect
				assert_bool(rect.intersects(board.pops[second].rect)).is_false()


func test_repeats_count_up_and_old_texts_expire() -> void:
	var board: PopBoard = PopBoard.new()
	var pop: PopBoard.Pop = board.add("CRACK!", Vector2(400.0, 300.0), SIZE, AREA, 0)
	assert_object(board.find("CRACK!")).is_same(pop)
	assert_object(board.find("CRAB!")).is_null()
	board.repeat(pop, 900)
	assert_int(pop.count).is_equal(2)
	board.expire(1500)
	assert_int(board.pops.size()).is_equal(1)
	board.expire(900 + PopBoard.LIFE_MSEC + 1)
	assert_int(board.pops.size()).is_equal(0)


func test_no_text_covers_the_crew() -> void:
	var board: PopBoard = PopBoard.new()
	var rng: SimRng = SimRng.new(9)
	for crew: Rect2 in [Rect2(480.0, 330.0, 300.0, 260.0), Rect2(480.0, 140.0, 300.0, 260.0)]:
		board.keep_clear = crew
		for index: int in 100:
			var at: Vector2 = Vector2(rng.range_float(400.0, 850.0), rng.range_float(150.0, 600.0))
			var pop: PopBoard.Pop = board.add("text %d" % index, at, SIZE, AREA, index * 1600)
			assert_bool(pop.rect.intersects(crew)).is_false()
			assert_bool(AREA.encloses(pop.rect)).is_true()


func test_a_text_never_covers_the_line_with_the_advice() -> void:
	var board: PopBoard = PopBoard.new()
	board.lines = [Rect2(300.0, 100.0, 400.0, 90.0)]
	for index: int in 3:
		var pop: PopBoard.Pop = board.add(
			"text %d" % index,
			Vector2(500.0, 150.0),
			Vector2(200.0, 50.0),
			Rect2(0, 80, 1000, 600),
			0
		)
		assert_bool(pop.rect.intersects(board.lines[0])).is_false()
