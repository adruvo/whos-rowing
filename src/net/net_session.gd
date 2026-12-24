class_name NetSession
extends CrewTalk
## A crew over the network. The host simulates everything and sends snapshots; clients
## send their inputs and a few commands. Works on any MultiplayerPeer, polled by hand, so
## two sessions can talk inside one test process.
##
## A guest whose connection breaks tries to come back by itself and gets its old seat.
## When the captain is gone one of the guests becomes the captain and the others find it
## (CaptainWatch says who and where). Every other end has a reason the player can read
## (NetWire.BYE_REASONS).

signal voyage_received(state: Dictionary)
signal snapshot_received(bytes: PackedByteArray)
signal input_received(slot: int, number: int, input: PlayerInput)
signal command_received(slot: int, command: int, argument: String)
## Guest only: the captain sent the secret letter of this player (SecretLetter).
signal letter_received(bytes: PackedByteArray)
## Guest only: the captain picked another voyage on the crew screen (see plan_bytes).
signal plan_changed
## Host only: a guest got a seat (new, or the old one again) or lost the connection.
signal seat_taken(slot: int)
signal seat_dropped(slot: int)
## Somebody stands still: nothing was heard of them for a while, or they are heard again. The
## connection holds. Host: the slot of a guest. Guest: the one of the captain.
signal seat_quiet(slot: int)
signal seat_heard(slot: int)
## Guest only: the connection broke and the session tries to get it back, or has it back.
signal rejoining
signal rejoined
## This guest is the captain now: role and slot have changed, the others are on their way.
signal helm_taken
## This captain found a better one of the same crew and is a guest from now on.
signal helm_lost
signal closed(reason: String)

const MAX_PLAYERS: int = CrewRoster.MAX_SEATS
const MAX_NAME: int = CrewRoster.MAX_NAME
## A connection that never introduces itself is cut after this time.
const HELLO_MSEC: int = 5000
const RETRY_MSEC: int = 1500

## Round trip of every slot in milliseconds.
var pings: PackedInt32Array = PackedInt32Array()
## Who this player is when the platform does not tell. Random, kept in the save.
var identity: String = ""
## More about the last goodbye: the version of the host.
var close_detail: String = ""
## How long a guest waits for the host to answer before giving up.
var connect_timeout_msec: int = 6000
## How long a guest tries to come back, 0 gives up at once.
var rejoin_msec: int = 40000
## Simulated bad connection, for tests and tools. Null in real games.
var conditions: NetConditions:
	get:
		return _lines.conditions
	set(value):
		_lines.conditions = value
## Guest: the last send_still, empty until one came. The game scene may open after it.
var still_bytes: PackedByteArray = PackedByteArray()
## Guest: the last secret letter, for a game scene that opens after it came.
var letter_bytes: PackedByteArray = PackedByteArray()

var _peer: MultiplayerPeer
var _transport: NetTransport
var _pending_fail: String = ""
var _pending_lost: bool = false
var _join_started: int = 0
var _rejoin_until: int = 0


func _init() -> void:
	_lines.quiet_changed.connect(_on_quiet_changed)
	NetLog.follow(self)


func host(transport: NetTransport, player_name: String, hat: int) -> Error:
	close()
	_peer = transport.host_peer()
	if _peer == null:
		return ERR_CANT_CREATE
	_transport = transport
	_name = player_name
	_hat = hat
	_id = _own_id()
	_crew.open(_id, player_name, hat)
	_watch = transport.captain_watch()
	var token: String = Crypto.new().generate_random_bytes(12).hex_encode()
	_begin_command(1, token, transport.listening_port())
	return OK


func join(transport: NetTransport, player_name: String, hat: int) -> Error:
	close()
	_transport = transport
	_name = player_name
	_hat = hat
	_id = _own_id()
	if _dial() != OK:
		_transport = null
		return ERR_CANT_CONNECT
	_watch = transport.captain_watch()
	_become_guest()
	return OK


## The peer under the session (null when not connected). For checks and tools.
func peer() -> MultiplayerPeer:
	return _peer


## Bytes sent and received so far.
func traffic() -> Vector2i:
	return Vector2i(_lines.bytes_sent, _lines.bytes_received)


func transport_used() -> NetTransport:
	return _transport


func is_active() -> bool:
	return role != Role.NONE


## True for a client that reached the host and got its seat.
func is_joined() -> bool:
	return role == Role.CLIENT and _said_hello and not roster.is_empty()


func is_rejoining() -> bool:
	return role == Role.CLIENT and _rejoin_until > 0


## How many captains this crew has had.
func term() -> int:
	return _watch.will.term if _watch.will != null else 0


## Who has the helm when this guest looks for it: the name of the first in line.
func heir_name() -> String:
	if _watch.can_follow():
		for slot: int in _watch.will.seats.size():
			if _watch.will.is_here(slot) and slot != _watch.will.captain:
				return _watch.will.name_at(slot)
	return ""


## True while the captain is known to be gone and nobody has the helm yet.
func is_captain_gone() -> bool:
	return is_rejoining() and _watch.gone_at > 0


## The captain's game stands still, but somebody is there.
func is_captain_frozen() -> bool:
	var now: int = Time.get_ticks_msec()
	var silence: int = _lines.watch.silence_of(HOST_PEER, now)
	return silence > CaptainWatch.SUSPECT_MSEC and _watch.captain_answers(now)


## How to come back to this crew after a crash, for the save. {} when there is no way.
func way_back() -> Dictionary:
	return _watch.way_back() if roster.size() > 1 else {}


## The voyage starts: from now on seats are kept for whoever drops out. Between voyages
## the seats nobody came back to are cleared.
func set_sailing(sailing: bool) -> void:
	_crew.sailing = sailing
	if role == Role.HOST and not sailing:
		_crew.prune()
		_send_roster()
	else:
		_send_will()


## Throws a guest out. They cannot come back into this crew.
func kick(slot: int) -> void:
	if role != Role.HOST or slot < 0 or slot == my_slot or slot >= _crew.seats.size():
		return
	var guest: int = _crew.seats[slot]["peer"]
	_crew.ban(slot)
	if guest > 0:
		_say_bye(guest, "NET_KICKED")
		_on_guest_gone(guest)


## Changes the own hat and tells the others.
func set_hat(hat: int) -> void:
	_hat = hat
	if role == Role.HOST:
		_crew.seats[my_slot]["hat"] = hat
		_send_roster()
	elif role == Role.CLIENT and _said_hello:
		_send_hello()


## Reads everything that arrived. Call once per frame.
func poll() -> void:
	var now: int = Time.get_ticks_msec()
	if role == Role.CLIENT and _follow(now):
		return
	if _peer == null:
		if is_rejoining():
			_retry(now)
		return
	_peer.poll()
	if role == Role.HOST:
		for lost: int in _lines.take_gone():
			_on_guest_gone(lost)
	elif not _poll_link(now):
		return
	_lines.settle(now)
	_read_packets(now)
	if _pending_fail == "NET_HOST_LEFT" and _may_follow():
		_pending_fail = ""
		_transport = null
		_watch.goodbye(now)
		_lose(now)
	elif not _pending_fail.is_empty():
		_fail(_pending_fail)
	elif _peer != null:
		_step_watch(now)
	if role == Role.HOST:
		var better: NetTransport = _watch.find_better(now, 1 + _lines.watch.count_here(now))
		if better != null:
			_step_down(better, now)


func close() -> void:
	if role == Role.HOST:
		_watch.retire(_crew.heir_key())
	_part()
	_watch.stop()
	_watch = CaptainWatch.new()
	role = Role.NONE
	roster = []
	pings = PackedInt32Array()
	accepting = true
	_transport = null
	_rejoin_until = 0
	_crew.clear()
	_pending_fail = ""
	input_number = 0
	plan_bytes = PackedByteArray()
	still_bytes = PackedByteArray()
	letter_bytes = PackedByteArray()


## Says goodbye to everybody on this connection and ends it.
func _part() -> void:
	if _peer != null:
		if role == Role.HOST:
			for guest: int in _crew.guests():
				_lines.send(guest, NetWire.Message.BYE, NetWire.bye("NET_HOST_LEFT"))
		elif _said_hello:
			_lines.send(HOST_PEER, NetWire.Message.BYE, PackedByteArray())
		_lines.hurry()
		_peer.peer_connected.disconnect(_on_peer_connected)
		_peer.peer_disconnected.disconnect(_on_peer_disconnected)
		NetTransport.see_off(_peer, _crew.guests().size())
	_hang_up()


## This player is the captain of the crew in _crew, on the open _peer.
func _begin_command(new_term: int, token: String, port: int) -> void:
	role = Role.HOST
	my_slot = _crew.captain()
	_rejoin_until = 0
	_lines.use(_peer)
	_lines.watch.lost_msec = LinkWatch.HOST_LOST_MSEC
	_lines.watch.given_up_msec = 0
	_connect_signals()
	roster = _crew.public_list()
	var will: CrewWill = _crew.will(accepting)
	will.term = new_term
	will.token = token
	will.port = port
	_watch.command(will)


func _become_guest() -> void:
	role = Role.CLIENT
	_lines.watch.lost_msec = LinkWatch.GUEST_LOST_MSEC
	_lines.watch.given_up_msec = LinkWatch.HOST_LOST_MSEC


func _may_follow() -> bool:
	return rejoin_msec > 0 and not roster.is_empty() and _watch.can_follow()


## Guest: does what the watch says when the captain is gone. Returns true when this frame is used.
func _follow(now: int) -> bool:
	if not _may_follow():
		return false
	match _watch.look(now, _lines.watch.silence_of(HOST_PEER, now), is_rejoining()):
		CaptainWatch.Verdict.TAKE:
			_take_helm(now)
			return true
		CaptainWatch.Verdict.DIAL:
			_transport = _watch.way
			_start_rejoin(now)
			if _dial() != OK:
				_hang_up()
			return true
	return false


func _take_helm(now: int) -> void:
	_start_rejoin(now)
	_hang_up()
	var opened: MultiplayerPeer = _watch.way.host_peer()
	if opened == null:
		_watch.pass_turn()
		return
	_peer = opened
	_transport = _watch.way
	var will: CrewWill = _watch.will
	_crew.inherit(will, _watch.my_slot, now)
	accepting = will.accepting
	still_bytes = PackedByteArray()
	input_number = 0
	_begin_command(will.term + 1, will.token, will.port)
	helm_taken.emit()
	roster_changed.emit()
	will_changed.emit()


## Captain: there is a better boat of the same crew. Whoever is still here comes along.
func _step_down(way: NetTransport, now: int) -> void:
	_part()
	_watch.stop()
	_crew.clear()
	_transport = way
	_watch = way.captain_watch()
	_become_guest()
	_rejoin_until = now + rejoin_msec
	helm_lost.emit()
	if _dial() != OK:
		_hang_up()


func _own_id() -> String:
	var from_platform: String = _transport.own_identity() if _transport != null else ""
	if not from_platform.is_empty():
		return from_platform
	if identity.is_empty():
		identity = Crypto.new().generate_random_bytes(12).hex_encode()
	return identity


func _connect_signals() -> void:
	_peer.peer_connected.connect(_on_peer_connected)
	_peer.peer_disconnected.connect(_on_peer_disconnected)


## Opens the connection to the host, the first time or again.
func _dial() -> Error:
	_hang_up()
	_peer = _transport.join_peer()
	_join_started = Time.get_ticks_msec()
	if _peer == null:
		return ERR_CANT_CONNECT
	_lines.use(_peer)
	_connect_signals()
	return OK


func _hang_up() -> void:
	if _peer != null:
		_peer.close()
	_peer = null
	_said_hello = false
	_pending_lost = false
	_sent_inputs.clear()
	_lines.use(null)


func _on_peer_connected(peer_id: int) -> void:
	_lines.open(peer_id)
	if role == Role.HOST:
		_lines.cut_later(peer_id, Time.get_ticks_msec() + HELLO_MSEC)


## Inside the poll of the peer, where closing it crashes the engine: poll() reacts afterwards.
func _on_peer_disconnected(peer_id: int) -> void:
	if role == Role.HOST:
		_lines.lose(peer_id)
	else:
		# What the host said last is still read: it may be the goodbye.
		_pending_lost = _pending_lost or peer_id == HOST_PEER


func _on_quiet_changed(peer_id: int, is_now_quiet: bool) -> void:
	var slot: int = _crew.slot_of_peer(peer_id) if role == Role.HOST else captain_slot()
	if slot >= 0:
		(seat_quiet if is_now_quiet else seat_heard).emit(slot)


## Host: a guest lost the connection, left or was thrown out.
func _on_guest_gone(peer_id: int) -> void:
	_lines.watch.forget(peer_id)
	var slot: int = _crew.drop(peer_id, Time.get_ticks_msec())
	if slot < 0:
		return
	_send_roster()
	seat_dropped.emit(slot)


## Guest: looks after the connection itself. Returns false when there is nothing to read.
func _poll_link(now: int) -> bool:
	var status: MultiplayerPeer.ConnectionStatus = _peer.get_connection_status()
	var too_long: bool = now - _join_started > connect_timeout_msec
	var stuck: bool = status == MultiplayerPeer.CONNECTION_CONNECTING and too_long
	if stuck or (status == MultiplayerPeer.CONNECTION_DISCONNECTED and not _pending_lost):
		_lose(now)
		return false
	if status == MultiplayerPeer.CONNECTION_CONNECTED and not _said_hello:
		_said_hello = true
		_lines.open(HOST_PEER)
		_lines.watch.start(HOST_PEER, now)
		_send_hello()
	return true


## Guest: the connection is gone without a goodbye.
func _lose(now: int) -> void:
	var had_seat: bool = not roster.is_empty()
	_hang_up()
	if not had_seat or rejoin_msec <= 0:
		_fail("NET_LOST")
		return
	_start_rejoin(now)


func _start_rejoin(now: int) -> void:
	if _rejoin_until == 0:
		_rejoin_until = now + rejoin_msec
		_join_started = now - RETRY_MSEC
		rejoining.emit()


func _retry(now: int) -> void:
	if now >= _rejoin_until:
		_fail("NET_LOST")
	elif _transport != null and now - _join_started >= RETRY_MSEC and _dial() != OK:
		_hang_up()


func _fail(reason: String) -> void:
	_hang_up()
	close()
	closed.emit(reason)


func _read_packets(now: int) -> void:
	for packet: Dictionary in _lines.read():
		var from: int = packet["from"]
		var bytes: PackedByteArray = packet["bytes"]
		# One of the packets before may have ended this connection.
		if _lines.is_open(from):
			_handle(from, bytes, now)
	if _pending_lost and _pending_fail.is_empty() and _peer != null:
		_lose(now)


## Pings, silent connections and connections that are to be cut.
func _step_watch(now: int) -> void:
	for lost: int in _lines.step(now):
		if role == Role.CLIENT:
			_lose(now)
			return
		_lines.cut(lost)
		_on_guest_gone(lost)
	if not _lines.watch.is_ping_due(now):
		return
	if role == Role.CLIENT:
		_lines.send(HOST_PEER, NetWire.Message.PING, NetWire.ping(now, PackedInt32Array()))
		return
	pings = _crew.pings(_lines.watch)
	_send_all(NetWire.Message.PING, NetWire.ping(now, pings))


func _handle(from: int, bytes: PackedByteArray, now: int) -> void:
	var type: int = bytes[0]
	var body: PackedByteArray = bytes.slice(1)
	_lines.watch.hear(from, now)
	if type == NetWire.Message.PING and body.size() >= 4:
		if role == Role.CLIENT:
			pings = NetWire.read_pings(body)
		_lines.send(from, NetWire.Message.PONG, body.slice(0, 4))
	elif type == NetWire.Message.PONG and body.size() >= 4:
		_lines.watch.pong(from, (now & 0xFFFFFFFF) - body.decode_u32(0))
	elif role == Role.HOST:
		_handle_as_host(from, type, body)
	elif from == HOST_PEER:
		_handle_as_client(type, body)


func _handle_as_host(from: int, type: int, body: PackedByteArray) -> void:
	if type == NetWire.Message.HELLO:
		_welcome(from, NetWire.read_hello(body))
		return
	var slot: int = _crew.slot_of_peer(from)
	if slot < 0 or slot == my_slot:
		return
	match type:
		NetWire.Message.INPUT:
			_read_inputs(slot, body)
		NetWire.Message.COMMAND:
			if body.size() >= 1:
				command_received.emit(slot, body[0], body.slice(1).get_string_from_utf8())
		NetWire.Message.CALL, NetWire.Message.VOICE:
			_pass_on(slot, type, body)
		NetWire.Message.BYE:
			_lines.cut_later(from, Time.get_ticks_msec() + BYE_MSEC)
			_on_guest_gone(from)


## Somebody introduces themselves: a seat or a goodbye with the reason.
func _welcome(from: int, hello: Dictionary) -> void:
	if hello.is_empty():
		return
	if hello["protocol"] != NetWire.PROTOCOL:
		_say_bye(from, "NET_VERSION", version)
		return
	var id: String = _transport.identity_of(_peer, from)
	if id.is_empty():
		id = hello["id"]
	var reason: String = _crew.objection(id, accepting, _transport.is_welcome(id))
	if not reason.is_empty():
		_say_bye(from, reason)
		return
	var old_peer: int = _crew.peer_of_id(id)
	var player_name: String = hello["name"]
	var hat: int = hello["hat"]
	var slot: int = _crew.claim(from, id, player_name, hat, Time.get_ticks_msec())
	if slot < 0:
		_say_bye(from, "NET_FULL")
		return
	_crew.seats[slot]["at"] = _transport.address_of(_peer, from)
	_lines.keep(from)
	if old_peer > 0 and old_peer != from:
		# The old connection of the same player is dead, only nobody noticed yet.
		_lines.cut(old_peer)
	if old_peer != from:
		_lines.watch.start(from, Time.get_ticks_msec())
	_send_roster()
	if not plan_bytes.is_empty():
		_lines.send(from, NetWire.Message.PLAN, plan_bytes)
	if old_peer != from:
		seat_taken.emit(slot)


## The number of the newest input, then the last few inputs, oldest first.
func _read_inputs(slot: int, body: PackedByteArray) -> void:
	var inputs: Array[PlayerInput] = NetWire.read_inputs(body)
	for index: int in inputs.size():
		input_received.emit(slot, body.decode_u32(0) - inputs.size() + 1 + index, inputs[index])


func _handle_as_client(type: int, body: PackedByteArray) -> void:
	match type:
		NetWire.Message.ROSTER:
			_read_roster(CrewRoster.read_list(body))
		NetWire.Message.VOYAGE:
			var state: Dictionary = VoyageState.read(body)
			if not state.is_empty():
				voyage_received.emit(state)
		NetWire.Message.SNAPSHOT, NetWire.Message.STILL:
			still_bytes = body if type == NetWire.Message.STILL else still_bytes
			snapshot_received.emit(body)
		NetWire.Message.LETTER:
			letter_bytes = body
			letter_received.emit(body)
		NetWire.Message.PLAN:
			plan_bytes = body
			plan_changed.emit()
		NetWire.Message.WILL:
			var will: CrewWill = CrewWill.read(body)
			if will != null:
				_watch.learn(will, CrewRoster.key_of(_id))
				will_changed.emit()
		NetWire.Message.CALL, NetWire.Message.VOICE:
			_deliver(type, body)
		NetWire.Message.BYE:
			var goodbye: PackedStringArray = NetWire.read_bye(body)
			_pending_fail = goodbye[0]
			close_detail = goodbye[1]


func _read_roster(list: Array[Dictionary]) -> void:
	var seat: int = CrewRoster.seat_in(list, _peer.get_unique_id())
	if seat < 0:
		return
	my_slot = seat
	roster = list
	var was_away: bool = is_rejoining()
	_rejoin_until = 0
	roster_changed.emit()
	if was_away:
		rejoined.emit()
