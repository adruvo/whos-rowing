extends GdUnitTestSuite
## NetSession when things go wrong: dropped guests, late guests, unwanted guests and other
## versions. Real ENet on localhost, three sessions in one process.

static var _next_port: int = 0

var _host: NetSession
var _guest: NetSession
var _other: NetSession
var _transport: EnetTransport
var _log: Array[String] = []


func before_test() -> void:
	_next_port = EnetTransport.free_port()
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


## Polls only some of the crew for real seconds: the machines of the others stand still.
func _only(awake: Array[NetSession], seconds: float) -> void:
	var until: int = Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < until:
		for session: NetSession in awake:
			session.poll()
		await get_tree().process_frame


## A crew of three on the river that writes down every trouble with a line.
func _crew_of_three() -> void:
	await _crew()
	_other.join(_transport, "Bob", 2)
	assert_bool(await _until(func() -> bool: return _other.is_joined())).is_true()
	_host.set_sailing(true)
	_host.seat_quiet.connect(func(slot: int) -> void: _log.append("quiet %d" % slot))
	_host.seat_heard.connect(func(slot: int) -> void: _log.append("heard %d" % slot))
	_guest.seat_quiet.connect(func(slot: int) -> void: _log.append("captain quiet %d" % slot))
	_guest.seat_heard.connect(func(slot: int) -> void: _log.append("captain heard %d" % slot))
	_other.rejoining.connect(func() -> void: _log.append("other rejoining"))
	await _until(func() -> bool: return false, 20)
	_log.clear()


## ENet gave up after 5 s and the watch after 7: one long frame of the captain in the boatyard
## threw everybody out.
func test_a_captain_who_stands_still_loses_nobody() -> void:
	await _crew_of_three()
	await _only([_guest, _other], 7.5)
	assert_array(_log).is_equal(["captain quiet 0"])
	assert_bool(await _until(func() -> bool: return _log.has("captain heard 0"))).is_true()
	await _until(func() -> bool: return false, 60)
	assert_array(_log).is_equal(["captain quiet 0", "captain heard 0"])
	assert_int(_host.player_count()).is_equal(3)


func test_guests_who_stand_still_are_only_quiet() -> void:
	await _crew_of_three()
	await _only([_host], 7.5)
	assert_array(_log).contains_exactly_in_any_order(["quiet 1", "quiet 2"])
	# What was sent meanwhile arrives, in order.
	var coins: Array[int] = []
	_guest.voyage_received.connect(
		func(state: Dictionary) -> void: coins.append(VoyageState.number(state, "coins"))
	)
	for number: int in 3:
		_host.send_voyage({"coins": number + 1})
	assert_bool(await _until(func() -> bool: return coins.size() == 3)).is_true()
	assert_array(coins).is_equal([1, 2, 3])
	await _until(func() -> bool: return _log.size() == 4)
	assert_array(_log).contains_exactly_in_any_order(["quiet 1", "quiet 2", "heard 1", "heard 2"])


## Two are lost in the same poll: the news about the first one was sent to the second.
func test_nothing_is_sent_to_guests_that_are_gone() -> void:
	await _crew_of_three()
	_guest.rejoin_msec = 0
	_other.rejoin_msec = 0
	_cut(_guest)
	_cut(_other)
	await _only([_guest, _other], 0.1)
	var sent: Array[int] = []
	_host.seat_dropped.connect(func(_slot: int) -> void: sent.append(_host.traffic().x))
	var before: int = _host.traffic().x
	assert_bool(await _until(func() -> bool: return sent.size() == 2)).is_true()
	assert_int(sent[1]).is_equal(before)
	_host.send_snapshot(PackedByteArray([1, 2, 3]))
	_host.send_voyage({"coins": 1})
	assert_int(_host.traffic().x).is_equal(before)


## A captain who stands still for longer than a guest waits: the guest dials again and again and
## is in as soon as the captain is back, once.
func test_a_guest_that_dialed_a_sleeping_captain_sits_down_once() -> void:
	await _crew_of_three()
	_guest.connect_timeout_msec = 700
	_cut(_guest)
	await _only([_guest, _other], 4.0)
	assert_bool(_guest.is_rejoining()).is_true()
	assert_bool(await _until(func() -> bool: return _log.has("rejoined"))).is_true()
	await _until(func() -> bool: return false, 60)
	assert_int(_log.count("rejoined")).is_equal(1)
	assert_int(_log.count("taken 1")).is_equal(1)
	assert_int(_host.player_count()).is_equal(3)
	assert_int(_guest.my_slot).is_equal(1)


func test_the_lines_of_a_crew_know_who_is_there() -> void:
	var lines: CrewLines = CrewLines.new()
	lines.use(OfflineMultiplayerPeer.new())
	var told: Array[String] = []
	lines.quiet_changed.connect(
		func(peer: int, is_quiet: bool) -> void: told.append("%d %s" % [peer, is_quiet])
	)
	lines.watch.lost_msec = LinkWatch.GUEST_LOST_MSEC
	for peer: int in [5, 6]:
		lines.open(peer)
		lines.watch.start(peer, 0)
	lines.cut_later(6, 5000)
	var lost: Array[int] = []
	for now: int in range(0, 13000, 500):
		if now < 9000:
			lines.watch.hear(5, now if now < 1000 or now > 6000 else 1000)
		lost.append_array(Array(lines.step(now)))
	assert_array(told).is_equal(["6 true", "5 true", "5 false", "5 true"])
	assert_bool(lines.is_open(6)).is_false()
	assert_array(lost).is_empty()
	lines.lose(5)
	assert_bool(lines.is_open(5)).is_false()
	assert_array(Array(lines.take_gone())).is_equal([5])
	assert_array(Array(lines.take_gone())).is_empty()
	assert_bool(lines.is_quiet(5)).is_false()
	assert_array(lines.read()).is_empty()


func test_a_roster_from_before_a_comeback_is_no_seat() -> void:
	var crew: CrewRoster = CrewRoster.new()
	crew.open("h", "H", 0)
	crew.claim(10, "a", "A", 0, 0)
	assert_int(crew.peer_of_id("a")).is_equal(10)
	assert_int(crew.peer_of_id("h")).is_equal(0)
	assert_int(crew.peer_of_id("nobody")).is_equal(0)
	assert_int(CrewRoster.seat_in(crew.public_list(), 10)).is_equal(1)
	assert_int(CrewRoster.seat_in(crew.public_list(), 11)).is_equal(-1)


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
