extends GdUnitTestSuite
## OarSim, RhythmMeter, RowBot, PlayerInput, SimEvent and BoatSpec.


func _hold(oar: OarSim, row: float, back: float, ticks: int) -> Array[int]:
	var changes: Array[int] = []
	for tick: int in ticks:
		var change: int = oar.step(row, back)
		if change != OarSim.Change.NONE:
			changes.append(change)
	return changes


func test_a_press_starts_a_stroke_and_release_recovers() -> void:
	var oar: OarSim = OarSim.new()
	assert_bool(oar.is_busy()).is_false()
	assert_int(oar.step(1.0, 0.0)).is_equal(OarSim.Change.STARTED)
	assert_int(oar.phase).is_equal(OarSim.Phase.PULL)
	assert_int(oar.direction).is_equal(1)
	_hold(oar, 1.0, 0.0, 7)
	assert_float(oar.force_factor()).is_greater(0.5)
	assert_int(oar.step(0.0, 0.0)).is_equal(OarSim.Change.ENDED)
	assert_int(oar.phase).is_equal(OarSim.Phase.RECOVER)
	assert_float(oar.force_factor()).is_equal(0.0)
	_hold(oar, 0.0, 0.0, OarSim.RECOVER_TICKS)
	assert_int(oar.phase).is_equal(OarSim.Phase.READY)


func test_full_stroke_force_rises_and_falls() -> void:
	var oar: OarSim = OarSim.new()
	oar.step(1.0, 0.0)
	var peak: float = 0.0
	var total: float = 0.0
	for tick: int in OarSim.PULL_TICKS - 1:
		oar.step(1.0, 0.0)
		peak = maxf(peak, oar.force_factor())
		total += oar.force_factor()
	assert_float(peak).is_equal_approx(1.0, 0.02)
	assert_float(total).is_between(8.0, 11.5)


func test_holding_after_the_pull_braces_until_released() -> void:
	var oar: OarSim = OarSim.new()
	var changes: Array[int] = _hold(oar, 1.0, 0.0, OarSim.PULL_TICKS + 6)
	assert_array(changes).is_equal([OarSim.Change.STARTED, OarSim.Change.ENDED])
	assert_int(oar.phase).is_equal(OarSim.Phase.BRACE)
	assert_float(oar.brace_factor()).is_equal(1.0)
	assert_float(oar.force_factor()).is_equal(0.0)
	oar.step(0.0, 0.0)
	assert_int(oar.phase).is_equal(OarSim.Phase.RECOVER)
	assert_float(oar.brace_factor()).is_equal(0.0)


func test_back_paddle_pushes_backward_and_depth_scales_force() -> void:
	var back: OarSim = OarSim.new()
	_hold(back, 0.0, 1.0, 8)
	assert_int(back.direction).is_equal(-1)
	assert_float(back.force_factor()).is_less(-0.5)
	var shallow: OarSim = OarSim.new()
	_hold(shallow, 0.5, 0.0, 8)
	var deep: OarSim = OarSim.new()
	_hold(deep, 1.0, 0.0, 8)
	assert_float(shallow.force_factor()).is_equal_approx(deep.force_factor() * 0.5, 0.01)
	var feather: OarSim = OarSim.new()
	_hold(feather, 0.16, 0.0, 8)
	assert_float(feather.depth).is_equal(OarSim.MIN_DEPTH)
	var nothing: OarSim = OarSim.new()
	_hold(nothing, 0.1, 0.1, 8)
	assert_bool(nothing.is_busy()).is_false()


func test_pressing_during_recovery_catches_a_crab() -> void:
	var oar: OarSim = OarSim.new()
	_hold(oar, 1.0, 0.0, 10)
	oar.step(0.0, 0.0)
	_hold(oar, 0.0, 0.0, 3)
	assert_int(oar.step(1.0, 0.0)).is_equal(OarSim.Change.CRAB)
	assert_int(oar.phase).is_equal(OarSim.Phase.RECOVER)
	assert_int(oar.ticks).is_equal(0)
	# The held button does not start a stroke by itself once the oar is ready.
	_hold(oar, 1.0, 0.0, OarSim.RECOVER_TICKS + 4)
	assert_int(oar.phase).is_equal(OarSim.Phase.READY)
	oar.step(0.0, 0.0)
	assert_int(oar.step(1.0, 0.0)).is_equal(OarSim.Change.STARTED)


func test_short_stroke_recovers_faster() -> void:
	var oar: OarSim = OarSim.new()
	_hold(oar, 1.0, 0.0, 5)
	oar.step(0.0, 0.0)
	var ticks: int = 0
	while oar.is_busy() and ticks < 100:
		oar.step(0.0, 0.0)
		ticks += 1
	assert_int(ticks).is_between(3, OarSim.RECOVER_TICKS - 1)
	assert_float(oar.progress()).is_equal(0.0)


func test_rhythm_pairs_opposite_sides_inside_the_window() -> void:
	var meter: RhythmMeter = RhythmMeter.new([-1, 1])
	assert_int(meter.stroke_started(0, 100)).is_equal(-1)
	assert_int(meter.stroke_started(1, 100 + RhythmMeter.WINDOW_TICKS)).is_equal(0)
	assert_int(meter.streak).is_equal(1)
	assert_int(meter.synced_total).is_equal(1)
	assert_float(meter.meter).is_equal_approx(RhythmMeter.METER_GAIN, 0.0001)
	meter.stroke_ended(0)
	meter.stroke_ended(1)
	assert_int(meter.streak).is_equal(1)
	meter.stroke_started(0, 200)
	assert_int(meter.stroke_started(1, 200 + RhythmMeter.WINDOW_TICKS + 1)).is_equal(-1)
	meter.stroke_ended(0)
	assert_int(meter.streak).is_equal(0)
	assert_int(meter.best_streak).is_equal(1)


func test_rhythm_ignores_same_side_and_bad_seats_and_decays() -> void:
	var meter: RhythmMeter = RhythmMeter.new([-1, 1, -1, 1])
	meter.stroke_started(0, 10)
	assert_int(meter.stroke_started(2, 11)).is_equal(-1)
	assert_int(meter.stroke_started(1, 12)).is_equal(0)
	# Seat 0 is already paired, so seat 3 pairs with seat 2.
	assert_int(meter.stroke_started(3, 13)).is_equal(2)
	assert_int(meter.stroke_started(9, 13)).is_equal(-1)
	meter.stroke_ended(-1)
	var before: float = meter.meter
	meter.step()
	assert_float(meter.meter).is_less(before)
	for tick: int in 1000:
		meter.step()
	assert_float(meter.meter).is_equal(0.0)
	var solo: RhythmMeter = RhythmMeter.new([-1])
	solo.streak = 3
	solo.stroke_started(0, 1)
	solo.stroke_ended(0)
	assert_int(solo.streak).is_equal(3)


func test_row_bot_follows_the_lead_after_a_short_delay() -> void:
	var bot: RowBot = RowBot.new(1)
	var rng: SimRng = SimRng.new(4)
	var first_pull: int = -1
	var pulled: int = 0
	for tick: int in 60:
		var row: float = bot.decide(tick == 0, false, 0.0, rng)
		if row > 0.0:
			pulled += 1
			if first_pull < 0:
				first_pull = tick
			assert_float(row).is_equal_approx(RowBot.NEUTRAL_POWER, 0.0001)
	assert_int(first_pull).is_between(RowBot.MIN_DELAY, RowBot.MAX_DELAY)
	assert_int(pulled).is_equal(OarSim.PULL_TICKS + 1)
	assert_float(bot.decide(false, false, 0.0, rng)).is_equal(0.0)


func test_row_bot_steers_with_power_and_braces_with_the_crew() -> void:
	var rng: SimRng = SimRng.new(4)
	var right: RowBot = RowBot.new(1)
	var strong: float = 0.0
	for tick: int in 12:
		strong = maxf(strong, right.decide(tick == 0, false, -1.0, rng))
	var eased: RowBot = RowBot.new(1)
	var weak: float = 0.0
	for tick: int in 12:
		weak = maxf(weak, eased.decide(tick == 0, false, 1.0, rng))
	assert_float(strong).is_equal_approx(RowBot.MAX_POWER, 0.06)
	assert_float(weak).is_equal_approx(RowBot.MIN_POWER, 0.001)
	var bracing: RowBot = RowBot.new(-1)
	var held: int = 0
	for tick: int in 80:
		if bracing.decide(tick == 0, tick > 3, 0.0, rng) > 0.0:
			held += 1
	assert_int(held).is_greater(70)
	assert_float(bracing.decide(false, false, 0.0, rng)).is_equal(0.0)
	assert_float(RowBot.new(1).decide(false, true, 0.0, rng)).is_equal(0.0)


func test_player_input_round_trips_through_bytes() -> void:
	var input: PlayerInput = PlayerInput.new()
	input.row = 0.8
	input.back = 0.25
	input.move = Vector2(-1.0, 0.5)
	for press: int in 300:
		input.press_grab()
	input.press_interact()
	input.press_honk()
	input.press_honk()
	var bytes: PackedByteArray = input.encode()
	assert_int(bytes.size()).is_equal(PlayerInput.SIZE)
	var decoded: PlayerInput = PlayerInput.decode(bytes)
	assert_float(decoded.row).is_equal_approx(0.8, 0.005)
	assert_float(decoded.back).is_equal_approx(0.25, 0.005)
	assert_vector(decoded.move).is_equal_approx(Vector2(-1.0, 0.5), Vector2(0.01, 0.01))
	assert_int(decoded.grab).is_equal(300 & 0xFF)
	assert_int(decoded.interact).is_equal(1)
	assert_int(decoded.honk).is_equal(2)
	var copy: PlayerInput = PlayerInput.new()
	copy.copy_from(decoded)
	assert_array(Array(copy.encode())).is_equal(Array(bytes))


func test_player_input_decode_survives_short_and_offset_data() -> void:
	var neutral: PlayerInput = PlayerInput.decode(PackedByteArray([1, 2, 3]))
	assert_float(neutral.row).is_equal(0.0)
	assert_vector(neutral.move).is_equal(Vector2.ZERO)
	var input: PlayerInput = PlayerInput.new()
	input.row = 1.0
	var padded: PackedByteArray = PackedByteArray([9, 9])
	padded.append_array(input.encode())
	assert_float(PlayerInput.decode(padded, 2).row).is_equal(1.0)
	assert_float(PlayerInput.decode(padded, 3).row).is_equal(0.0)


func test_sim_event_create() -> void:
	var event: SimEvent = SimEvent.create(SimEvent.Type.BUMP, 2, 3.5, Vector2(1.0, 2.0))
	assert_int(event.type).is_equal(SimEvent.Type.BUMP)
	assert_int(event.who).is_equal(2)
	assert_float(event.value).is_equal(3.5)
	assert_vector(event.position).is_equal(Vector2(1.0, 2.0))


func test_boat_spec_seats_alternate_sides() -> void:
	assert_int(BoatSpec.seat_side(0)).is_equal(-1)
	assert_int(BoatSpec.seat_side(1)).is_equal(1)
	assert_int(BoatSpec.seat_side(2)).is_equal(-1)
	assert_float(BoatSpec.seat_along(1)).is_less(0.0)
	assert_float(BoatSpec.seat_along(3)).is_greater(0.0)
	assert_vector(BoatSpec.seat_position(0)).is_equal(
		Vector2(-BoatSpec.SEAT_X, -BoatSpec.SEAT_ALONG)
	)


func test_boat_spec_from_upgrades() -> void:
	var plain: BoatSpec = BoatSpec.from_upgrades({}, 1)
	assert_int(plain.seat_count).is_equal(2)
	assert_float(plain.hull_max).is_equal(BoatSpec.BASE_HULL)
	assert_bool(plain.has_anchor or plain.has_horn).is_false()
	var levels: Dictionary = {
		"spare_oar": 1,
		"big_blades": 2,
		"keel": 1,
		"high_rails": 1,
		"grippy_deck": 2,
		"hull_plates": 2,
		"sail": 1,
		"anchor": 1,
		"horn": 1,
		"nonsense": 4,
	}
	var tuned: BoatSpec = BoatSpec.from_upgrades(levels, 2)
	assert_int(tuned.seat_count).is_equal(3)
	assert_float(tuned.hull_max).is_equal(BoatSpec.BASE_HULL + 80.0)
	assert_float(tuned.drag_turn).is_greater(plain.drag_turn)
	assert_float(tuned.rail_speed).is_greater(plain.rail_speed)
	assert_float(tuned.grip).is_greater(plain.grip)
	assert_float(tuned.sail_force).is_greater(0.0)
	assert_bool(tuned.has_anchor and tuned.has_horn).is_true()
	assert_int(BoatSpec.from_upgrades({"spare_oar": 9}, 4).seat_count).is_equal(BoatSpec.MAX_SEATS)
	assert_int(BoatSpec.from_upgrades({"spare_oar": "x"}, 3).seat_count).is_equal(3)
	# Four oars together beat two, but not twice.
	var crowd: BoatSpec = BoatSpec.from_upgrades({}, 4)
	assert_float(crowd.oar_force * 4.0).is_greater(plain.oar_force * 2.0)
	assert_float(crowd.oar_force).is_less(plain.oar_force)
	assert_float(plain.mass(100.0)).is_equal(plain.mass(0.0) + 100.0)
	assert_float(crowd.mass(0.0)).is_greater(plain.mass(0.0))
	assert_float(plain.inertia(100.0)).is_greater(plain.inertia(0.0))
