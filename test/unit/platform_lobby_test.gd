extends GdUnitTestSuite

var _events: Array[String] = []


func before_test() -> void:
	_events = []


func _watch(lobby: PlatformLobby) -> void:
	lobby.created.connect(func(success: bool) -> void: _events.append("created:%s" % success))
	lobby.joined.connect(func(success: bool) -> void: _events.append("joined:%s" % success))
	lobby.left.connect(func() -> void: _events.append("left"))


func test_base_lobby_is_unavailable() -> void:
	var lobby: PlatformLobby = PlatformBackend.new().lobby()
	_watch(lobby)
	assert_bool(lobby.is_available()).is_false()
	lobby.create()
	lobby.join("1")
	lobby.leave()
	assert_array(_events).is_equal(["created:false", "joined:false"])
	assert_bool(lobby.is_in_lobby()).is_false()
	assert_bool(lobby.is_owner()).is_false()
	assert_str(lobby.owner_id()).is_equal("")
	assert_int(lobby.member_ids().size()).is_equal(0)
	assert_str(lobby.member_name("x")).is_equal("")
	assert_bool(lobby.set_data("a", "b")).is_false()
	assert_str(lobby.get_data("a")).is_equal("")
	assert_bool(lobby.show_invite_dialog()).is_false()
	assert_object(lobby.create_host_peer()).is_null()
	assert_object(lobby.create_client_peer()).is_null()
	assert_str(lobby.launch_lobby_id()).is_equal("")


func test_launch_argument_is_parsed() -> void:
	var with_id: PackedStringArray = ["--x", "+connect_lobby", "109775240000000001"]
	assert_str(PlatformLobby.parse_launch_lobby_id(with_id)).is_equal("109775240000000001")
	assert_str(PlatformLobby.parse_launch_lobby_id(["+connect_lobby"])).is_equal("")
	assert_str(PlatformLobby.parse_launch_lobby_id(["+connect_lobby", "abc"])).is_equal("")
	assert_str(PlatformLobby.parse_launch_lobby_id(PackedStringArray())).is_equal("")


func test_null_backend_has_a_local_lobby() -> void:
	var backend: NullBackend = NullBackend.new("")
	assert_object(backend.lobby()).is_instanceof(LocalLobby)
	assert_object(backend.lobby()).is_same(backend.lobby())


func test_local_lobby_host_and_guest_connect_over_localhost() -> void:
	var host: LocalLobby = LocalLobby.new()
	var guest: LocalLobby = LocalLobby.new()
	_watch(host)
	_watch(guest)
	assert_bool(host.is_available()).is_true()
	assert_object(host.create_host_peer()).is_null()
	host.create(2)
	guest.join("wrong")
	guest.join(LocalLobby.LOBBY_ID)
	assert_array(_events).is_equal(["created:true", "joined:false", "joined:true"])
	assert_bool(host.is_owner()).is_true()
	assert_bool(guest.is_owner()).is_false()
	assert_str(guest.owner_id()).is_equal(LocalLobby.HOST_ID)
	assert_int(host.member_ids().size()).is_equal(1)
	assert_int(guest.member_ids().size()).is_equal(2)
	assert_str(host.member_name(LocalLobby.HOST_ID)).is_equal("Player 1")
	assert_str(host.member_name(LocalLobby.GUEST_ID)).is_equal("Player 2")
	assert_bool(host.set_data("mode", "coop")).is_true()
	assert_bool(guest.set_data("mode", "x")).is_false()
	assert_str(host.get_data("mode")).is_equal("coop")
	assert_object(guest.create_host_peer()).is_null()
	assert_object(host.create_client_peer()).is_null()

	var host_peer: MultiplayerPeer = null
	for attempt: int in 20:
		host.port = 24600 + attempt * 7
		host_peer = host.create_host_peer()
		if host_peer != null:
			break
	assert_object(host_peer).is_not_null()
	guest.port = host.port
	var guest_peer: MultiplayerPeer = guest.create_client_peer()
	assert_object(guest_peer).is_not_null()
	var connected: bool = false
	for step: int in 200:
		host_peer.poll()
		guest_peer.poll()
		if guest_peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED:
			connected = true
			break
		await get_tree().process_frame
	assert_bool(connected).is_true()
	guest_peer.close()
	host_peer.close()
	guest.leave()
	host.leave()
	host.leave()
	assert_int(_events.count("left")).is_equal(2)
	assert_str(host.lobby_id()).is_equal("")
	assert_int(host.member_ids().size()).is_equal(0)
