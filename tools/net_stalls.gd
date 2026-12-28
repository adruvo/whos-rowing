extends "res://tools/netplay.gd"
## Machines that stand still and lines that break, on purpose: a host and three guests with real
## processes over ENet row one short voyage of four legs, and at each moment of PLAN somebody
## freezes for seconds. Nobody may be lost, everybody must see the same voyage and the win.
##
##   --stalls=host, --stalls=guest1 to guest3, started by tools/net_trouble_run.gd
##
## A moment is a part of a leg (from 1): "dock", "river", "yard", or "leg", the very frame in
## which a machine learns that the next leg begins. CUT closes the connection instead.

const CUT: float = -1.0
## Moment, who, seconds.
const PLAN: Array[Array] = [
	["dock1", "host", 8.0],
	["river1", "guest1", 8.0],
	["yard1", "host", 9.0],
	["leg2", "host guest1 guest2 guest3", 6.0],
	["river2", "guest1 guest2 guest3", 8.0],
	["yard2", "guest2", 10.0],
	["leg3", "host", 8.0],
	["river3", "host", 16.0],
	["leg4", "guest3", CUT],
	["river4", "guest1", 34.0],
]
## So long after a stall a guest must be in its seat again with fresh pictures of the river.
const BACK_MSEC: int = 6000
## A process that starved on a busy machine is not called lost at once.
const LONGEST_WAIT: float = 60.0
## The host lets everybody find back for so long before the leg goes on.
const CALM_SECONDS: float = 7.0
## The crew rows only the last meters of every leg.
const LAST_METERS: float = 45.0

var _done: Dictionary[String, bool] = {}
var _told_legs: Dictionary[int, bool] = {}
var _answer_wait: float = 0.0
## A guest that is still finding back: its next stall waits, or the first is blamed for both.
var _is_finding: bool = false


## Freezes this process at its moments. Runs before the game's own frame.
func _process(delta: float) -> void:
	super(delta)
	var game: Game = _game()
	if game == null or game.state.is_empty() or _failed:
		return
	_tell_leg_end(game)
	for entry: Array in PLAN:
		var moment: String = entry[0]
		var who: String = entry[1]
		if _is_finding or _done.has(moment) or not _is_now(game, moment):
			continue
		_done[moment] = true
		if who.split(" ").has(argument):
			var seconds: float = entry[2]
			_stall(moment, seconds)
	_answer_wait -= delta
	if argument != "host" and _answer_wait <= 0.0:
		_answer_wait = 0.5
		if VoyageState.is_yard(game.state_int("phase")):
			game.command_ready()


func _is_now(game: Game, moment: String) -> bool:
	var part: String = moment.left(-1)
	if game.state_int("leg") + 1 != moment.right(1).to_int():
		return false
	var phase: int = game.state_int("phase")
	if part == "yard":
		return phase == VoyageSim.Phase.SHOP
	if phase != VoyageSim.Phase.LEG:
		return false
	var picture: LegSnapshot = game.snapshot()
	if part == "leg":
		return true
	if picture.oar_phase.is_empty():
		return false
	if part == "dock":
		return picture.phase == LegSim.Phase.DOCK and picture.tick > 20
	return picture.phase == LegSim.Phase.RIVER and picture.tick > 60


func _stall(moment: String, seconds: float) -> void:
	if seconds == CUT:
		_say("cuts the line at %s" % moment)
		GameSession.net.peer().close()
	else:
		_say("freezes for %.0f s at %s" % [seconds, moment])
		OS.delay_msec(int(seconds * 1000.0))
	if argument != "host":
		_find_back(moment)


## A guest after its own stall: how long until the picture moves again in the old seat.
func _find_back(moment: String) -> void:
	var from: int = Time.get_ticks_msec()
	var seat: int = GameSession.my_slot()
	_is_finding = true
	await get_tree().process_frame
	var game: Game = _game()
	var tick: int = game.snapshot().tick if game != null else 0
	await _patience(func() -> bool: return _is_in_step(seat, tick), LONGEST_WAIT)
	_is_finding = false
	var took: int = Time.get_ticks_msec() - from
	_say("in step %d ms after %s, seat %d" % [took, moment, GameSession.my_slot()])
	if not _is_in_step(seat, tick):
		_fail("never found back after %s" % moment)
	elif took > BACK_MSEC:
		_fail("needed %d ms to find back after %s" % [took, moment])


func _is_in_step(seat: int, tick: int) -> bool:
	var game: Game = _game()
	if game == null or GameSession.net == null or GameSession.my_slot() != seat:
		return false
	var net: NetSession = GameSession.net
	if not net.is_joined() or net.is_rejoining() or net.is_away(seat):
		return false
	return game.state_int("phase") != VoyageSim.Phase.LEG or game.snapshot().tick != tick


## What this machine knows at the end of a leg: the same line on all of them.
func _tell_leg_end(game: Game) -> void:
	var leg: int = game.state_int("leg") + 1
	var over: bool = game.state_int("phase") != VoyageSim.Phase.LEG
	var picture: LegSnapshot = game.snapshot()
	if not over or _told_legs.has(leg) or picture.phase != LegSim.Phase.DONE:
		return
	if game.state_int("phase") == VoyageSim.Phase.SHOP:
		return
	_told_legs[leg] = true
	print(
		(
			"END %d: coins %d, hull %d, parts %s, crates %s in %s, won %s"
			% [
				leg,
				game.state_int("coins"),
				game.state_int("hull"),
				str(VoyageState.dictionary(game.state, "upgrades")),
				str(Array(picture.crate_type)),
				str(Array(picture.crate_zone)),
				VoyageState.flag(game.state, "won")
			]
		)
	)


func _say(text: String) -> void:
	print("STALLS %s: %s" % [argument, text])


func _watch_line(net: NetSession) -> void:
	net.conditions = conditions()
	_tell_line(net)


func _open_crew_screen() -> LobbyScreen:
	await _wait(1.0)
	_open_track()
	await _focus("Friends")
	await _key(KEY_ENTER)
	await _wait(0.5)
	var screen: LobbyScreen = get_tree().current_scene.find_child("LobbyScreen", true, false)
	screen.port = _port
	return screen


func _host() -> void:
	Engine.max_fps = 60
	GameSession.seed_value = SEED
	var screen: LobbyScreen = await _open_crew_screen()
	if not screen.host_direct():
		_fail("hosting on localhost failed")
		return
	var net: NetSession = screen.session()
	_watch_line(net)
	await _until(func() -> bool: return net.player_count() == 4, LONGEST_WAIT)
	if _failed:
		return
	screen.cast_off()
	# The long voyage: a stage is lost with less than half of its crates.
	GameSession.stage = StageDefs.NONE
	var river: String = DevTools.argument(OS.get_cmdline_user_args(), "--river")
	GameSession.river_index = clampi(river.to_int(), 0, RiverDefs.count() - 1)
	await _until(func() -> bool: return _game() != null and _game().voyage != null, LONGEST_WAIT)
	if _failed:
		return
	var game: Game = _game()
	game.pilots[0] = AutoPilot.new(0, 7, 0.08)
	while not _failed and game.voyage.phase != VoyageSim.Phase.ENDED:
		await _short_leg(game)
	_say("voyage over, won %s" % game.voyage.won)
	if not game.voyage.won:
		_fail("the short voyage should be won")
	# The others see the end before the session closes, also one that is still frozen.
	await _wait(5.0)


## One leg: the dock, a while on the river, then only the last meters, the pay slip, the yard.
func _short_leg(game: Game) -> void:
	var number: int = game.voyage.leg_index + 1
	var leg: LegSim = game.voyage.leg
	await _until(func() -> bool: return leg.tick > 30, LONGEST_WAIT)
	await _let_pass(["leg%d" % number, "dock%d" % number])
	if leg.phase == LegSim.Phase.DOCK:
		leg.dock_ticks_left = 1
	await _until(func() -> bool: return leg.phase == LegSim.Phase.RIVER, LONGEST_WAIT)
	await _until(func() -> bool: return leg.tick > 90, LONGEST_WAIT)
	await _let_pass(["river%d" % number])
	var y: float = leg.river.finish_y() - LAST_METERS
	leg.boat.position = Vector2(leg.river.lane_x_at(y), y)
	leg.boat.heading = 0.0
	await _until(func() -> bool: return leg.is_done(), 200.0)
	await _wait(2.0)
	if _failed or game.voyage.phase == VoyageSim.Phase.ENDED:
		return
	game.command_ready()
	await _until(func() -> bool: return game.voyage.phase == VoyageSim.Phase.SHOP, LONGEST_WAIT)
	await _wait(0.5)
	for id: String in PURCHASES[(number - 1) % PURCHASES.size()].split(","):
		game.command_buy(id)
	await _wait(1.0)
	game.command_ready()
	await _until(func() -> bool: return game.voyage.leg != leg, LONGEST_WAIT)


## Time for what PLAN does at these moments, and for everybody to find back.
func _let_pass(moments: PackedStringArray) -> void:
	for entry: Array in PLAN:
		var moment: String = entry[0]
		if not moments.has(moment):
			continue
		var who: String = entry[1]
		var seconds: float = entry[2]
		await _wait(CALM_SECONDS + (0.0 if who == "host" else maxf(seconds, 0.0)))


func _client() -> void:
	Engine.max_fps = 60
	var screen: LobbyScreen = await _open_crew_screen()
	var net: NetSession = screen.session()
	for attempt: int in 40:
		if net.is_joined():
			break
		if not net.is_active():
			screen.join_direct("127.0.0.1")
		await _wait(0.5)
	if not net.is_joined():
		_fail("could not join the host on localhost")
		return
	_watch_line(net)
	await _until(func() -> bool: return _game() != null, LONGEST_WAIT)
	await _wait(1.0)
	if _failed:
		return
	var game: Game = _game()
	game.set_input_source(_guest_input, _is_pressing)
	await _patience(
		func() -> bool:
			return (
				_failed
				or not is_instance_valid(game)
				or _game() != game
				or game.state_int("phase") == VoyageSim.Phase.ENDED
			),
		400.0
	)
	if not is_instance_valid(game) or _game() != game:
		_fail("thrown out of the voyage before its end")
		return
	await _wait(2.5)
	if game.state.get("won", false) != true:
		_fail("did not see the voyage won")
