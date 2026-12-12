extends "res://tools/playtest_base.gd"
## Two instance network playtest over ENet on localhost.
##
##   --netplay=host     hosts, waits for one guest, plays the voyage with the AutoPilot
##   --netplay=client   joins and plays as the guest, from snapshots only
## Options: --speed=N (game speed of the host), --port=N, --demo (two leg voyage).
## Both write out/<role>/track.csv; tools/net_compare.gd checks that they saw the same.
##
## Run: tools\net_test.cmd

const SEED: int = 4242
const TRACK_SECONDS: float = 0.25

var _track: FileAccess
var _track_wait: float = 0.0
var _hold: int = 0
var _rest: int = 0
var _back: bool = false
var _scripted: PlayerInput = PlayerInput.new()


func _process(delta: float) -> void:
	super(delta)
	if _track == null or _game() == null:
		return
	_track_wait -= delta / maxf(Engine.time_scale, 0.01)
	var shown: LegSnapshot = _game().shown()
	if _track_wait > 0.0 or shown.oar_phase.is_empty():
		return
	_track_wait = TRACK_SECONDS
	var newest: LegSnapshot = _game().snapshot()
	_track.store_line(
		(
			"%d,%d,%d,%.3f,%.3f,%d,%.3f,%.3f"
			% [
				int(Time.get_unix_time_from_system() * 1000.0) % 100000000,
				newest.leg,
				newest.tick,
				newest.boat_position.x,
				newest.boat_position.y,
				newest.phase,
				shown.boat_position.x,
				shown.boat_position.y
			]
		)
	)


func _run() -> void:
	if argument == "host":
		await _host()
	else:
		await _client()


func _finished() -> void:
	if _track != null:
		_track.close()


func _host() -> void:
	await _wait(1.0)
	_open_track()
	GameSession.seed_value = SEED
	_focus("Friends")
	await _key(KEY_ENTER)
	await _wait(0.5)
	var screen: LobbyScreen = get_tree().current_scene.find_child("LobbyScreen", true, false)
	screen.port = _port
	if not screen.host_direct():
		_fail("hosting on localhost failed")
		return
	var session: NetSession = screen.session()
	await _until(func() -> bool: return session.player_count() >= 2, 60.0)
	await _wait(0.5)
	await _shot("crew_two_players")
	screen.cast_off()
	await _wait(1.5)
	_expect_scene("Game")
	if _failed:
		return
	var game: Game = _game()
	game.pilots[0] = AutoPilot.new(0, 7, 0.08)
	var started: int = Time.get_ticks_msec()
	var leg_index: int = 0
	while not _failed and game.voyage.phase != VoyageSim.Phase.ENDED:
		await _host_leg(leg_index)
		if game.voyage.phase == VoyageSim.Phase.ENDED:
			break
		await _shot("leg%d_result" % (leg_index + 1))
		game.command_ready()
		await _until(func() -> bool: return game.voyage.phase == VoyageSim.Phase.SHOP, 30.0)
		await _wait(0.5)
		game.command_buy("high_rails")
		await _wait(0.5)
		await _shot("leg%d_shop" % (leg_index + 1))
		game.command_ready()
		await _until(func() -> bool: return game.voyage.phase == VoyageSim.Phase.LEG, 30.0)
		leg_index += 1
	Engine.time_scale = 1.0
	await _wait(1.5)
	await _shot("end")
	var seconds: float = float(Time.get_ticks_msec() - started) / 1000.0
	var bytes: Vector2i = game.net_bytes()
	print(
		(
			"NET host: won=%s coins=%d earned=%d sent=%d B received=%d B in %.1f s"
			% [game.voyage.won, game.voyage.coins, game.voyage.earned, bytes.x, bytes.y, seconds]
		)
	)
	print(
		(
			"NET host: %.2f kB/s up, %.2f kB/s down at game speed %.0f"
			% [float(bytes.x) / seconds / 1000.0, float(bytes.y) / seconds / 1000.0, _speed]
		)
	)
	_report_frames()
	if not game.voyage.won:
		_fail("the crew voyage should be won")
	# Give the guest time to see the end before the session closes.
	await _wait(4.0)


func _host_leg(leg_index: int) -> void:
	var game: Game = _game()
	var leg: LegSim = game.voyage.leg
	Engine.time_scale = _speed
	await _until(func() -> bool: return leg.phase != LegSim.Phase.DOCK, 120.0)
	Engine.time_scale = 1.0
	_measure = true
	await _wait(2.5)
	await _shot("leg%d_cast_off" % (leg_index + 1))
	_measure = false
	Engine.time_scale = _speed
	await _until(func() -> bool: return leg.progress() > 0.5 or leg.is_done(), 400.0)
	Engine.time_scale = 1.0
	await _wait(0.5)
	await _shot("leg%d_river" % (leg_index + 1))
	Engine.time_scale = _speed
	await _until(func() -> bool: return leg.is_done(), 600.0)
	Engine.time_scale = 1.0
	await _wait(1.6)


func _client() -> void:
	await _wait(1.0)
	_open_track()
	_focus("Friends")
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
	await _shot("crew_joined")
	await _until(func() -> bool: return _game() != null, 60.0)
	await _wait(1.0)
	if _failed:
		return
	var game: Game = _game()
	game.set_input_source(_guest_input)
	var shots: Dictionary[String, bool] = {}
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
		elif phase == VoyageSim.Phase.RESULT or phase == VoyageSim.Phase.SHOP:
			game.command_ready()
		else:
			ended = true
		if not shots.has(key):
			shots[key] = true
			await _wait(0.6)
			await _shot(key)
	var bytes: Vector2i = game.net_bytes()
	print(
		(
			"NET client: won=%s coins=%d sent=%d B received=%d B"
			% [game.state.get("won", false), game.state_int("coins"), bytes.x, bytes.y]
		)
	)
	if game.state.get("won", false) != true:
		_fail("the guest should see the voyage won")


## The guest's hands: sit down at the dock, then row along the safe lane. Reads only what
## a guest has, the snapshots and the river rebuilt from the seed.
func _guest_input(snapshot: LegSnapshot) -> PlayerInput:
	var game: Game = _game()
	var slot: int = game.my_slot()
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
	_back = want > AutoPilot.BACK_STEER
	if not _back and want > AutoPilot.REST_STEER:
		_rest = 6
		return
	_hold = OarSim.PULL_TICKS + 1
	_rest = AutoPilot.REST_TICKS + _hold


func _open_track() -> void:
	_track = FileAccess.open(_out_dir.path_join("track.csv"), FileAccess.WRITE)
