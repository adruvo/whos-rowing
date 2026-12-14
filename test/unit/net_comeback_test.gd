extends GdUnitTestSuite
## NetSession when things go wrong: dropped guests, late guests, unwanted guests and other
## versions. Real ENet on localhost, three sessions in one process.

static var _next_port: int = 24850

var _host: NetSession
var _guest: NetSession
var _other: NetSession
var _transport: EnetTransport
var _log: Array[String] = []


func before_test() -> void:
	_next_port += 1
	_transport = EnetTransport.new("127.0.0.1", _next_port)
	_host = NetSession.new()
	_guest = NetSession.new()
	_other = NetSession.new()
	_guest.rejoin_msec = 12000
	_log = []
	_host.seat_taken.connect(func(slot: int) -> void: _log.append("taken %d" % slot))
	_host.seat_dropped.connect(func(slot: int) -> void: _log.append("dropped %d" % slot))
	_guest.rejoining.connect(func() -> void: _log.append("rejoining"))
	_guest.rejoined.connect(func() -> void: _log.append("rejoined"))
	_guest.closed.connect(func(reason: String) -> void: _log.append("closed " + reason))
	_other.closed.connect(func(reason: String) -> void: _log.append("other closed " + reason))


func after_test() -> void:
	_host.close()
	_guest.close()
	_other.close()


func _until(condition: Callable, frames: int = 900) -> bool:
	for frame: int in frames:
		_host.poll()
		_guest.poll()
		_other.poll()
		await get_tree().process_frame
		var done: bool = condition.call()
		if done:
			return true
	return false


func _crew() -> void:
	assert_int(_host.host(_transport, "Host", 0)).is_equal(OK)
	assert_int(_guest.join(_transport, "Ann", 1)).is_equal(OK)
	assert_bool(await _until(func() -> bool: return _guest.is_joined())).is_true()


## Cuts the line without a goodbye, like a pulled cable or a killed process.
func _cut(session: NetSession) -> void:
	session.peer().close()


func test_a_dropped_guest_gets_the_same_seat_back() -> void:
	await _crew()
	_other.join(_transport, "Bob", 2)
	assert_bool(await _until(func() -> bool: return _other.is_joined())).is_true()
	assert_int(_other.my_slot).is_equal(2)
	_host.set_sailing(true)
	_log.clear()
	_cut(_guest)
	assert_bool(await _until(func() -> bool: return _log.has("rejoined"))).is_true()
	assert_int(_guest.my_slot).is_equal(1)
	assert_bool(_guest.is_rejoining()).is_false()
	assert_int(_host.player_count()).is_equal(3)
	assert_bool(_host.is_away(1)).is_false()
	assert_bool(_log.has("rejoining")).is_true()
	assert_bool(_log.has("taken 1")).is_true()
	assert_bool(_log.has("closed NET_LOST")).is_false()
	# What the host sends reaches the new connection.
	var states: Array[Dictionary] = []
	_guest.voyage_received.connect(func(state: Dictionary) -> void: states.append(state))
	_host.send_voyage({"coins": 3}, 1)
	assert_bool(await _until(func() -> bool: return not states.is_empty())).is_true()


func test_a_guest_gives_up_when_the_host_never_answers_again() -> void:
	await _crew()
	_guest.rejoin_msec = 400
	_guest.connect_timeout_msec = 200
	_cut(_host)
	_cut(_guest)
	assert_bool(await _until(func() -> bool: return _log.has("closed NET_LOST"))).is_true()
	assert_bool(_guest.is_active()).is_false()


func test_a_restarted_guest_is_known_by_its_identity() -> void:
	_guest.identity = "ann-from-the-save"
	await _crew()
	_host.set_sailing(true)
	_cut(_guest)
	_guest.close()
	# A new process of the same player, with the same save.
	_other.identity = "ann-from-the-save"
	_other.join(_transport, "Ann", 1)
	assert_bool(await _until(func() -> bool: return _other.is_joined())).is_true()
	assert_int(_other.my_slot).is_equal(1)
	assert_int(_host.player_count()).is_equal(2)


func test_friends_may_join_while_the_crew_is_sailing() -> void:
	await _crew()
	_host.set_sailing(true)
	_log.clear()
	_other.join(_transport, "Late", 4)
	assert_bool(await _until(func() -> bool: return _other.is_joined())).is_true()
	assert_int(_other.my_slot).is_equal(2)
	assert_array(_log).contains(["taken 2"])


func test_a_shut_door_still_opens_for_the_crew() -> void:
	await _crew()
	_host.set_sailing(true)
	_host.accepting = false
	_cut(_guest)
	_other.join(_transport, "Stranger", 0)
	assert_bool(await _until(func() -> bool: return _log.has("rejoined"))).is_true()
	await _until(func() -> bool: return _log.has("other closed NET_NOT_ACCEPTING"))
	assert_array(_log).contains(["other closed NET_NOT_ACCEPTING"])
	assert_int(_host.player_count()).is_equal(2)


func test_a_kicked_guest_is_told_and_stays_out() -> void:
	_guest.identity = "troublemaker"
	await _crew()
	_host.set_sailing(true)
	_host.kick(0)
	_host.kick(1)
	assert_bool(await _until(func() -> bool: return _log.has("closed NET_KICKED"))).is_true()
	assert_bool(_host.is_away(1)).is_true()
	assert_array(_log).contains(["dropped 1"])
	_other.identity = "troublemaker"
	_other.join(_transport, "Again", 0)
	assert_bool(await _until(func() -> bool: return _log.has("other closed NET_KICKED"))).is_true()
	assert_bool(_host.is_away(1)).is_true()


func test_another_version_is_named_in_the_goodbye() -> void:
	_host.version = "9.9.9"
	_host.host(_transport, "Host", 0)
	# A guest that speaks the protocol of another version.
	var peer: ENetMultiplayerPeer = _transport.join_peer()
	var told: Array[PackedStringArray] = []
	var said: Array[bool] = [false]
	var old_hello: PackedByteArray = PackedByteArray([NetWire.Message.HELLO, 87, 82, 1, 0])
	await _until(
		func() -> bool:
			peer.poll()
			var status: MultiplayerPeer.ConnectionStatus = peer.get_connection_status()
			if status == MultiplayerPeer.CONNECTION_CONNECTED and not said[0]:
				said[0] = true
				peer.set_target_peer(1)
				peer.put_packet(old_hello)
			while peer.get_available_packet_count() > 0:
				var bytes: PackedByteArray = peer.get_packet()
				if bytes[0] == NetWire.Message.BYE:
					told.append(NetWire.read_bye(bytes.slice(1)))
			return not told.is_empty()
	)
	peer.close()
	assert_int(told.size()).is_equal(1)
	assert_array(Array(told[0])).is_equal(["NET_VERSION", "9.9.9"])
	assert_int(_host.player_count()).is_equal(1)


func test_the_guest_shows_both_versions() -> void:
	_guest.version = "0.2.0"
	_guest.close_detail = "0.3.0"
	var text: String = LobbyScreen.reason_text("NET_VERSION", _guest)
	assert_str(text).contains("0.2.0")
	assert_str(text).contains("0.3.0")
	assert_str(LobbyScreen.reason_text("NET_LOST", _guest)).is_equal("NET_LOST")


func test_calls_and_voice_reach_everybody_else() -> void:
	await _crew()
	_other.join(_transport, "Bob", 2)
	await _until(func() -> bool: return _other.is_joined())
	var heard: Array[String] = []
	_host.call_received.connect(
		func(slot: int, call: int, _at: Vector2) -> void: heard.append("host %d %d" % [slot, call])
	)
	_other.call_received.connect(
		func(slot: int, call: int, at: Vector2) -> void:
			heard.append("other %d %d %s" % [slot, call, at.is_finite()])
	)
	_guest.call_received.connect(func(_s: int, _c: int, _a: Vector2) -> void: heard.append("echo"))
	_other.voice_received.connect(
		func(slot: int, data: PackedByteArray) -> void:
			heard.append("voice %d %d" % [slot, data.size()])
	)
	_guest.send_call(CallDefs.Call.LEFT, Vector2(1.0, 2.0))
	_guest.send_voice(PackedByteArray([1, 2, 3]))
	_guest.send_voice(PackedByteArray())
	await _until(func() -> bool: return heard.size() >= 3)
	await _until(func() -> bool: return false, 10)
	assert_array(heard).contains_exactly_in_any_order(["host 1 0", "other 1 0 true", "voice 1 3"])
	# Nobody can flood the crew with calls.
	heard.clear()
	for spam: int in 20:
		_guest.send_call(CallDefs.Call.NICE)
	await _until(func() -> bool: return false, 10)
	assert_int(heard.size()).is_less(5)


func test_the_connection_quality_is_known() -> void:
	await _crew()
	assert_bool(await _until(func() -> bool: return _guest.pings.size() == 2)).is_true()
	assert_int(_host.pings.size()).is_equal(2)
	assert_int(_guest.pings[0]).is_equal(0)


func test_two_rowers_of_the_same_name_can_be_told_apart() -> void:
	var roster: CrewRoster = CrewRoster.new()
	roster.open("a", "Player", 0)
	assert_int(roster.claim(2, "b", "Player", 0, 0)).is_equal(1)
	assert_int(roster.claim(3, "c", "Player", 0, 0)).is_equal(2)
	assert_str(str(roster.seats[1]["name"])).is_equal("Player 2")
	assert_str(str(roster.seats[2]["name"])).is_equal("Player 3")
	# Coming back keeps the name.
	assert_int(roster.claim(9, "b", "Player", 0, 0)).is_equal(1)
	assert_str(str(roster.seats[1]["name"])).is_equal("Player 2")
