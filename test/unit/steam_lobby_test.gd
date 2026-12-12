extends GdUnitTestSuite

var _steam: FakeSteam
var _peers: Array[FakeSteamPeer] = []
var _peer_error: Error = OK
var _events: Array[String] = []


func before_test() -> void:
	_steam = FakeSteam.new()
	_peers = []
	_peer_error = OK
	_events = []


func _make_peer() -> Object:
	var peer: FakeSteamPeer = FakeSteamPeer.new()
	peer.error = _peer_error
	_peers.append(peer)
	return peer


func _lobby() -> SteamLobby:
	var lobby: SteamLobby = SteamLobby.new(_steam, _make_peer)
	lobby.created.connect(func(success: bool) -> void: _events.append("created:%s" % success))
	lobby.joined.connect(func(success: bool) -> void: _events.append("joined:%s" % success))
	lobby.left.connect(func() -> void: _events.append("left"))
	lobby.members_changed.connect(func() -> void: _events.append("members"))
	lobby.invite_accepted.connect(func(id: String) -> void: _events.append("invite:" + id))
	return lobby


func test_create_private_lobby_and_host() -> void:
	var lobby: SteamLobby = _lobby()
	assert_bool(lobby.is_available()).is_true()
	assert_bool(lobby.is_in_lobby()).is_false()
	lobby.create(2)
	assert_array(_events).is_empty()
	_steam.run_callbacks()
	assert_bool(_steam.calls.has("createLobby:0:2")).is_true()
	# lobby_joined for the creator must not count as a second join.
	assert_array(_events).is_equal(["created:true", "members"])
	assert_str(lobby.lobby_id()).is_equal(str(FakeSteam.NEW_LOBBY_ID))
	assert_bool(lobby.is_owner()).is_true()
	assert_str(lobby.owner_id()).is_equal(str(FakeSteam.STEAM_ID))
	assert_array(Array(lobby.member_ids())).is_equal([str(FakeSteam.STEAM_ID)])
	assert_str(lobby.member_name(str(FakeSteam.STEAM_ID))).is_equal("Fake Player")
	assert_bool(lobby.set_data("mode", "coop")).is_true()
	assert_str(lobby.get_data("mode")).is_equal("coop")
	var peer: MultiplayerPeer = lobby.create_host_peer()
	assert_object(peer).is_not_null()
	assert_int(_peers[0].hosted_lobby).is_equal(FakeSteam.NEW_LOBBY_ID)
	assert_object(lobby.create_client_peer()).is_null()


func test_visibility_maps_to_steam_lobby_types() -> void:
	var lobby: SteamLobby = _lobby()
	lobby.create(4, PlatformLobby.Visibility.FRIENDS)
	lobby.create(4, PlatformLobby.Visibility.PUBLIC)
	assert_bool(_steam.calls.has("createLobby:1:4")).is_true()
	# The second create while the first is pending fails at once.
	assert_array(_events).is_equal(["created:false"])


func test_create_failure() -> void:
	_steam.lobby_create_result = 16
	var lobby: SteamLobby = _lobby()
	lobby.create(2)
	_steam.run_callbacks()
	assert_array(_events).is_equal(["created:false"])
	assert_bool(lobby.is_in_lobby()).is_false()
	assert_object(lobby.create_host_peer()).is_null()
	assert_bool(lobby.set_data("a", "b")).is_false()
	assert_str(lobby.get_data("a")).is_equal("")
	assert_str(lobby.owner_id()).is_equal("")
	assert_int(lobby.member_ids().size()).is_equal(0)


func test_invite_then_join_as_client() -> void:
	var lobby: SteamLobby = _lobby()
	_steam.join_requested.emit(555, FakeSteam.FRIEND_ID)
	assert_array(_events).is_equal(["invite:555"])
	lobby.join("555")
	_steam.run_callbacks()
	assert_array(_events).is_equal(["invite:555", "joined:true", "members"])
	assert_bool(lobby.is_owner()).is_false()
	assert_int(lobby.member_ids().size()).is_equal(2)
	assert_object(lobby.create_host_peer()).is_null()
	assert_object(lobby.create_client_peer()).is_not_null()
	assert_int(_peers[0].connected_lobby).is_equal(555)
	_steam.lobby_chat_update.emit(555, FakeSteam.FRIEND_ID, FakeSteam.FRIEND_ID, 2)
	_steam.lobby_chat_update.emit(999, 1, 1, 2)
	assert_int(_events.count("members")).is_equal(2)


func test_join_failures() -> void:
	var lobby: SteamLobby = _lobby()
	lobby.join("not a number")
	_steam.lobby_enter_response = 4
	lobby.join("555")
	_steam.run_callbacks()
	assert_array(_events).is_equal(["joined:false", "joined:false"])
	assert_bool(lobby.is_in_lobby()).is_false()


func test_leave_and_kick() -> void:
	var lobby: SteamLobby = _lobby()
	lobby.leave()
	lobby.create(2)
	_steam.run_callbacks()
	lobby.leave()
	assert_array(_steam.left_lobbies).is_equal([FakeSteam.NEW_LOBBY_ID])
	assert_str(lobby.lobby_id()).is_equal("")
	lobby.join("555")
	_steam.run_callbacks()
	_steam.lobby_kicked.emit(555, FakeSteam.FRIEND_ID, 1)
	assert_int(_events.count("left")).is_equal(2)
	assert_bool(lobby.is_in_lobby()).is_false()


func test_invite_dialog_needs_lobby_and_overlay() -> void:
	var lobby: SteamLobby = _lobby()
	assert_bool(lobby.show_invite_dialog()).is_false()
	lobby.create(2)
	_steam.run_callbacks()
	assert_bool(lobby.show_invite_dialog()).is_false()
	_steam.overlay_enabled = true
	assert_bool(lobby.show_invite_dialog()).is_true()
	assert_bool(_steam.calls.has("overlayInvite:%d" % FakeSteam.NEW_LOBBY_ID)).is_true()


func test_peer_that_cannot_start_gives_null() -> void:
	_peer_error = ERR_CANT_CREATE
	var lobby: SteamLobby = _lobby()
	lobby.create(2)
	_steam.run_callbacks()
	assert_object(lobby.create_host_peer()).is_null()
	var no_factory: SteamLobby = SteamLobby.new(_steam, func() -> Object: return null)
	no_factory.create(2)
	_steam.run_callbacks()
	assert_object(no_factory.create_host_peer()).is_null()


func test_without_steam_everything_fails_softly() -> void:
	var lobby: SteamLobby = SteamLobby.new(null)
	lobby.created.connect(func(success: bool) -> void: _events.append("created:%s" % success))
	lobby.joined.connect(func(success: bool) -> void: _events.append("joined:%s" % success))
	assert_bool(lobby.is_available()).is_false()
	lobby.create(2)
	lobby.join("5")
	lobby.leave()
	assert_array(_events).is_equal(["created:false", "joined:false"])
	assert_str(lobby.member_name("5")).is_equal("")
