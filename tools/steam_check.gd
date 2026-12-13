extends SceneTree
## Integration check against the real Steam client. Not part of CI.
## Run: tools\steam_check.cmd   (app id from GameConfig.STEAM_APP_ID)
##
## Uses the same path as the game (the Platform autoload and its SteamBackend) and Valve's
## test app 480 (Spacewar) names. It changes nothing: on app 480 the backend refuses every
## stat, achievement and score, and this check proves exactly that. The lobby is private
## or for friends and left at the end. Voice is only asked whether it is there, the
## microphone stays closed.
## It never prints the Steam id or the player's name.

const TIMEOUT_SECONDS: float = 15.0
## Names that exist on app 480.
const BOARD_CANDIDATES: PackedStringArray = ["Feet Traveled", "Quickest Win"]
const STAT_INT: String = "NumGames"
const STAT_FLOAT: String = "FeetTraveled"
const ACHIEVEMENT: String = "ACH_WIN_ONE_GAME"
const UNOWNED_DLC: int = 999999

var _started: bool = false
var _passed: int = 0
var _failed: int = 0
var _skipped: int = 0
var _backend: PlatformBackend
var _signals: Dictionary[String, Array] = {}


func _process(_delta: float) -> bool:
	if not _started:
		_started = true
		_run()
	return false


func _run() -> void:
	var platform: Node = root.get_node_or_null("Platform")
	var found: Variant = platform.get("backend") if platform != null else null
	if not found is SteamBackend:
		_fail("init", "Platform.backend is not SteamBackend. Is Steam running and logged in?")
		_finish()
		return
	_backend = found
	var steam: SteamBackend = found
	_pass("init", "steamInitEx ok, backend 'steam', app %d" % GameConfig.STEAM_APP_ID)
	_check(
		"identity",
		not steam.player_name().is_empty() and steam.player_id().to_int() > 0,
		"persona name and Steam id present (not printed)"
	)
	_check_stats(steam)
	_check_achievement(steam)
	_check(
		"dlc", not steam.owns_dlc(UNOWNED_DLC), "isDLCInstalled(%d) answered false" % UNOWNED_DLC
	)
	_check_presence(steam)
	await _check_leaderboards(steam)
	await _check_inventory(steam)
	await _check_lobby(steam)
	_skip("overlay", "store page, invite dialog and checkout need the overlay of a Steam launch")
	_skip("purchase", "startPurchase needs an own app with Inventory Service item definitions")
	_finish()


## Reading works, writing has to be refused while the app is Valve's test app.
func _check_stats(steam: SteamBackend) -> void:
	var blocked: bool = not SteamBackend.may_write(GameConfig.STEAM_APP_ID)
	if not blocked:
		_skip("stat writes", "own app id: not checked here, it would write for real")
		return
	var games: int = steam.get_stat_int(STAT_INT)
	var feet: float = steam.get_stat_float(STAT_FLOAT)
	_pass("stat read", "getStatInt %s, getStatFloat %s answered" % [STAT_INT, STAT_FLOAT])
	var int_refused: bool = not steam.set_stat_int(STAT_INT, games + 1)
	var float_refused: bool = not steam.set_stat_float(STAT_FLOAT, feet + 1.0)
	var same: bool = steam.get_stat_int(STAT_INT) == games
	same = same and is_equal_approx(steam.get_stat_float(STAT_FLOAT), feet)
	_check(
		"stat writes blocked",
		int_refused and float_refused and same and not steam.store_stats(),
		"the test app refuses setStat and storeStats, values unchanged"
	)


func _check_achievement(steam: SteamBackend) -> void:
	if SteamBackend.may_write(GameConfig.STEAM_APP_ID):
		_skip("achievement writes", "own app id: not checked here")
		return
	var before: bool = steam.is_achievement_unlocked(ACHIEVEMENT)
	var refused: bool = not steam.unlock_achievement(ACHIEVEMENT)
	refused = refused and not steam.clear_achievement(ACHIEVEMENT)
	_check(
		"achievement writes blocked",
		refused and steam.is_achievement_unlocked(ACHIEVEMENT) == before,
		"the test app refuses setAchievement and clearAchievement on %s" % ACHIEVEMENT
	)


func _check_presence(steam: SteamBackend) -> void:
	var ok: bool = steam.set_rich_presence("status", "Integration check")
	steam.clear_rich_presence()
	_check("rich presence", ok, "setRichPresence accepted, then cleared")


func _check_leaderboards(steam: SteamBackend) -> void:
	_watch(steam.leaderboard_received, "board")
	_watch(steam.score_submitted, "score")
	var board: String = ""
	for candidate: String in BOARD_CANDIDATES:
		_signals["board"] = []
		steam.fetch_top(candidate, 5)
		if not await _wait("board"):
			continue
		var success: bool = _signals["board"][0][2]
		if success:
			board = candidate
			break
	if board == "":
		_fail("leaderboard find", "none of %s found on this app" % str(BOARD_CANDIDATES))
		return
	var top: Array[LeaderboardEntry] = _signals["board"][0][1]
	_pass("leaderboard find", "findLeaderboard('%s')" % board)
	var shaped: bool = top.size() > 0 and top[0].rank == 1 and top[0].player_id.to_int() > 0
	_check("leaderboard top", shaped, "downloadLeaderboardEntries global: %d rows" % top.size())

	_signals["board"] = []
	steam.fetch_around_player(board, 2, 2)
	if not await _wait("board"):
		_fail("leaderboard around", "no answer")
		return
	var around: Array[LeaderboardEntry] = _signals["board"][0][1]
	var around_ok: bool = _signals["board"][0][2]
	var own: LeaderboardEntry = null
	for entry: LeaderboardEntry in around:
		if entry.is_local_player:
			own = entry
	_check(
		"leaderboard around",
		around_ok,
		(
			"downloadLeaderboardEntries around user: %d rows, own row %s"
			% [around.size(), "found" if own != null else "absent (player has no score)"]
		)
	)
	if SteamBackend.may_write(GameConfig.STEAM_APP_ID):
		_skip("leaderboard upload", "own app id: not checked here")
		return
	steam.submit_score(board, 1, PackedInt32Array(), true)
	var answered: bool = await _wait("score")
	var refused: bool = answered and _signals["score"][0][1] == false
	_check("leaderboard upload blocked", refused, "the test app refuses scores")


func _check_inventory(steam: SteamBackend) -> void:
	var singleton: Object = Engine.get_singleton("Steam")
	_watch(Signal(singleton, "inventory_definition_update"), "defs")
	_watch(steam.inventory_changed, "inventory")
	_watch(steam.store_items_received, "prices")
	var load_ok: bool = singleton.call("loadItemDefinitions")
	# The update signal only comes when the app has item definitions; app 480 has none.
	var got_defs: bool = await _wait("defs", 3.0)
	_check(
		"inventory definitions",
		load_ok,
		(
			"loadItemDefinitions accepted, inventory_definition_update %s"
			% ("received" if got_defs else "not sent (no definitions on this app)")
		)
	)
	steam.refresh_inventory()
	_check(
		"inventory items",
		await _wait("inventory"),
		(
			"getAllItems, inventory_result_ready, getResultItems: %d kinds owned"
			% steam.owned_items().size()
		)
	)
	steam.list_store_items()
	if await _wait("prices"):
		var items: Array[StoreItem] = _signals["prices"][0][0]
		_pass("inventory prices", "requestPrices answered, %d priced items" % items.size())
	else:
		_fail("inventory prices", "requestPrices gave no inventory_request_prices_result")


func _check_lobby(steam: SteamBackend) -> void:
	var lobby: PlatformLobby = steam.lobby()
	_watch(lobby.created, "created")
	lobby.create(2, PlatformLobby.Visibility.PRIVATE)
	if not await _wait("created"):
		_fail("lobby create", "no lobby_created")
		return
	var created: bool = _signals["created"][0][0]
	_check("lobby create", created and lobby.is_in_lobby(), "createLobby private, 2 members")
	if not created:
		return
	var data_ok: bool = lobby.set_data("check", "ok") and lobby.get_data("check") == "ok"
	var members_ok: bool = lobby.member_ids().size() == 1 and lobby.is_owner()
	var names_ok: bool = lobby.member_ids()[0] == steam.player_id()
	_check(
		"lobby read back",
		data_ok and members_ok and names_ok,
		"owner, member list and lobby data read back"
	)
	var peer: MultiplayerPeer = lobby.create_host_peer()
	var hosting: bool = (
		peer != null and peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED
	)
	_check("multiplayer peer", hosting, "SteamMultiplayerPeer.host_with_lobby, peer id 1 hosting")
	if peer != null:
		root.multiplayer.multiplayer_peer = peer
		await process_frame
		var is_server: bool = root.multiplayer.is_server()
		_check("multiplayer api", is_server, "peer accepted by Godot's MultiplayerAPI as server")
		root.multiplayer.multiplayer_peer = null
		peer.close()
	lobby.leave()
	_check("lobby leave", not lobby.is_in_lobby(), "leaveLobby")
	await _check_lobby_access(lobby)
	var voice: PlatformVoice = steam.voice()
	_check(
		"voice",
		voice.is_available() and not voice.is_recording() and voice.sample_rate() > 0,
		"voice codec there, %d Hz, microphone closed" % voice.sample_rate()
	)


## The lobby the game really makes: for friends, then invite only. Steam has no call that
## reads the type back, so the answer of setLobbyType and the lobby data are checked.
func _check_lobby_access(lobby: PlatformLobby) -> void:
	_signals["created"] = []
	lobby.create(4, PlatformLobby.Visibility.FRIENDS)
	if not await _wait("created"):
		_fail("lobby for friends", "no lobby_created")
		return
	var friends: String = lobby.get_data(PlatformLobby.ACCESS_KEY)
	_check("lobby for friends", friends == "friends", "access reads back as '%s'" % friends)
	var changed: bool = lobby.set_visibility(PlatformLobby.Visibility.PRIVATE)
	var invite: String = lobby.get_data(PlatformLobby.ACCESS_KEY)
	_check(
		"lobby invite only",
		changed and invite == "invite",
		"setLobbyType accepted, access reads back as '%s'" % invite
	)
	lobby.leave()
	_check("lobby leave again", not lobby.is_in_lobby(), "leaveLobby")


func _watch(source: Signal, key: String) -> void:
	_signals[key] = []
	var arguments: int = 0
	for info: Dictionary in source.get_object().get_signal_list():
		if info["name"] == source.get_name():
			var list: Array = info["args"]
			arguments = list.size()
	match arguments:
		0:
			source.connect(func() -> void: _signals[key].append([]))
		1:
			source.connect(func(a: Variant) -> void: _signals[key].append([a]))
		2:
			source.connect(func(a: Variant, b: Variant) -> void: _signals[key].append([a, b]))
		_:
			source.connect(
				func(a: Variant, b: Variant, c: Variant) -> void: _signals[key].append([a, b, c])
			)


func _wait(key: String, seconds: float = TIMEOUT_SECONDS) -> bool:
	var deadline: int = Time.get_ticks_msec() + int(seconds * 1000.0)
	while _signals[key].is_empty():
		if Time.get_ticks_msec() > deadline:
			return false
		await process_frame
	return true


func _check(step: String, ok: bool, detail: String) -> void:
	if ok:
		_pass(step, detail)
	else:
		_fail(step, detail)


func _pass(step: String, detail: String) -> void:
	_passed += 1
	print("PASS  %-22s %s" % [step, detail])


func _fail(step: String, detail: String) -> void:
	_failed += 1
	print("FAIL  %-22s %s" % [step, detail])


func _skip(step: String, detail: String) -> void:
	_skipped += 1
	print("SKIP  %-22s %s" % [step, detail])


func _finish() -> void:
	if _backend != null:
		_backend.shutdown()
		print("PASS  %-22s %s" % ["shutdown", "storeStats, steamShutdown"])
	print("")
	print("Steam check: %d passed, %d failed, %d not checkable here" % [_passed, _failed, _skipped])
	quit(1 if _failed > 0 else 0)
