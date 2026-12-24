extends GdUnitTestSuite
## The captain of a Steam crew is gone. Several Steam players in one process (FakeSteamRoom):
## what the platform would do is played, the lobby code, the session and the lines are real.

static var _next_port: int = 0

var _room: FakeSteamRoom
var _steam: Array[FakeSteamRoom.Seat] = []
var _lobbies: Array[SteamLobby] = []
var _crew: Array[NetSession] = []


func before_test() -> void:
	_next_port = EnetTransport.free_port()
	_room = FakeSteamRoom.new(_next_port)
	_steam = []
	_lobbies = []
	_crew = []


func after_test() -> void:
	for session: NetSession in _crew:
		if session != null:
			session.close()


func _until(check: Callable, seconds: float = 12.0) -> bool:
	var until: int = Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < until:
		for number: int in _crew.size():
			if _crew[number] != null:
				_steam[number].run_callbacks()
				_crew[number].poll()
		await get_tree().process_frame
		var done: bool = check.call()
		if done:
			return true
	return false


func _sail(players: int) -> void:
	for number: int in players:
		var steam: FakeSteamRoom.Seat = _room.seat(number)
		var lobby: SteamLobby = SteamLobby.new(steam, steam.make_line)
		var session: NetSession = NetSession.new()
		_steam.append(steam)
		_lobbies.append(lobby)
		_crew.append(session)
		if number == 0:
			lobby.create(4, PlatformLobby.Visibility.FRIENDS)
		else:
			lobby.join(str(FakeSteam.NEW_LOBBY_ID))
		assert_bool(await _until(func() -> bool: return lobby.is_in_lobby())).is_true()
		var transport: LobbyTransport = LobbyTransport.new(lobby)
		var player: String = "P%d" % number
		if number == 0:
			assert_int(session.host(transport, player, 0)).is_equal(OK)
			continue
		assert_int(session.join(transport, player, 0)).is_equal(OK)
		assert_bool(await _until(func() -> bool: return session.is_joined())).is_true()
	_crew[0].set_sailing(true)
	await _until(func() -> bool: return false, 0.3)


func _is_one_crew(captain: int, guests: PackedInt32Array) -> bool:
	if not _crew[captain].is_host():
		return false
	for guest: int in guests:
		var session: NetSession = _crew[guest]
		if not session.is_joined() or session.is_rejoining():
			return false
		if _crew[captain].is_away(session.my_slot):
			return false
	return true


func test_a_captain_who_leaves_names_the_next_owner() -> void:
	await _sail(3)
	var steam: FakeSteamRoom.Seat = _steam[0]
	_crew[0].close()
	assert_int(_room.owner).is_equal(steam.id + 1)
	_lobbies[0].leave()
	_crew[0] = null
	assert_bool(await _until(func() -> bool: return _is_one_crew(1, [2]))).is_true()
	assert_int(_crew[1].term()).is_equal(2)
	assert_int(_crew[2].my_slot).is_equal(2)
	assert_bool(_lobbies[1].is_owner()).is_true()


## Steam picks the owner itself after a crash, and it need not be the first guest.
func test_after_a_crash_the_owner_steam_names_has_the_helm() -> void:
	await _sail(4)
	_crew[0].peer().close()
	_crew[0] = null
	# Until Steam has noticed, nobody takes the helm.
	await _until(func() -> bool: return false, 2.0)
	assert_bool(_crew[1].is_host() or _crew[2].is_host() or _crew[3].is_host()).is_false()
	_room.go(_steam[0].id)
	assert_int(_room.owner).is_equal(_steam[3].id)
	assert_bool(await _until(func() -> bool: return _is_one_crew(3, [1, 2]))).is_true()
	assert_int(_crew[1].my_slot).is_equal(1)
	assert_int(_crew[2].my_slot).is_equal(2)


func test_the_new_captain_leaves_too_and_the_old_one_comes_back() -> void:
	await _sail(3)
	_crew[0].close()
	_lobbies[0].leave()
	_crew[0] = null
	assert_bool(await _until(func() -> bool: return _is_one_crew(1, [2]))).is_true()
	# Back through the way the save keeps: the id of the lobby.
	var way: Dictionary = _crew[2].way_back()
	assert_str(str(way["kind"])).is_equal("lobby")
	_crew[0] = NetSession.new()
	_lobbies[0].join(str(way["id"]))
	assert_bool(await _until(func() -> bool: return _lobbies[0].is_in_lobby())).is_true()
	_crew[0].join(LobbyTransport.new(_lobbies[0]), "P0", 0)
	assert_bool(await _until(func() -> bool: return _is_one_crew(1, [0, 2]))).is_true()
	assert_int(_crew[0].my_slot).is_equal(0)
	_crew[1].close()
	_lobbies[1].leave()
	_crew[1] = null
	assert_bool(await _until(func() -> bool: return _is_one_crew(0, [2]))).is_true()
	assert_int(_crew[0].term()).is_equal(3)


## Steam lost the captain for a while and named another owner, but all guests are still with it.
func test_a_captain_with_guests_stays_captain() -> void:
	await _sail(2)
	_room.owner = _steam[1].id
	await _until(func() -> bool: return false, 2.0)
	assert_bool(_is_one_crew(0, [1])).is_true()


## The watch alone: a silence is no proof while the captain owns the lobby, a new owner is.
func test_only_the_platform_says_who_is_captain() -> void:
	await _sail(2)
	var watch: LobbyWatch = LobbyWatch.new(_lobbies[1])
	var now: int = 10000
	assert_int(watch.look(now, 0, false)).is_equal(CaptainWatch.Verdict.WAIT)
	assert_int(watch.look(now, 20000, true)).is_equal(CaptainWatch.Verdict.WAIT)
	_room.owner = _steam[1].id
	assert_int(watch.look(now, 0, false)).is_equal(CaptainWatch.Verdict.WAIT)
	assert_int(watch.look(now, 2000, false)).is_equal(CaptainWatch.Verdict.TAKE)
	assert_str(str(watch.way_back()["id"])).is_equal(str(FakeSteam.NEW_LOBBY_ID))
