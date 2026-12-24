extends GdUnitTestSuite
## A hand that only holds the key rows as cleanly as one that taps.


func test_holding_the_key_rows_stroke_after_stroke_without_a_crab() -> void:
	var own: OwnInput = OwnInput.new()
	var oar: OarSim = OarSim.new()
	var strokes: int = 0
	for tick: int in 10 * LegSim.TICKS_PER_SECOND:
		own.input.row = 1.0
		own.pace(true)
		var change: OarSim.Change = oar.step(own.input.row, own.input.back)
		strokes += 1 if change == OarSim.Change.STARTED else 0
		assert_int(change).is_not_equal(OarSim.Change.CRAB)
	assert_int(strokes).is_equal(10)


func test_letting_go_starts_over_with_a_whole_stroke() -> void:
	var own: OwnInput = OwnInput.new()
	for tick: int in OwnInput.HOLD_PULL + 1:
		own.input.back = 1.0
		own.pace(true)
	assert_float(own.input.back).is_equal(0.0)
	own.pace(false)
	own.input.back = 1.0
	own.pace(true)
	assert_float(own.input.back).is_equal(1.0)
