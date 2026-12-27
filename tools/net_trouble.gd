extends "res://tools/playtest_base.gd"
## The bad days of a crew, with real processes over ENet on localhost. One host and several
## guests; tools/net_trouble.sh (or .cmd) starts, kills and restarts them.
##
##   --trouble=host      hosts, rows, and checks every step the guests cause
##   --trouble=crash     joins, rows a while, then dies without a goodbye (the process is
##                       gone like after a crash). Its save stays.
##   --trouble=return    the same player again, with the same save: presses "Back to your
##                       crew" in the menu and must get the old seat
##   --trouble=late      joins while the boat is on the river, must get a new seat. Later it
##                       loses the line for a moment and must come back by itself
##   --trouble=old       speaks an old protocol and must be told the host's version
##   --trouble=rude      joins, gets thrown out and must not get back in
## Options: --port, --speed, --delay, --jitter, --loss like tools/netplay.gd, --river=N (from 0).

const SEED: int = 77

var _until_ready: float = 0.5
var _scripted: PlayerInput = PlayerInput.new()
var _closed_with: String = ""


func _ready() -> void:
	# The returning player is the crashed one: both use the same settings and save, and
	# the save is kept.
	keep_files = argument == "return"
	profile = "ashore" if argument == "crash" or argument == "return" else argument
	_start()


## The common beginning of all playtests.
func _start() -> void:
	super._ready()


func _run() -> void:
	if DisplayServer.get_name() == "headless":
		Engine.max_fps = 120
	await _wait(1.0)
	match argument:
		"host":
			await _host()
		"crash":
			await _crash()
		"return":
			await _return()
		"late":
			await _late()
		"old":
			await _old()
		_:
			await _rude()


## Nobody holds the crew up between two legs.
func _process(delta: float) -> void:
	super(delta)
	_until_ready -= delta
	if _until_ready > 0.0 or _game() == null:
		return
	_until_ready = 0.5
	if VoyageState.is_yard(_game().state_int("phase")) and argument != "old" and _is_hurrying():
		_game().command_ready()


func _is_hurrying() -> bool:
	return true


func _say(text: String) -> void:
	print("TROUBLE %s: %s" % [argument, text])


func _screen() -> LobbyScreen:
	await _focus("Friends")
	await _key(KEY_ENTER)
	await _wait(0.4)
	var screen: LobbyScreen = get_tree().current_scene.find_child("LobbyScreen", true, false)
	screen.port = _port
	return screen


func _host() -> void:
	GameSession.seed_value = SEED
	var screen: LobbyScreen = await _screen()
	if not screen.host_direct():
		_fail("hosting on localhost failed")
		return
	var net: NetSession = screen.session()
	net.conditions = conditions()
	await _until(func() -> bool: return net.player_count() == 2, 60.0)
	if _failed:
		return
	_say("guest is in the lobby")
	screen.cast_off()
	# The long voyage: a stage is lost with less than half of its crates.
	GameSession.stage = StageDefs.NONE
	var river: String = DevTools.argument(OS.get_cmdline_user_args(), "--river")
	if not river.is_empty():
		GameSession.river_index = clampi(river.to_int(), 0, RiverDefs.count() - 1)
	await _until(func() -> bool: return _game() != null and _game().voyage != null, 30.0)
	if _failed:
		return
	var game: Game = _game()
	_say("rowing river %d" % game.voyage.river_index)
	game.pilots[0] = AutoPilot.new(0, 7, 0.05)
	for part: Callable in [_host_crash, _host_late, _host_kick, _host_leave]:
		if not _failed:
			await part.call(game, net)


## A guest dies and comes back. A check after a failed wait never runs: _until returns at
## once when something failed, so every part ends quickly.
func _host_crash(game: Game, net: NetSession) -> void:
	var leg: LegSim = game.voyage.leg
	await _until(func() -> bool: return leg.phase == LegSim.Phase.RIVER, 100.0)
	var since: int = Time.get_ticks_msec()
	# Nobody said goodbye: for the host the line is only quiet, but a duck rows at once.
	await _until(func() -> bool: return not _is_aboard(1), 90.0)
	if _failed:
		return
	var duck: bool = game.voyage.leg.is_duck_at(1)
	_say("guest 1 gone (waited %d ms), duck rows: %s" % [Time.get_ticks_msec() - since, duck])
	if not duck:
		_fail("a duck should take over the oar of a lost rower")
	await _until(func() -> bool: return _is_aboard(1), 90.0)
	if _failed:
		return
	await _wait(0.5)
	_say("guest 1 is back in seat 1, aboard: %s" % _is_aboard(1))
	if net.player_count() != 2 or not _is_aboard(1):
		_fail("the returning guest should have the old seat")


## A guest comes late, then loses the line for a moment.
func _host_late(game: Game, net: NetSession) -> void:
	await _until(func() -> bool: return net.player_count() == 3, 90.0)
	if _failed:
		return
	await _wait(0.5)
	_say("late guest got seat 2 in leg phase %d" % game.voyage.leg.phase)
	if game.voyage.player_count != 3:
		_fail("the late guest should be part of the voyage")
	await _until(func() -> bool: return net.is_away(2), 60.0)
	await _until(func() -> bool: return not net.is_away(2), 60.0)
	if not _failed:
		_say("late guest came back by itself")


func _host_kick(_game_scene: Game, net: NetSession) -> void:
	await _until(func() -> bool: return net.player_count() == 4, 90.0)
	if _failed:
		return
	await _wait(1.0)
	_say("throwing seat 3 out")
	net.kick(3)
	await _until(func() -> bool: return net.is_away(3), 10.0)
	# Give the rude one time to knock again.
	await _wait(5.0)
	if not net.is_away(3):
		_fail("a kicked player should stay out")


func _host_leave(game: Game, _net: NetSession) -> void:
	_say("still rowing: tick %d, hull %.0f" % [game.voyage.leg.tick, game.voyage.leg.boat.hull])
	var bytes: Vector2i = GameSession.net.traffic()
	_say("sent %d B, received %d B" % [bytes.x, bytes.y])
	game.leave_to_menu()
	await _wait(2.0)
	await _expect_scene("MainMenu")


func _is_aboard(slot: int) -> bool:
	var members: Array[CrewMember] = _game().voyage.leg.crew.members
	return slot < members.size() and members[slot].state != CrewMember.State.AWAY


func _join() -> NetSession:
	var screen: LobbyScreen = await _screen()
	var net: NetSession = screen.session()
	for attempt: int in 40:
		if net.is_joined():
			break
		if not net.is_active():
			screen.join_direct("127.0.0.1")
		await _wait(0.5)
	if not net.is_joined():
		_fail("could not join the host")
		return net
	net.conditions = conditions()
	net.closed.connect(func(reason: String) -> void: _closed_with = reason)
	return net


## Into the game and onto the river, sitting still at the own oar.
func _aboard() -> void:
	await _until(func() -> bool: return _game() != null and _game().guest_view() != null, 60.0)
	await _until(
		func() -> bool: return _game().snapshot().player_state.size() > _game().my_slot(), 60.0
	)
	if not _failed:
		_game().set_input_source(_hands)


## Walks to the own seat and rows with the beat of the boat.
func _hands(snapshot: LegSnapshot) -> PlayerInput:
	var slot: int = _game().my_slot()
	_scripted.row = 0.0
	_scripted.move = Vector2.ZERO
	if slot >= snapshot.player_state.size():
		return _scripted
	if snapshot.player_state[slot] == CrewMember.State.STANDING:
		var offset: Vector2 = BoatSpec.seat_position(slot) - snapshot.player_position[slot]
		if offset.length() > CrewSim.SIT_REACH * 0.6:
			_scripted.move = Vector2(offset.x, -offset.y).normalized()
		elif snapshot.tick % 30 == 0:
			_scripted.press_interact()
	elif snapshot.player_state[slot] == CrewMember.State.SEATED:
		_scripted.row = 1.0 if snapshot.tick % 40 < 14 else 0.0
	return _scripted


func _on_river() -> bool:
	return _game() != null and _game().snapshot().phase == LegSim.Phase.RIVER


func _crash() -> void:
	var net: NetSession = await _join()
	_say("seat %d" % net.my_slot)
	await _aboard()
	await _until(_on_river, 100.0)
	await _wait(3.0)
	_say("dying now")
	# No goodbye, no save, nothing: what a crash or a dead battery does.
	OS.kill(OS.get_process_id())
	await _wait(5.0)


func _return() -> void:
	# The menu was built before this tool switched to the kept save.
	SceneRouter.go_to(SceneRouter.MAIN_MENU)
	await _wait(1.5)
	var button: Node = get_tree().current_scene.find_child("Rejoin", true, false)
	if button == null:
		_fail("the menu should offer the way back to the crew")
		return
	await _focus("Rejoin")
	await _key(KEY_ENTER)
	var started: int = Time.get_ticks_msec()
	await _aboard()
	if _failed:
		return
	var slot: int = _game().my_slot()
	_say("back in seat %d after %d ms" % [slot, Time.get_ticks_msec() - started])
	if slot != 1:
		_fail("the old seat was number 1")
	await _until_the_end()


func _late() -> void:
	var net: NetSession = await _join()
	await _aboard()
	if _failed:
		return
	_say("seat %d, river %d, leg %d" % [net.my_slot, _game().state_int("river"), _leg()])
	if net.my_slot != 2:
		_fail("a late guest should get the next free seat")
	await _wait(3.0)
	var log: Array[String] = []
	net.rejoining.connect(func() -> void: log.append("lost"))
	net.rejoined.connect(func() -> void: log.append("back"))
	var cut: int = Time.get_ticks_msec()
	net.peer().close()
	await _until(func() -> bool: return log.has("back"), 40.0)
	_say("line cut, back in seat %d after %d ms" % [net.my_slot, Time.get_ticks_msec() - cut])
	if net.my_slot != 2:
		_fail("the seat should be the same")
	await _until_the_end()


func _leg() -> int:
	return _game().state_int("leg") + 1


## The host leaves at last: the returned player takes the helm and the late one is with it. Then
## that captain goes, too, and the last one has the boat alone.
func _until_the_end() -> void:
	var net: NetSession = GameSession.net
	var rowed: int = _game().snapshot().tick
	await _wait(2.0)
	if _game() == null or _game().snapshot().tick <= rowed:
		_fail("the snapshots should go on")
	await _until(func() -> bool: return net.term() == 2 and not net.is_rejoining(), 150.0)
	var is_next: bool = argument == "return"
	_say("captain 2 has the helm, my seat is %d" % net.my_slot)
	if _failed or net.is_host() != is_next:
		_fail("the player in seat 1 should be the next captain")
		return
	if is_next:
		await _until(func() -> bool: return net.player_count() > 2 and not net.is_away(2), 20.0)
		await _until(func() -> bool: return _game() != null and _game().voyage != null, 20.0)
		await _wait(3.0)
		_game().leave_to_menu()
		await _wait(1.0)
		await _expect_scene("MainMenu")
		return
	await _until(func() -> bool: return net.is_host() and net.term() == 3, 60.0)
	await _until(func() -> bool: return _game() != null and _game().voyage != null, 20.0)
	await _wait(2.0)
	_say("alone with the helm at tick %d" % (_game().snapshot().tick if not _failed else -1))


func _old() -> void:
	var peer: ENetMultiplayerPeer = ENetMultiplayerPeer.new()
	peer.create_client("127.0.0.1", _port)
	var told: PackedStringArray = PackedStringArray()
	var said: bool = false
	for frame: int in 1200:
		peer.poll()
		if peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED and not said:
			said = true
			peer.set_target_peer(1)
			peer.put_packet(PackedByteArray([NetWire.Message.HELLO, 87, 82, 1, 0]))
		while peer.get_available_packet_count() > 0:
			var bytes: PackedByteArray = peer.get_packet()
			if bytes[0] == NetWire.Message.BYE:
				told = NetWire.read_bye(bytes.slice(1))
		if not told.is_empty():
			break
		await get_tree().process_frame
	_say("told: %s" % ", ".join(told))
	if told.is_empty() or told[0] != "NET_VERSION" or told[1].is_empty():
		_fail("an old version should be told so")


func _rude() -> void:
	var net: NetSession = await _join()
	await _aboard()
	await _until(func() -> bool: return not net.is_active(), 60.0)
	await _wait(1.5)
	_say("told: %s" % _closed_with)
	if _closed_with != "NET_KICKED":
		_fail("a kicked guest should be told so")
	await _expect_scene("MainMenu")
	if get_tree().current_scene.find_child("Rejoin", true, false) != null:
		_fail("a kicked guest gets no way back in the menu")
	var screen: LobbyScreen = await _screen()
	var again: Array[String] = []
	screen.session().closed.connect(func(reason: String) -> void: again.append(reason))
	screen.join_direct("127.0.0.1")
	await _until(func() -> bool: return not again.is_empty(), 10.0)
	_say("knocking again: %s" % ", ".join(again))
	if again != ["NET_KICKED"]:
		_fail("a kicked guest should stay out")
