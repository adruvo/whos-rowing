extends "res://tools/net_trouble.gd"
## The captain is gone, with real processes over ENet on localhost: who rows on, where, and after
## how many seconds. Started by tools/net_trouble_run.gd, which kills nobody itself: the captain
## ends its own process at the moment it is told, without a word.
##
##   --handover=ann     the first captain. Dies at --moment, leaves through the menu or
##                      closes the window
##   --handover=bob     the first guest, captain after ann. Dies when ann is back aboard
##   --handover=cid, --handover=dan   more guests
##   --handover=annback the first captain starts the game again: "Back to your crew"
## With --eyes (a window, tools/net_trouble_run.gd with the environment variable EYES=cid) a picture
## every half second from the river on goes to out/<role>, named by the clock of the machine.
## Options: --moment=dock|river|yard|join|leave|close, or the id of somebody who makes trouble
## (TroubleDefs.IDS): the captain is gone in the middle of that. --crew=N, and those of
## tools/net_trouble.gd.
##
## Every player writes what it sees with the clock of the machine, so the director can tell how
## long the crew was without a captain.

const ORDER: PackedStringArray = ["ann", "bob", "cid", "dan"]
## The crew is on the river for so long before the captain goes.
const RIVER_SECONDS: float = 6.0
const LOOK_MSEC: int = 500

var _moment: String = ""
var _size: int = 2
## The scene this player already rows in, and whether as the captain.
var _seated: Game = null
var _was_captain: bool = false
var _told_term: int = 0
var _seen_tick: int = 0
var _saw_third: bool = false
var _has_eyes: bool = false
var _next_look: int = 0


func _ready() -> void:
	# The captain who comes back is the one who died: the same settings and save.
	var arguments: PackedStringArray = OS.get_cmdline_user_args()
	_has_eyes = arguments.has("--eyes")
	_moment = DevTools.argument(arguments, "--moment")
	_size = clampi(DevTools.argument(arguments, "--crew").to_int(), 2, 4)
	argument = DevTools.argument(arguments, "--handover")
	keep_files = argument == "annback"
	profile = "ann" if keep_files else argument
	_start()


func _run() -> void:
	Engine.max_fps = 60
	await _wait(1.0)
	if argument == "ann":
		await _first_captain()
	elif argument == "annback":
		await _come_back()
	else:
		await _follow_them()


func _process(delta: float) -> void:
	super(delta)
	var game: Game = _game()
	var net: NetSession = GameSession.net
	if _has_eyes and game != null and Time.get_ticks_msec() >= _next_look:
		_next_look = Time.get_ticks_msec() + LOOK_MSEC
		_look()
	if game == null or net == null or SceneRouter.is_transitioning:
		return
	if game == _seated and net.is_host() == _was_captain:
		return
	if net.is_host() and game.voyage != null:
		_seated = game
		_was_captain = true
		game.pilots[net.my_slot] = AutoPilot.new(net.my_slot, 7, 0.05)
	elif not net.is_host() and game.guest_view() != null:
		_seated = game
		_was_captain = false
		game.set_input_source(_hands)


func _look() -> void:
	await RenderingServer.frame_post_draw
	var clock: int = int(Time.get_unix_time_from_system() * 1000.0)
	var file: String = ProjectSettings.globalize_path("%s/%d.jpg" % [_out_dir, clock])
	get_viewport().get_texture().get_image().save_jpg(file, 0.85)


func _say(text: String) -> void:
	var clock: int = int(Time.get_unix_time_from_system() * 1000.0)
	print("HANDOVER %s @%d: %s" % [argument, clock, text])


func _first_captain() -> void:
	GameSession.seed_value = SEED
	var screen: LobbyScreen = await _screen()
	if not screen.host_direct():
		_fail("hosting on localhost failed")
		return
	var net: NetSession = screen.session()
	net.conditions = conditions()
	var first: int = _size - 1 if _moment == "join" else _size
	await _until(func() -> bool: return net.player_count() == maxi(first, 2), 60.0)
	screen.cast_off()
	await _until(func() -> bool: return _seated != null, 40.0)
	if _failed:
		return
	var game: Game = _game()
	match _moment:
		"dock":
			await _until(func() -> bool: return game.voyage.leg.tick > 60, 40.0)
		"yard":
			await _to_the_yard(game)
		"join":
			await _to_the_river(game)
			_say("the door is open")
			if _size > 2:
				await _until(func() -> bool: return net.player_count() == _size, 60.0)
		_:
			await _to_the_river(game)
			if TroubleDefs.IDS.has(_moment):
				await _meet(game)
			else:
				await _wait(RIVER_SECONDS)
	if _failed:
		return
	_tell_voyage("before")
	if _moment == "leave":
		_say("gone")
		game.leave_to_menu()
		await _wait(1.0)
		await _expect_scene("MainMenu")
		if _find("Rejoin") == null:
			_fail("the captain who left should find the way back in the menu")
		return
	_say("gone")
	if _moment == "close":
		# What the X of the window does; _start() then quits the way every tool does.
		get_tree().root.propagate_notification(NOTIFICATION_WM_CLOSE_REQUEST)
		return
	OS.kill(OS.get_process_id())
	await _wait(5.0)


func _to_the_river(game: Game) -> void:
	game.voyage.leg.dock_ticks_left = 1
	await _until(func() -> bool: return game.voyage.leg.phase == LegSim.Phase.RIVER, 40.0)
	await _until(func() -> bool: return game.voyage.leg.river_ticks > 60, 40.0)


## Somebody makes trouble right now, and is in the middle of it when this returns.
func _meet(game: Game) -> void:
	var kind: int = TroubleDefs.IDS.find(_moment)
	var leg: LegSim = game.voyage.leg
	var y: float = leg.boat.position.y + 14.0
	leg.river.troubles = PackedVector4Array()
	TroubleDealer.clear(leg.river, y)
	leg.troubles.active.clear()
	var trouble: Trouble = leg.troubles.start(leg, Vector4(float(kind), 0.0, y, 0.0))
	if kind == TroubleDefs.Kind.NET:
		# Away from the gap, they are meant to hang in it.
		leg.boat.position.x = leg.river.center_at(leg.boat.position.y) - trouble.now.way
	game.pilots[GameSession.net.my_slot].trouble.answer = TroublePilot.Answer.NEVER
	await _until(func() -> bool: return trouble.now.phase >= TroubleRecord.Phase.HERE, 60.0)
	await _until(func() -> bool: return trouble.ticks > 45, 10.0)
	_say("%s is here, phase %d" % [_moment, trouble.now.phase])


## Whoever is at the helm now still has the same visitor, and everybody else sees it.
func _look_for_it() -> void:
	var kind: int = TroubleDefs.IDS.find(_moment)
	if kind < 1:
		return
	var is_seen: bool = false
	for record: TroubleRecord in _game().snapshot().troubles:
		is_seen = is_seen or record.kind == kind
	if not is_seen:
		_fail("%s got lost with the captain" % _moment)


## Rows only the last meters, then buys something that must not get lost.
func _to_the_yard(game: Game) -> void:
	await _to_the_river(game)
	var leg: LegSim = game.voyage.leg
	var y: float = leg.river.finish_y() - 6.0
	leg.boat.position = Vector2(leg.river.lane_x_at(y), y)
	await _until(func() -> bool: return leg.is_done(), 60.0)
	# net_trouble.gd presses the pay slip away on every machine.
	await _until(func() -> bool: return game.voyage.phase == VoyageSim.Phase.SHOP, 60.0)
	game.voyage.coins += 400
	game.command_buy("horn")
	await _wait(0.4)


## Nobody presses anything in the yard before the last word about it (_see_the_third).
func _is_hurrying() -> bool:
	var in_shop: bool = _game().state_int("phase") == VoyageSim.Phase.SHOP
	return not (_moment == "yard" and in_shop and not _saw_third)


func _follow_them() -> void:
	var is_last: bool = _moment == "join" and argument == ORDER[_size - 1]
	if is_last and _size == 2:
		# Two people: the guest itself is the one who is just coming aboard.
		await _wait(0.1)
	var net: NetSession = await _join()
	if _failed:
		return
	_say("aboard in seat %d" % net.my_slot)
	net.helm_taken.connect(func() -> void: _say("takes the helm"))
	net.closed.connect(func(reason: String) -> void: _say("closed %s" % reason))
	await _until(func() -> bool: return _game() != null, 60.0)
	await _until(func() -> bool: return _is_under_way(2), 90.0)
	if _failed:
		return
	_look_for_it()
	_tell_voyage("after")
	if argument == "bob":
		# The first captain comes back, sees everybody and then loses the second one, too.
		await _until(_is_ann_back, 90.0)
		await _wait(3.0)
		_tell_voyage("before")
		_say("gone")
		OS.kill(OS.get_process_id())
		await _wait(5.0)
	await _see_the_third()


func _come_back() -> void:
	SceneRouter.go_to(SceneRouter.MAIN_MENU)
	await _wait(1.5)
	if _find("Rejoin") == null:
		_fail("the menu should offer the way back to the crew")
		return
	var from: int = Time.get_ticks_msec()
	await _focus("Rejoin")
	await _key(KEY_ENTER)
	await _until(func() -> bool: return _is_under_way(2), 60.0)
	if _failed:
		return
	var net: NetSession = GameSession.net
	net.helm_taken.connect(func() -> void: _say("takes the helm"))
	_say("back in seat %d after %d ms" % [net.my_slot, Time.get_ticks_msec() - from])
	if net.my_slot != 0:
		_fail("everybody finds the own seat again")
	await _see_the_third()


func _see_the_third() -> void:
	await _until(func() -> bool: return _is_under_way(3), 60.0)
	if _failed:
		return
	_tell_voyage("after")
	_saw_third = true
	await _wait(6.0)
	var here: int = 0
	for slot: int in GameSession.net.player_count():
		here += 0 if GameSession.net.is_away(slot) else 1
	_say("at the end %d people under captain %d" % [here, GameSession.net.term()])
	if here != _size - 1:
		_fail("%d people should be left, not %d" % [_size - 1, here])
	# Everybody counts before the first one leaves with a goodbye, and the captain goes last, or
	# somebody would take the helm once more.
	await _wait(4.0 if GameSession.net.is_host() else 1.5)


func _is_ann_back() -> bool:
	var net: NetSession = GameSession.net
	return net.is_host() and not net.is_away(0)


## This player rows (or shops) under the captain with this number and sees the voyage move.
func _is_under_way(term: int) -> bool:
	var net: NetSession = GameSession.net
	var game: Game = _game()
	if net == null or game == null or game != _seated or net.term() < term:
		return false
	if not net.is_host() and (not net.is_joined() or net.is_rejoining()):
		return false
	# The state has to come from this captain.
	if game.state_int("term") < term:
		return false
	if game.state_int("phase") != VoyageSim.Phase.LEG:
		return true
	var picture: LegSnapshot = game.snapshot()
	if _told_term != term:
		_told_term = term
		_seen_tick = picture.tick
		return false
	return not picture.oar_phase.is_empty() and picture.tick > _seen_tick + 6


## What this machine knows, for the director to compare.
func _tell_voyage(moment: String) -> void:
	var game: Game = _game()
	var picture: LegSnapshot = game.snapshot()
	var aboard: int = 0
	for zone: int in picture.crate_zone:
		aboard += 1 if zone == CrateState.Zone.DECK or zone == CrateState.Zone.HELD else 0
	_say(
		(
			"%s: term %d seat %d phase %d leg %d y %.1f docked %d crates %d aboard %d coins %d horn %d"
			% [
				moment,
				GameSession.net.term(),
				GameSession.my_slot(),
				game.state_int("phase"),
				game.state_int("leg"),
				picture.boat_position.y,
				int(picture.phase == LegSim.Phase.DOCK),
				picture.crate_zone.size(),
				aboard,
				game.state_int("coins"),
				VoyageState.number(VoyageState.dictionary(game.state, "upgrades"), "horn")
			]
		)
	)
