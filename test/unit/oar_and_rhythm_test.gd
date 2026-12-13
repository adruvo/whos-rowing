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


## Ticks between the human's stroke and the duck's, per stroke. -1 = no stroke at all.
func _duck_delays(bot: RowBot, beats: PackedInt32Array, seed_value: int) -> PackedInt32Array:
	var rng: SimRng = SimRng.new(seed_value)
	var delays: PackedInt32Array = PackedInt32Array()
	for beat: int in beats:
		var delay: int = -1
		for tick: int in beat:
			if bot.decide(tick == 0, false, 0.0, rng) != 0.0 and delay < 0:
				delay = tick
		delays.append(delay)
	return delays


func _steady(count: int) -> PackedInt32Array:
	var beats: PackedInt32Array = PackedInt32Array()
	beats.resize(count)
	beats.fill(32)
	return beats


func _slips(mood: RowBot.Mood, beats: PackedInt32Array, seed_value: int) -> PackedInt32Array:
	var bot: RowBot = RowBot.new(1, mood)
	var rng: SimRng = SimRng.new(seed_value)
	var counts: PackedInt32Array = PackedInt32Array()
	counts.resize(RowBot.Slip.size())
	for beat: int in beats:
		for tick: int in beat:
			bot.decide(tick == 0, false, 0.0, rng)
			counts[bot.slip] += 1
	counts[RowBot.Slip.NONE] = 0
	return counts


func _total(counts: PackedInt32Array) -> int:
	var total: int = 0
	for value: int in counts:
		total += value
	return total


func test_a_duck_follows_a_steady_beat_and_gets_focused() -> void:
	var bot: RowBot = RowBot.new(1, RowBot.Mood.LATE)
	var delays: PackedInt32Array = _duck_delays(bot, _steady(40), 4)
	var close: int = 0
	for delay: int in delays:
		close += 1 if delay >= 0 and delay <= RowBot.SHARP_DELAY + 1 else 0
	assert_int(close).is_greater(20)
	assert_float(bot.focus).is_greater(RowBot.START_FOCUS)


func test_hectic_rowing_confuses_the_ducks() -> void:
	var hectic: PackedInt32Array = PackedInt32Array()
	for stroke: int in 80:
		hectic.append(24 + (stroke * 17) % 31)
	for mood: int in RowBot.Mood.values():
		var calm_slips: int = _total(_slips(mood as RowBot.Mood, _steady(80), 9))
		var wild_slips: int = _total(_slips(mood as RowBot.Mood, hectic, 9))
		assert_int(calm_slips).is_greater(0)
		assert_int(wild_slips).is_greater(calm_slips)


func test_every_mood_has_its_own_mistakes() -> void:
	var late: PackedInt32Array = _slips(RowBot.Mood.LATE, _steady(200), 2)
	assert_int(late[RowBot.Slip.LATE]).is_equal(_total(late))
	var dreamy: PackedInt32Array = _slips(RowBot.Mood.DREAMY, _steady(200), 2)
	assert_int(dreamy[RowBot.Slip.MISSED]).is_greater(0)
	assert_int(dreamy[RowBot.Slip.LATE]).is_equal(0)
	var eager: PackedInt32Array = _slips(RowBot.Mood.EAGER, _steady(200), 2)
	assert_int(eager[RowBot.Slip.EARLY]).is_greater(0)
	var moods: Array[int] = []
	for seat: int in 3:
		moods.append(RowBot.mood_for(seat, 7))
	assert_array(moods).contains([RowBot.Mood.EAGER, RowBot.Mood.LATE, RowBot.Mood.DREAMY])


func test_an_eager_duck_rows_alone_and_the_others_wait() -> void:
	for mood: int in RowBot.Mood.values():
		var bot: RowBot = RowBot.new(1, mood as RowBot.Mood)
		var rng: SimRng = SimRng.new(1)
		var rowed: bool = false
		for tick: int in 200:
			rowed = rowed or bot.decide(false, false, 0.0, rng) > 0.0
		assert_bool(rowed).is_equal(mood == RowBot.Mood.EAGER)


func test_a_shout_wakes_a_duck_up() -> void:
	var bot: RowBot = RowBot.new(1, RowBot.Mood.DREAMY)
	bot.focus = 0.1
	bot.shout()
	assert_float(bot.focus).is_equal_approx(0.1 + RowBot.SHOUT_FOCUS, 0.001)
	bot.shout()
	bot.shout()
	assert_float(bot.focus).is_equal(1.0)


func test_a_focused_duck_steers_and_braces_with_the_crew() -> void:
	var powers: Array[float] = []
	for steer: float in [-1.0, 1.0]:
		var bot: RowBot = RowBot.new(1, RowBot.Mood.LATE)
		bot.focus = 1.0
		var rng: SimRng = SimRng.new(4)
		var power: float = 0.0
		for tick: int in 24:
			power = maxf(power, bot.decide(tick == 0, false, steer, rng))
		powers.append(power)
	assert_float(powers[0]).is_greater(powers[1] + 0.4)
	assert_float(powers[1]).is_greater_equal(RowBot.MIN_POWER)
	assert_float(powers[0]).is_less_equal(RowBot.MAX_POWER)
	var bracing: RowBot = RowBot.new(-1, RowBot.Mood.LATE)
	var rng: SimRng = SimRng.new(4)
	for tick: int in 80:
		bracing.decide(tick == 0, tick > 3, 0.0, rng)
	assert_float(bracing.decide(false, true, 0.0, rng)).is_greater(0.0)
	assert_float(bracing.decide(false, false, 0.0, rng)).is_equal(0.0)


func test_a_long_streak_pulls_harder() -> void:
	assert_float(OarSim.sync_boost(1)).is_equal_approx(OarSim.SYNC_BOOST, 0.001)
	assert_float(OarSim.sync_boost(5)).is_greater(OarSim.sync_boost(2))
	assert_float(OarSim.sync_boost(99)).is_equal(OarSim.sync_boost(OarSim.STREAK_CAP + 1))


func test_an_oar_can_be_restored_in_the_middle_of_a_stroke() -> void:
	var original: OarSim = OarSim.new()
	for tick: int in 7:
		original.step(1.0, 0.0)
	var copy: OarSim = OarSim.new()
	copy.restore(original.phase, original.progress(), original.direction, true)
	for tick: int in 40:
		var row: float = 1.0 if tick < 5 else 0.0
		original.step(row, 0.0)
		copy.step(row, 0.0)
		assert_int(copy.phase).is_equal(original.phase)
		assert_int(copy.ticks).is_equal(original.ticks)


func test_an_odd_boat_is_balanced() -> void:
	for seats: int in [2, 3, 4]:
		var spec: BoatSpec = BoatSpec.from_upgrades({}, seats)
		var pull: float = 0.0
		for seat: int in spec.seat_count:
			pull += spec.side_balance(seat) * float(BoatSpec.seat_side(seat))
		assert_float(pull).is_equal_approx(0.0, 0.001)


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
