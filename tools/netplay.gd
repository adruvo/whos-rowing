extends "res://tools/playtest_base.gd"
## Network playtest with 2 to 4 real processes over ENet on localhost.
##
##   --netplay=host      hosts, waits for the guests, plays the voyage with the AutoPilot
##   --netplay=guest1    joins and plays as a guest (guest1 to guest3), from snapshots only
## Options: --speed=N (game speed, the same on every instance), --port=N, --demo (two leg
## voyage), --crew=N (players to wait for), and a simulated connection: --delay=N (round
## trip in ms), --jitter=N (ms), --loss=N (percent). The connection is scaled with the
## speed, so the game feels it the same at any speed.
## Without --demo the crew rows all four legs of the river (NET_FULL=1 for tools\net_test.cmd).
## --clumsy: everybody rows badly and losing is fine, to see a first evening with friends
## (with --album=N --lang=sk --out=NAME, see playtest_base.gd).
## --hands: the guests play with both hands on every river, as they do on the open one.
## --river=N --leg=N (host, from 0): the crew rows only that leg of that river.
## All write out/<role>/track.csv; tools/net_compare.gd checks that they saw the same.
##
## Run: tools\net_test.cmd

const NetPilot: GDScript = preload("res://tools/net_pilot.gd")
const SEED: int = 4242
## What the captain buys in each boatyard, comma separated.
const PURCHASES: PackedStringArray = ["tinker", "repair,fisher", "tinker,fisher"]
const TRACK_SECONDS: float = 0.25
## The host writes down every tick, so a guest's row always finds its partner.
const HOST_TRACK_SECONDS: float = 0.03
## Own input must be on screen after at most this many frames.
const MAX_RESPONSE_FRAMES: int = 2
## Track rows are left out for this long after a screenshot.
const SHOT_SETTLE_MSEC: int = 600
## Every frame of the voyage longer than this is told with its moment, panels included.
const LONG_FRAME_MSEC: float = 250.0
const LONG_FRAMES_TOLD: int = 8
## A frame of so many milliseconds of game time is a freeze: the picture could not move with the
## boat of the host. For CATCH_UP_MSEC after it a guest writes a row per frame.
const FREEZE_MSEC: float = 150.0
const CATCH_UP_MSEC: float = 300.0

## The hands of a guest on the open river, where rowing alone wins nothing.
var _hands: RefCounted = NetPilot.new()
var _tally: RefCounted = preload("res://tools/leg_tally.gd").new()
var _track: FileAccess
var _track_wait: float = 0.0
## Longest frame since the last row and the time of the last frame, real microseconds.
var _slowest_usec: int = 0
var _frame_usec: int = 0
var _hold: int = 0
var _rest: int = 0
var _back: bool = false
var _scripted: PlayerInput = PlayerInput.new()
var _press_frame: int = -1
var _press_msec: int = -1
var _press_leg: int = -1
var _response: PackedInt32Array = PackedInt32Array()
var _confirm: PackedInt32Array = PackedInt32Array()
var _clumsy: bool = false
## The last freeze in game milliseconds, freezes in a row added up, and the time since its end.
var _froze: float = 0.0
var _thawed: float = 1000000.0
## The longest frames: [milliseconds, what the voyage was doing].
var _long_frames: Array[Array] = []


func _process(delta: float) -> void:
	super(delta)
	_watch_response()
	var now: int = Time.get_ticks_usec()
	if _frame_usec > 0:
		_slowest_usec = maxi(_slowest_usec, now - _frame_usec)
		_note_long_frame(float(now - _frame_usec) / 1000.0)
		_note_freeze(float(now - _frame_usec) / 1000.0 * Engine.time_scale)
	_frame_usec = now
	if _track == null or _game() == null:
		return
	_track_wait -= delta
	if _thawed <= CATCH_UP_MSEC * 2.0:
		_track_wait = 0.0
	var shown: LegSnapshot = _game().shown()
	if _track_wait > 0.0 or shown.oar_phase.is_empty():
		return
	# Saving a screenshot stops this process for a moment while the other one plays on: what
	# it shows right after is late because of the tool, not because of the network.
	if Time.get_ticks_msec() - _shot_msec < SHOT_SETTLE_MSEC:
		return
	var newest: LegSnapshot = _game().snapshot()
	var view: GuestView = _game().guest_view()
	# While the captain is silent a guest rows on by itself. That picture was never received.
	if view != null and newest == view.caretaker.picture:
		newest = view.newest
	# A guest's new leg is built behind the curtain before its first snapshot arrives: an
	# empty one was never received and has no position to compare.
	if newest.oar_phase.is_empty():
		return
	_track_wait = HOST_TRACK_SECONDS if argument == "host" else TRACK_SECONDS
	_track.store_line(
		(
			"%d,%d,%d,%.3f,%.3f,%d,%.3f,%.3f,%.1f,%.2f,%.2f,%.0f,%.0f"
			% [
				int(Time.get_unix_time_from_system() * 1000.0) % 100000000,
				newest.leg,
				newest.tick,
				newest.boat_position.x,
				newest.boat_position.y,
				newest.phase,
				shown.boat_position.x,
				shown.boat_position.y,
				float(_slowest_usec) / 1000.0,
				view.buffer.play_tick if view != null else float(newest.tick),
				view.buffer.delay() if view != null else 0.0,
				_froze,
				_thawed
			]
		)
	)
	_slowest_usec = 0


## The frame that just ended took so long. A picture on the disk is not the game's fault.
func _note_long_frame(msec: float) -> void:
	if msec < LONG_FRAME_MSEC or _game() == null or _game().state.is_empty():
		return
	if Time.get_ticks_msec() - _shot_msec < SHOT_SETTLE_MSEC:
		return
	var game: Game = _game()
	var moment: String = VoyageSim.Phase.find_key(game.state_int("phase"))
	if game.state_int("phase") == VoyageSim.Phase.LEG:
		moment = "%s tick %d" % [LegSim.Phase.find_key(game.snapshot().phase), game.snapshot().tick]
	_long_frames.append([msec, "leg %d %s" % [game.state_int("leg") + 1, moment]])


## What is on screen when a long frame ends is the picture from before it.
func _note_freeze(game_msec: float) -> void:
	if game_msec < FREEZE_MSEC:
		_thawed += game_msec
		return
	_froze = _froze * maxf(1.0 - _thawed / CATCH_UP_MSEC, 0.0) + game_msec
	_thawed = 0.0


## The longest frames of the voyage and when they were, also behind the panels.
func _report_long_frames() -> void:
	_long_frames.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	var told: PackedStringArray = PackedStringArray()
	for index: int in mini(LONG_FRAMES_TOLD, _long_frames.size()):
		told.append("%.0f ms at %s" % _long_frames[index])
	print(
		(
			"NET %s: %d frames over %.0f ms, the longest: %s"
			% [argument, _long_frames.size(), LONG_FRAME_MSEC, "; ".join(told)]
		)
	)


func _run() -> void:
	_clumsy = not DevTools.argument(OS.get_cmdline_user_args(), "--clumsy").is_empty()
	if argument == "host":
		await _host()
	else:
		await _client()


func _finished() -> void:
	_report_long_frames()
	if _track != null:
		_track.close()


## A stroke the guest just asked for: how many frames until its own oar moves on screen,
## and how long until the host's answer arrives.
func _watch_response() -> void:
	var game: Game = _game()
	if game == null or game.guest_view() == null or _press_msec < 0:
		return
	var over: bool = game.state_int("leg") != _press_leg
	if over or game.snapshot().phase == LegSim.Phase.DONE or game.snapshot().air_ticks > 0:
		# The leg ended under the stroke, or the boat flies down a waterfall: no oar answers.
		_press_frame = -1
		_press_msec = -1
		return
	var slot: int = game.my_slot()
	if slot >= mini(game.shown().oar_phase.size(), game.snapshot().oar_phase.size()):
		return
	if _press_frame >= 0 and game.shown().oar_phase[slot] == OarSim.Phase.PULL:
		_response.append(Engine.get_process_frames() - _press_frame)
		if _response[-1] > MAX_RESPONSE_FRAMES:
			var at: LegSnapshot = game.snapshot()
			var msec: int = Time.get_ticks_msec() - _press_msec
			print(
				(
					"NET %s: slow stroke in leg %d, phase %d, tick %d: %d frames, %d ms"
					% [argument, at.leg, at.phase, at.tick, _response[-1], msec]
				)
			)
		_press_frame = -1
	if game.snapshot().oar_phase[slot] == OarSim.Phase.PULL:
		_confirm.append(roundi(float(Time.get_ticks_msec() - _press_msec) * _speed))
		_press_msec = -1


func _host() -> void:
	if DisplayServer.get_name() == "headless":
		Engine.max_fps = 120
	await _wait(1.0)
	_open_track()
	var seed_word: String = DevTools.argument(OS.get_cmdline_user_args(), "--seed")
	GameSession.seed_value = SEED + seed_word.to_int()
	await _focus("Friends")
	await _key(KEY_ENTER)
	await _wait(0.5)
	var screen: LobbyScreen = get_tree().current_scene.find_child("LobbyScreen", true, false)
	screen.port = _port
	if not screen.host_direct():
		_fail("hosting on localhost failed")
		return
	var session: NetSession = screen.session()
	session.conditions = conditions()
	_tell_line(session)
	var crew: int = maxi(DevTools.argument(OS.get_cmdline_user_args(), "--crew").to_int(), 2)
	await _until(func() -> bool: return session.player_count() >= crew, 60.0)
	await _wait(0.5)
	await _shot("crew_%d_players" % crew)
	screen.cast_off()
	# A long voyage, not the first stage of the season, unless one is named.
	var place: String = DevTools.argument(OS.get_cmdline_user_args(), "--stage")
	GameSession.stage = StageDefs.index_of(place) if not place.is_empty() else StageDefs.NONE
	if place == "open":
		GameSession.stage = StageDefs.OPEN
	var river: String = DevTools.argument(OS.get_cmdline_user_args(), "--river")
	if not river.is_empty():
		GameSession.river_index = clampi(river.to_int(), 0, RiverDefs.count() - 1)
	await _wait(1.5)
	await _expect_scene("Game")
	if _failed:
		return
	var game: Game = _game()
	await _jump_to_leg(game)
	game.pilots[0] = AutoPilot.new(0, 7, 0.08)
	if _clumsy:
		game.pilots[0].style = AutoPilot.Style.CHAOS
	var started: int = Time.get_ticks_msec()
	Engine.time_scale = _speed
	var leg_index: int = 0
	while not _failed and game.voyage.phase != VoyageSim.Phase.ENDED:
		await _host_leg(leg_index)
		if game.voyage.phase == VoyageSim.Phase.ENDED:
			break
		await _shot("leg%d_result" % (leg_index + 1))
		game.command_ready()
		await _until(func() -> bool: return game.voyage.phase == VoyageSim.Phase.SHOP, 30.0)
		await _wait(0.5)
		# Another contract and other parts in every yard of a whole voyage.
		var offers: PackedStringArray = game.voyage.offers
		if game.voyage.open == null and not offers.is_empty():
			game.command_contract(offers[leg_index % offers.size()])
		for id: String in PURCHASES[leg_index % PURCHASES.size()].split(","):
			game.command_buy(id)
		await _wait(0.5)
		await _shot("leg%d_shop" % (leg_index + 1))
		game.command_ready()
		if game.voyage.open != null:
			await _hands.call("point_as_host", self, game, leg_index)
		await _until(func() -> bool: return game.voyage.phase == VoyageSim.Phase.LEG, 60.0)
		leg_index += 1
	Engine.time_scale = 1.0
	await _wait(1.5)
	await _shot("end")
	var seconds: float = float(Time.get_ticks_msec() - started) / 1000.0
	var bytes: Vector2i = GameSession.net.traffic()
	print(
		(
			"NET host: river %d leg %d/%d won=%s coins=%d earned=%d sent=%d B received=%d B in %.1f s"
			% [
				game.voyage.river_index,
				game.voyage.leg_index + 1,
				game.voyage.leg_total,
				game.voyage.won,
				game.voyage.coins,
				game.voyage.earned,
				bytes.x,
				bytes.y,
				seconds
			]
		)
	)
	print(
		(
			"NET host: %.2f kB/s up, %.2f kB/s down at game speed %.0f"
			% [float(bytes.x) / seconds / 1000.0, float(bytes.y) / seconds / 1000.0, _speed]
		)
	)
	_report_frames()
	_tally.call("tell", "%d over the network" % game.voyage.player_count)
	if game.voyage.open != null:
		# Nobody wins the open river, it is over when the last lifebuoy is gone.
		print("NET host: open river, %d stretches" % game.voyage.open.behind())
	elif not game.voyage.won and not _clumsy:
		var last: LegResult = game.voyage.last_result
		var how: String = (
			"outcome %d, %d of %d crates" % [last.outcome, last.delivered, last.loaded]
		)
		_fail("the crew voyage should be won, last leg: " + how)
	# Give the guest time to see the end before the session closes.
	await _wait(4.0)


## --leg=N: the crew rows only leg N (from 0) of the river, the last one for the hardest.
func _jump_to_leg(game: Game) -> void:
	var first: int = DevTools.argument(OS.get_cmdline_user_args(), "--leg").to_int()
	if first <= 0:
		return
	first = mini(first, RiverDefs.leg_count(game.voyage.river_index) - 1)
	game.voyage.leg_total = maxi(game.voyage.leg_total, first + 1)
	game.voyage.leg_index = first
	game.voyage.start_leg()
	game.play_leg_again()
	await _wait(0.5)


func _host_leg(leg_index: int) -> void:
	var leg: LegSim = _game().voyage.leg
	await _until(func() -> bool: return leg.phase != LegSim.Phase.DOCK, 120.0)
	_measure = true
	await _wait(1.0)
	await _shot("leg%d_cast_off" % (leg_index + 1))
	await _until(func() -> bool: return _tally.call("watch", leg) or leg.progress() > 0.5, 400.0)
	await _shot("leg%d_river" % (leg_index + 1))
	await _until(func() -> bool: return _tally.call("watch", leg), 600.0)
	_measure = false
	await _wait(1.6)


func _client() -> void:
	if DisplayServer.get_name() == "headless":
		Engine.max_fps = 120
	await _wait(1.0)
	_open_track()
	await _focus("Friends")
	await _key(KEY_ENTER)
	await _wait(0.5)
	var screen: LobbyScreen = get_tree().current_scene.find_child("LobbyScreen", true, false)
	screen.port = _port
	var session: NetSession = screen.session()
	for attempt: int in 20:
		if session.is_joined():
			break
		if not session.is_active():
			screen.join_direct("127.0.0.1")
		await _wait(1.0)
	if not session.is_joined():
		_fail("could not join the host on localhost")
		return
	session.conditions = conditions()
	_tell_line(session)
	# The guest reads the captain's pick before the cast off.
	await _until(func() -> bool: return not screen.plan_text().is_empty(), 10.0)
	if screen.plan_text().is_empty():
		_fail("the guest never saw the captain's pick")
		return
	print("NET %s: captain's pick %s" % [argument, screen.plan_text().replace("\n", " / ")])
	await _shot("crew_joined")
	await _until(func() -> bool: return _game() != null, 60.0)
	await _wait(1.0)
	if _failed:
		return
	var game: Game = _game()
	Engine.time_scale = _speed
	game.set_input_source(_guest_input, _is_pressing)
	var shots: Dictionary[String, bool] = {}
	var heard: PackedStringArray = PackedStringArray()
	var ended: bool = false
	while not _failed and not ended:
		await _wait(0.5)
		if not is_instance_valid(game) or _game() != game:
			_fail("the guest was dropped before the voyage ended")
			return
		var phase: int = game.state_int("phase")
		var newest: LegSnapshot = game.snapshot()
		var key: String = "leg%d_phase%d" % [game.state_int("leg") + 1, phase]
		if phase == VoyageSim.Phase.LEG:
			var span: float = maxf(game.river().finish_y() - River.DOCK_Y, 1.0)
			var progress: float = (newest.boat_position.y - River.DOCK_Y) / span
			key = "leg%d_river" % (game.state_int("leg") + 1)
			if newest.phase != LegSim.Phase.RIVER or progress < 0.5:
				continue
		elif phase == VoyageSim.Phase.SHOP:
			# The captain buys a part a moment after the yard opens: it must be told. Waiting in
			# vain is no reason to leave: this once ended guests while the captain stood still.
			await _patience(func() -> bool: return not _news(game).is_empty(), 4.0)
			if not _news(game).is_empty() and not heard.has(_news(game)):
				heard.append(_news(game))
				shots[key] = true
				await _shot(key)
			game.command_ready()
		elif phase == VoyageSim.Phase.RESULT:
			game.command_ready()
		elif phase == VoyageSim.Phase.CROSSROADS:
			var mine: Array = game.state["points"]
			if mine[game.my_slot()] == Crossroads.NOBODY:
				game.command_contract(OpenWater.OFFER + str(game.my_slot() % 2))
		else:
			ended = true
		if not shots.has(key):
			shots[key] = true
			await _wait(0.6)
			await _shot(key)
	var bytes: Vector2i = GameSession.net.traffic()
	print(
		(
			"NET %s: won=%s coins=%d sent=%d B received=%d B"
			% [argument, game.state.get("won", false), game.state_int("coins"), bytes.x, bytes.y]
		)
	)
	_report_response(game)
	_report_line(game, session)
	print("NET %s: purchases heard: %s" % [argument, " / ".join(heard)])
	if game.state_int("buys") > 0 and heard.is_empty():
		_fail("the captain bought a part and the guest was not told")
	if OpenNews.is_open(game.state):
		var behind: int = VoyageState.number(OpenNews.run(game.state), "behind")
		print("NET %s: open river, %d stretches" % [argument, behind])
	elif game.state.get("won", false) != true and not _clumsy:
		_fail("the guest should see the voyage won")


## Every time somebody loses the line or gets it back, with the moment on the wall clock.
func _tell_line(session: NetSession) -> void:
	session.rejoining.connect(_say_line.bind("lost the line"))
	session.rejoined.connect(_say_line.bind("has the line back"))
	session.closed.connect(func(reason: String) -> void: _say_line("crew over: %s" % reason))
	session.seat_dropped.connect(func(slot: int) -> void: _say_line("seat %d dropped out" % slot))
	session.seat_taken.connect(func(slot: int) -> void: _say_line("seat %d is taken" % slot))


func _say_line(text: String) -> void:
	print("NET %s: %s at %s" % [argument, text, Time.get_time_string_from_system()])


## The purchase line of the open boatyard, "" without one.
func _news(game: Game) -> String:
	var panel: GamePanel = game.current_panel()
	if panel is ShopPanel:
		var shop: ShopPanel = panel
		return shop.news_text()
	return ""


## The guest's hands: sit down at the dock, then row along the safe lane. Reads only what
## a guest has, the snapshots and the river rebuilt from the seed.
func _guest_input(snapshot: LegSnapshot) -> PlayerInput:
	var game: Game = _game()
	var slot: int = game.my_slot()
	if OpenNews.is_open(game.state) or "--hands" in OS.get_cmdline_user_args():
		var made: PlayerInput = _hands.call("step", game.state, slot, snapshot)
		# One hand on the keys: a second counter of presses would be read as presses.
		_scripted = made
		if _hands.get("rows") != true:
			return made
	_scripted.row = 0.0
	_scripted.back = 0.0
	_scripted.move = Vector2.ZERO
	if slot >= snapshot.player_state.size() or game.river() == null:
		return _scripted
	if _rest > 0:
		_rest -= 1
	match snapshot.player_state[slot]:
		CrewMember.State.STANDING:
			if _rest > 0:
				return _scripted
			var offset: Vector2 = BoatSpec.seat_position(slot) - snapshot.player_position[slot]
			if offset.length() < CrewSim.SIT_REACH * 0.6:
				_scripted.press_interact()
				_rest = 20
			else:
				var world: Vector2 = (
					snapshot.boat_right() * offset.x + snapshot.boat_forward() * offset.y
				)
				_scripted.move = Vector2(world.x, -world.y).normalized()
		CrewMember.State.SWIMMING:
			var back: Vector2 = -snapshot.player_position[slot]
			_scripted.move = Vector2(back.x, -back.y).normalized()
		CrewMember.State.SEATED:
			if snapshot.phase == LegSim.Phase.RIVER:
				_guest_row(snapshot, slot)
			elif snapshot.phase == LegSim.Phase.DOCK:
				# Hoists crates aboard while the captain carries some.
				var is_pulling: bool = snapshot.tick % 32 < OarSim.PULL_TICKS
				_scripted.row = 1.0 if is_pulling else 0.0
	return _scripted


func _guest_row(snapshot: LegSnapshot, slot: int) -> void:
	if _hold > 0:
		_hold -= 1
		if _back:
			_scripted.back = 1.0
		else:
			_scripted.row = 1.0
		return
	if _rest > 0:
		return
	var river: River = _game().river()
	var target_x: float = river.lane_x_at(snapshot.boat_position.y + LegSim.STEER_LOOK)
	var wanted: float = atan2(target_x - snapshot.boat_position.x, LegSim.STEER_LOOK)
	var error: float = wrapf(wanted - snapshot.boat_heading, -PI, PI)
	var hint: float = clampf(error * 2.2 - snapshot.boat_turn * 0.7, -1.0, 1.0)
	var want: float = hint * float(BoatSpec.seat_side(slot))
	if _clumsy:
		want *= 0.2
	_back = want > AutoPilot.BACK_STEER
	if not _back and want > AutoPilot.REST_STEER:
		_rest = 6
		return
	_hold = OarSim.PULL_TICKS + 1
	_rest = AutoPilot.REST_TICKS + _hold
	if _clumsy:
		_rest += randi_range(0, 24)
	_press_frame = Engine.get_process_frames()
	_press_msec = Time.get_ticks_msec()
	_press_leg = _game().state_int("leg")


## What the bad line took from this guest, and whether the end of a leg was among it.
func _report_line(game: Game, session: NetSession) -> void:
	if session.conditions == null:
		return
	var snapshots: int = 0
	var ends: PackedStringArray = PackedStringArray()
	for bytes: PackedByteArray in session.conditions.lost:
		if bytes[0] != NetWire.Message.SNAPSHOT:
			continue
		snapshots += 1
		var snapshot: LegSnapshot = SnapshotCodec.decode(bytes.slice(1))
		if snapshot != null and snapshot.phase == LegSim.Phase.DONE:
			ends.append("leg %d tick %d" % [snapshot.leg + 1, snapshot.tick])
	var newest: LegSnapshot = game.snapshot()
	print(
		(
			"NET %s: lost %d loose packets, %d snapshots, ends of a leg among them: %s"
			% [
				argument,
				session.conditions.lost.size(),
				snapshots,
				", ".join(ends) if not ends.is_empty() else "none"
			]
		)
	)
	print(
		(
			"NET %s: newest snapshot leg %d tick %d of %d, finished %s"
			% [
				argument,
				newest.leg + 1,
				newest.tick,
				game.state_int("tick"),
				newest.phase == LegSim.Phase.DONE
			]
		)
	)


func _open_track() -> void:
	_track = FileAccess.open(_out_dir.path_join("track.csv"), FileAccess.WRITE)


## The scripted button went down after the last input tick, like a finger would do it.
func _is_pressing() -> bool:
	return _hold > OarSim.PULL_TICKS


## Prints and checks how the own input felt.
func _report_response(game: Game) -> void:
	if OpenNews.is_open(game.state):
		return
	if _response.is_empty() or _confirm.is_empty():
		_fail("the guest never rowed")
		return
	var frames: Array = Array(_response)
	var slowest: int = frames.max()
	var waited: int = 0
	for msec: int in _confirm:
		waited += msec
	var predictor: GuestPredictor = game.guest_view().predictor
	print(
		(
			"NET %s: own stroke on screen after %d frames at worst (%d strokes)"
			% [argument, slowest, _response.size()]
		)
	)
	print(
		(
			"NET %s: host confirmed strokes after %d ms, oar corrections %d, own position off by %.2f m"
			% [argument, waited / _confirm.size(), predictor.oar_corrections, predictor.worst_error]
		)
	)
	if slowest > MAX_RESPONSE_FRAMES:
		_fail("own input took %d frames to show" % slowest)
