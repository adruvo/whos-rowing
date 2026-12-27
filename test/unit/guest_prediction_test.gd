extends GdUnitTestSuite
## What makes a guest feel at home on a bad line: NetConditions, InputQueue,
## SnapshotBuffer, CrewMotion, GuestPredictor and GuestView.

const TICK_MSEC: float = 1000.0 / float(LegSim.TICKS_PER_SECOND)

var _river: River
var _leg: LegSim
var _queue: InputQueue
var _guest: GuestView
var _shown: LegSnapshot
var _up: NetConditions
var _down: NetConditions
var _number: int = 0
var _now: int = 0


func before_test() -> void:
	_start(0.0, 0.0, 0.0)


func _start(round_trip: float, jitter: float, loss: float) -> void:
	_river = SimFixtures.straight(900.0, 24.0, 1.0)
	_leg = SimFixtures.leg_on_river(_river, 2, [0, 3])
	_queue = InputQueue.new()
	_guest = GuestView.new()
	_guest.begin_leg(0, 1, _river, BoatSpec.new())
	_shown = LegSnapshot.new()
	_up = NetConditions.new(round_trip, jitter, loss, 3)
	_down = NetConditions.new(round_trip, jitter, loss, 4)
	_number = 0
	_now = 0


func _held(row: float, move: Vector2 = Vector2.ZERO) -> PlayerInput:
	var input: PlayerInput = PlayerInput.new()
	input.row = row
	input.move = move
	return input


## One tick of a host and a guest with the line of NetConditions between them.
func _tick(input: PlayerInput, host_input: PlayerInput = null) -> void:
	_now += 1
	var msec: float = float(_now) * TICK_MSEC
	_number += 1
	var sent: PackedFloat32Array = [
		float(_number), input.row, input.move.x, input.move.y, float(input.interact)
	]
	_up.hold(2, sent.to_byte_array(), false, msec)
	for packet: Dictionary in _up.take_due(msec):
		var bytes: PackedByteArray = packet["bytes"]
		var parts: PackedFloat32Array = bytes.to_float32_array()
		var arrived: PlayerInput = _held(parts[1], Vector2(parts[2], parts[3]))
		arrived.interact = roundi(parts[4])
		_queue.push(roundi(parts[0]), arrived)
	var inputs: Array[PlayerInput] = SimFixtures.inputs(2)
	if host_input != null:
		inputs[0] = host_input
	inputs[1] = _queue.pop()
	_leg.step(inputs)
	var snapshot: LegSnapshot = LegSnapshot.new()
	snapshot.capture(_leg, _leg.events, _now)
	snapshot.player_ack[1] = _queue.acked
	_down.hold(1, SnapshotCodec.encode(snapshot), false, msec)
	_guest.pass_time(BoatSim.DT)
	for packet: Dictionary in _down.take_due(msec):
		var bytes: PackedByteArray = packet["bytes"]
		_guest.receive(bytes)
	_guest.predictor.step(_number, input)
	_guest.show(_shown, BoatSim.DT, 0.0)
	_guest.take_events()


func test_a_bad_line_delays_drops_and_keeps_reliable_packets() -> void:
	var line: NetConditions = NetConditions.new(100.0, 0.0, 0.0)
	line.hold(1, PackedByteArray([1]), false, 0.0)
	assert_int(line.take_due(49.0).size()).is_equal(0)
	assert_int(line.take_due(51.0).size()).is_equal(1)
	var bad: NetConditions = NetConditions.new(100.0, 30.0, 0.3, 8)
	for index: int in 200:
		bad.hold(1, PackedByteArray([index]), index % 2 == 0, float(index))
	var reliable: Array[int] = []
	var total: int = 0
	for packet: Dictionary in bad.take_due(5000.0):
		var bytes: PackedByteArray = packet["bytes"]
		total += 1
		if bytes[0] % 2 == 0:
			reliable.append(bytes[0])
	assert_int(reliable.size()).is_equal(100)
	for index: int in range(1, reliable.size()):
		assert_int(reliable[index]).is_greater(reliable[index - 1])
	assert_int(total).is_between(150, 190)
	assert_int(bad.dropped).is_greater(20)


func test_the_input_queue_sorts_out_repeats_gaps_and_crowds() -> void:
	var queue: InputQueue = InputQueue.new()
	queue.push(1, _held(1.0))
	queue.push(1, _held(0.0))
	queue.push(2, _held(0.5))
	assert_int(queue.waiting()).is_equal(2)
	assert_float(queue.pop().row).is_equal(1.0)
	assert_int(queue.acked).is_equal(1)
	assert_float(queue.pop().row).is_equal(0.5)
	# A gap repeats the last input, a long silence lets go of the oar.
	assert_float(queue.pop().row).is_equal(0.5)
	for tick: int in InputQueue.SILENT_TICKS + 1:
		queue.pop()
	assert_float(queue.pop().row).is_equal(0.0)
	for number: int in range(3, 40):
		queue.push(number, _held(0.0))
	assert_int(queue.waiting()).is_equal(InputQueue.MAX_WAITING)
	assert_int(queue.acked).is_equal(39 - InputQueue.MAX_WAITING)
	# With a steady crowd it catches up.
	for number: int in range(40, 120):
		queue.push(number, _held(0.0))
		queue.pop()
	assert_int(queue.waiting()).is_less(4)


func test_the_snapshot_buffer_orders_blends_and_guesses() -> void:
	var buffer: SnapshotBuffer = SnapshotBuffer.new()
	var out: LegSnapshot = LegSnapshot.new()
	assert_bool(buffer.sample(out)).is_false()
	for tick: int in [10, 12, 11, 12, 13]:
		var frame: LegSnapshot = LegSnapshot.new()
		frame.tick = tick
		frame.phase = LegSim.Phase.RIVER
		frame.boat_position = Vector2(0.0, float(tick))
		frame.boat_velocity = Vector2(0.0, 30.0)
		buffer.push(frame)
	buffer.play_tick = 11.5
	assert_bool(buffer.sample(out)).is_true()
	assert_float(out.boat_position.y).is_equal_approx(11.5, 0.01)
	buffer.play_tick = 15.0
	buffer.sample(out)
	assert_float(out.boat_position.y).is_equal_approx(15.0, 0.01)
	buffer.play_tick = 200.0
	buffer.sample(out)
	assert_float(out.boat_position.y).is_less(13.0 + SnapshotBuffer.MAX_GUESS + 0.1)
	assert_float(buffer.delay()).is_greater_equal(SnapshotBuffer.BASE_DELAY)
	buffer.clear()
	assert_bool(buffer.is_empty()).is_true()


## A guest whose frames take too long loses time: the host runs 1.4 times as fast as its clock.
## It used to fall up to a second behind although the snapshots were there.
func test_a_guest_that_loses_time_keeps_up_with_what_arrived() -> void:
	var buffer: SnapshotBuffer = SnapshotBuffer.new()
	var host: float = 0.0
	var sent: int = -2
	var worst: float = 0.0
	for frame: int in 400:
		host += 1.4 if frame > 100 and frame < 300 else 1.0
		buffer.pass_time(1.0 / 30.0)
		while sent + 2 <= int(host):
			sent += 2
			var snapshot: LegSnapshot = LegSnapshot.new()
			snapshot.tick = sent
			buffer.push(snapshot)
		var before: float = buffer.play_tick
		buffer.advance(1.0 / 30.0)
		assert_float(buffer.play_tick).is_greater_equal(before)
		if frame > 20:
			worst = maxf(worst, float(sent) - buffer.play_tick - buffer.delay())
	assert_float(worst).is_less(8.0)


## Tick by tick at 60 frames a second: the host is always at real time, its snapshots need 2 ticks.
## freezes: {frame of the guest: seconds it stands still}, stalls: the same for the host.
## Returns how many ticks behind the host the picture is, one entry per frame of the guest.
func _play(frames: int, freezes: Dictionary, stalls: Dictionary) -> Array[Vector2]:
	var buffer: SnapshotBuffer = SnapshotBuffer.new()
	var now: float = 0.0
	var host_lost: float = 0.0
	var host_until: float = 0.0
	var sent: int = -2
	var seen: Array[Vector2] = []
	var on_the_way: Array[Vector2i] = []
	for frame: int in frames:
		var freeze: float = freezes.get(frame, 0.0)
		var length: float = maxf(freeze, 1.0 / 60.0)
		var stall: float = stalls.get(frame, 0.0)
		if stall > 0.0:
			host_until = now + stall
			host_lost += stall
		now += length
		var host: float = (now if now >= host_until else host_until) - host_lost
		while sent + 2 <= int(host * 30.0) and now >= host_until:
			sent += 2
			var at: float = float(sent) / 30.0 + host_lost
			on_the_way.append(Vector2i(sent, int(at * 1000.0) + 66))
		buffer.pass_time(length)
		while not on_the_way.is_empty() and on_the_way[0].y <= int(now * 1000.0):
			var snapshot: LegSnapshot = LegSnapshot.new()
			snapshot.tick = on_the_way.pop_front().x
			buffer.push(snapshot)
		var before: float = buffer.play_tick
		# The engine cuts the delta of a long frame.
		buffer.advance(minf(length, 8.0 / 60.0))
		assert_float(buffer.play_tick).is_greater_equal(before)
		seen.append(Vector2(now, host * 30.0 - buffer.play_tick))
	return seen


func _worst(seen: Array[Vector2], from: float, to: float) -> float:
	var worst: float = 0.0
	for at: Vector2 in seen:
		if at.x >= from and at.x <= to:
			worst = maxf(worst, absf(at.y))
	return worst


## 8 ticks are 2 m in the fastest water: the limit of tools/net_compare.gd is 2.4 m. In 0.13.0 one
## frame of 770 ms left the picture 20 ticks behind and it needed 2.2 s to come back.
func test_a_guest_that_froze_is_with_the_others_again_within_a_blink() -> void:
	for freeze: float in [0.3, 0.77, 1.5, 6.0]:
		var seen: Array[Vector2] = _play(900, {300: freeze}, {})
		assert_float(_worst(seen, 2.0, 4.9)).is_less(7.0)
		var thawed: float = 5.0 + freeze
		assert_float(_worst(seen, thawed + 0.25, thawed + 5.0)).is_less(8.0)


## Frames of 400 ms one after another, as on a machine that is far too busy.
func test_a_guest_with_a_row_of_long_frames_does_not_fall_farther_behind_each_time() -> void:
	var freezes: Dictionary = {}
	for frame: int in range(300, 310):
		freezes[frame] = 0.4
	var seen: Array[Vector2] = _play(900, freezes, {})
	var thawed: float = 5.0 + 10.0 * 0.4
	assert_float(_worst(seen, 5.1, thawed)).is_less(16.0)
	assert_float(_worst(seen, thawed + 0.25, thawed + 5.0)).is_less(8.0)


## The host stands still: the boat drifts on a little, stops, and goes on with the host again.
func test_a_host_that_froze_does_not_leave_the_picture_ahead_of_it() -> void:
	for stall: float in [0.8, 1.5, 6.0]:
		var seen: Array[Vector2] = _play(900, {}, {300: stall})
		assert_float(_worst(seen, 5.0, 5.0 + stall)).is_less(SnapshotBuffer.MAX_GUESS + 3.0)
		assert_float(_worst(seen, 5.0 + stall + 1.0, 14.0 + stall)).is_less(8.0)


func test_events_of_a_freeze_are_not_all_played_at_once() -> void:
	var played: int = 0
	for tick: int in range(2, 240, 2):
		var snapshot: LegSnapshot = LegSnapshot.new()
		snapshot.capture(_leg, [SimEvent.create(SimEvent.Type.BUMP, 0, 1.0, Vector2.ZERO)], tick)
		snapshot.tick = tick
		_guest.receive(SnapshotCodec.encode(snapshot))
	_guest.buffer.play_tick = 238.0
	for event: SimEvent in _guest.take_events():
		played += 1
	assert_int(played).is_between(5, int(GuestView.STALE) / 2 + 2)


func test_the_frame_clock_finds_the_time_the_engine_cut() -> void:
	var clock: FrameClock = FrameClock.new()
	assert_float(clock.step(0.016, 1000000)).is_equal(0.016)
	assert_float(clock.step(0.017, 1016000)).is_equal(0.017)
	assert_float(clock.step(0.133, 1786000)).is_equal_approx(0.77, 0.001)
	# At four times the speed a second of the clock is four of the game.
	assert_float(clock.step(0.5, 2786000, 4.0)).is_equal_approx(4.0, 0.001)


## A process that stood still for a second reads a second of packets at once: they came in evenly
## and must not all be held back from now on.
func test_a_bad_line_does_not_delay_what_came_in_during_a_freeze_again() -> void:
	var line: NetConditions = NetConditions.new(120.0, 0.0, 0.0)
	line.hold_all([], 1000.0)
	var packets: Array[Dictionary] = []
	for index: int in 10:
		packets.append({"from": 1 + index % 2, "bytes": PackedByteArray([4, index])})
	line.hold_all(packets, 2000.0)
	assert_int(line.take_due(2000.0).size()).is_equal(9)
	line.hold_all(packets, 2100.0)
	line.forget(2)
	for packet: Dictionary in line.take_due(9000.0):
		var from: int = packet["from"]
		assert_int(from).is_equal(1)
	line.hold_all(packets, 9000.0)
	line.clear()
	assert_int(line.take_due(99000.0).size()).is_equal(0)


func test_crew_motion_walks_swims_and_stays_on_the_dock() -> void:
	var member: CrewMember = CrewMember.new()
	for tick: int in 30:
		CrewMotion.walk(member, Vector2(0.0, -1.0), 0.0, false)
	assert_float(member.position.y).is_equal_approx(CrewSim.WALK_SPEED, 0.05)
	for tick: int in 300:
		CrewMotion.walk(member, Vector2(-1.0, 0.0), 0.0, true)
	assert_float(member.position.x).is_greater_equal(CrewSim.DOCK_LEFT - 0.001)
	assert_bool(CrewMotion.is_off_deck(Vector2(9.0, 0.0))).is_true()
	assert_bool(CrewMotion.is_at_hull(Vector2.ZERO)).is_true()
	assert_bool(CrewMotion.is_off_deck(CrewMotion.climb_spot(Vector2(9.0, 9.0)))).is_false()
	var world: Vector2 = CrewMotion.turn_to_local(Vector2(1.0, 0.0), PI * 0.5)
	assert_vector(world).is_equal_approx(Vector2(0.0, 1.0), Vector2(0.001, 0.001))


func test_the_own_stroke_shows_on_the_same_tick_on_a_slow_line() -> void:
	_start(120.0, 20.0, 0.02)
	var period: int = OarSim.PULL_TICKS + OarSim.RECOVER_TICKS + 8
	for tick: int in 60:
		_tick(_held(0.0))
	var strokes: int = 0
	var worst: int = 0
	for stroke: int in 24:
		var waited: int = -1
		for tick: int in period:
			_tick(_held(1.0 if tick < OarSim.PULL_TICKS else 0.0))
			if waited < 0 and _shown.oar_phase[1] == OarSim.Phase.PULL:
				waited = tick
		strokes += 1 if waited >= 0 else 0
		worst = maxi(worst, waited)
	assert_int(strokes).is_equal(24)
	assert_int(worst).is_less_equal(1)
	assert_int(_guest.predictor.oar_corrections).is_less(4)
	# The host rowed the same strokes a little later, the boat stays together.
	assert_float(_leg.boat.position.y).is_greater(20.0)
	assert_float(_shown.boat_position.distance_to(_leg.boat.position)).is_less(2.0)


## Rowing at the dock hoists crates (DockHand): a guest must not wait for the captain to see it.
func test_the_own_stroke_shows_at_once_at_the_dock_too() -> void:
	_start(120.0, 20.0, 0.02)
	var spec: BoatSpec = BoatSpec.from_upgrades({}, 2)
	_leg = LegSim.new(_river, spec, 2, [0, 3, 0, 3, 0, 3, 0, 3], SimRng.new(1))
	_leg.crew.seat_all(_leg.cargo)
	for tick: int in 30:
		_tick(_held(0.0))
	var strokes: int = 0
	for stroke: int in 4:
		var waited: int = -1
		for tick: int in OarSim.PULL_TICKS + OarSim.RECOVER_TICKS + 8:
			_tick(_held(1.0 if tick < OarSim.PULL_TICKS else 0.0))
			if waited < 0 and _shown.oar_phase[1] == OarSim.Phase.PULL:
				waited = tick
				assert_int(_shown.phase).is_equal(LegSim.Phase.DOCK)
		assert_int(waited).is_between(0, 1)
		strokes += 1
	assert_int(strokes).is_equal(4)
	assert_int(_guest.predictor.oar_corrections).is_less(3)
	assert_int(_leg.cargo.aboard_count()).is_greater_equal(2)


func test_the_own_character_walks_at_once_and_agrees_with_the_host() -> void:
	_start(120.0, 10.0, 0.0)
	for tick: int in 60:
		_tick(_held(0.0))
	var stand: PlayerInput = _held(0.0)
	stand.interact = 1
	_tick(stand)
	assert_int(_shown.player_state[1]).is_equal(CrewMember.State.STANDING)
	var walk: PlayerInput = _held(0.0, Vector2(0.0, -1.0))
	walk.interact = 1
	var start: Vector2 = _shown.player_position[1]
	for tick: int in 3:
		_tick(walk)
	assert_float(_shown.player_position[1].distance_to(start)).is_greater(0.05)
	for tick: int in 6:
		_tick(walk)
	for tick: int in 40:
		_tick(stand)
	var host: CrewMember = _leg.crew.members[1]
	assert_float(_shown.player_position[1].distance_to(host.position)).is_less(0.15)
	assert_float(_guest.predictor.worst_error).is_less(0.5)


func test_own_events_are_not_played_twice() -> void:
	for tick: int in 5:
		_tick(_held(0.0))
	var own: SimEvent = SimEvent.create(SimEvent.Type.STROKE, 1, 1.0, Vector2.ZERO)
	var other: SimEvent = SimEvent.create(SimEvent.Type.STROKE, 0, 1.0, Vector2.ZERO)
	assert_bool(_guest.predictor.is_own_event(own)).is_true()
	assert_bool(_guest.predictor.is_own_event(other)).is_false()


func test_broken_and_foreign_packets_are_refused() -> void:
	assert_bool(_guest.receive(PackedByteArray([1, 2, 3]))).is_false()
	var snapshot: LegSnapshot = LegSnapshot.new()
	snapshot.capture(_leg, _leg.events, 1)
	snapshot.leg = 2
	assert_bool(_guest.receive(SnapshotCodec.encode(snapshot))).is_false()
