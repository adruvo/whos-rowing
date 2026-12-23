class_name NetSession
extends RefCounted
## A crew over the network. The host simulates everything and sends snapshots; clients
## send their inputs and a few commands. Works on any MultiplayerPeer, polled by hand, so
## two sessions can talk inside one test process.
##
## A guest whose connection breaks tries to come back by itself and gets its old seat.
## Every other end has a reason the player can read (NetWire.BYE_REASONS).

signal roster_changed
signal voyage_received(state: Dictionary)
signal snapshot_received(bytes: PackedByteArray)
signal input_received(slot: int, number: int, input: PlayerInput)
signal command_received(slot: int, command: int, argument: String)
## Somebody else called something. point is INF when it points nowhere.
signal call_received(slot: int, call: int, point: Vector2)
signal voice_received(slot: int, data: PackedByteArray)
## Guest only: the captain picked another voyage on the crew screen (see plan_bytes).
signal plan_changed
## Host only: a guest got a seat (new, or the old one again) or lost the connection.
signal seat_taken(slot: int)
signal seat_dropped(slot: int)
## Somebody stands still: nothing was heard of them for a while, or they are heard again. The
## connection holds. Host: the slot of a guest. Guest: always 0, the captain.
signal seat_quiet(slot: int)
signal seat_heard(slot: int)
## Guest only: the connection broke and the session tries to get it back, or has it back.
signal rejoining
signal rejoined
signal closed(reason: String)

enum Role { NONE, HOST, CLIENT }
enum Command { READY = 1, BUY, CONTRACT }

const HOST_PEER: int = CrewRoster.HOST_PEER
const MAX_PLAYERS: int = CrewRoster.MAX_SEATS
const MAX_NAME: int = CrewRoster.MAX_NAME
## A connection that never introduces itself is cut after this time.
const HELLO_MSEC: int = 5000
## Time for a goodbye to arrive before the connection is cut.
const BYE_MSEC: int = 600
const RETRY_MSEC: int = 1500
const MAX_VOICE: int = 1100

var role: Role = Role.NONE
var my_slot: int = 0
## One entry per player in slot order: {"peer": int (0 = away), "name": String, "hat": int}.
var roster: Array[Dictionary] = []
## Round trip of every slot in milliseconds.
var pings: PackedInt32Array = PackedInt32Array()
## Host: false turns new people away. Those who had a seat may always come back.
var accepting: bool = true
## Who this player is when the platform does not tell. Random, kept in the save.
var identity: String = ""
var version: String = ""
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
## Number of the last input this guest sent.
var input_number: int = 0
## The voyage the captain picked as NetWire.plan bytes (read with NetWire.read_plan), empty
## until the host tells.
var plan_bytes: PackedByteArray = PackedByteArray()

var _peer: MultiplayerPeer
var _transport: NetTransport
var _crew: CrewRoster = CrewRoster.new()
var _lines: CrewLines = CrewLines.new()
var _name: String = ""
var _hat: int = 0
var _said_hello: bool = false
var _pending_fail: String = ""
var _pending_lost: bool = false
var _join_started: int = 0
var _rejoin_until: int = 0
var _sent_inputs: Array[PackedByteArray] = []


func _init() -> void:
	_lines.quiet_changed.connect(_on_quiet_changed)


func host(transport: NetTransport, player_name: String, hat: int) -> Error:
	close()
	_peer = transport.host_peer()
	if _peer == null:
		return ERR_CANT_CREATE
	_transport = transport
	role = Role.HOST
	_lines.use(_peer)
	_lines.watch.lost_msec = LinkWatch.HOST_LOST_MSEC
	_lines.watch.given_up_msec = 0
	my_slot = 0
	_crew.open(_own_id(), player_name, hat)
	roster = _crew.public_list()
	_connect_signals()
	return OK


func join(transport: NetTransport, player_name: String, hat: int) -> Error:
	close()
	_transport = transport
	_name = player_name
	_hat = hat
	if _dial() != OK:
		_transport = null
		return ERR_CANT_CONNECT
	role = Role.CLIENT
	_lines.watch.lost_msec = LinkWatch.GUEST_LOST_MSEC
	_lines.watch.given_up_msec = LinkWatch.HOST_LOST_MSEC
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


func is_host() -> bool:
	return role == Role.HOST


## True for a client that reached the host and got its seat.
func is_joined() -> bool:
	return role == Role.CLIENT and _said_hello and not roster.is_empty()


func is_rejoining() -> bool:
	return role == Role.CLIENT and _rejoin_until > 0


func player_count() -> int:
	return roster.size()


func is_away(slot: int) -> bool:
	return slot >= 0 and slot < roster.size() and roster[slot].get("peer", 0) == 0


## The voyage starts: from now on seats are kept for whoever drops out. Between voyages
## the seats nobody came back to are cleared.
func set_sailing(sailing: bool) -> void:
	_crew.sailing = sailing
	if role == Role.HOST and not sailing:
		_crew.prune()
		_send_roster()


## Throws a guest out. They cannot come back into this crew.
func kick(slot: int) -> void:
	if role != Role.HOST or slot <= 0 or slot >= _crew.seats.size():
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
		_crew.seats[0]["hat"] = hat
		_send_roster()
	elif role == Role.CLIENT and _said_hello:
		_send_hello()


## Host: the voyage picked on the crew screen, for every guest now and every new one.
func set_plan(river: int, boat: int, level: int, day: int, leg: int) -> void:
	if role != Role.HOST:
		return
	plan_bytes = NetWire.plan(river, boat, level, day, leg)
	_send_all(NetWire.Message.PLAN, plan_bytes)


## Reads everything that arrived. Call once per frame.
func poll() -> void:
	var now: int = Time.get_ticks_msec()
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
	if not _pending_fail.is_empty():
		_fail(_pending_fail)
	elif _peer != null:
		_step_watch(now)


## slot: only this guest, 0 for everybody.
func send_voyage(state: Dictionary, slot: int = 0) -> void:
	_send_seat(NetWire.Message.VOYAGE, var_to_bytes(state), slot)


func send_snapshot(bytes: PackedByteArray) -> void:
	_send_seat(NetWire.Message.SNAPSHOT, bytes, 0)


## A snapshot after which no other one follows (the end of a leg, a boatyard): it has to
## arrive, so it is sent reliably.
func send_still(bytes: PackedByteArray) -> void:
	_send_seat(NetWire.Message.STILL, bytes, 0)


func send_input(input: PlayerInput) -> void:
	if role == Role.CLIENT and _said_hello:
		input_number += 1
		_sent_inputs.append(input.encode())
		if _sent_inputs.size() > NetWire.INPUT_REPEATS:
			_sent_inputs.pop_front()
		_lines.send(HOST_PEER, NetWire.Message.INPUT, NetWire.inputs(input_number, _sent_inputs))


func send_command(command: Command, argument: String = "") -> void:
	if role == Role.CLIENT and _said_hello:
		var body: PackedByteArray = PackedByteArray([command])
		body.append_array(argument.to_utf8_buffer())
		_lines.send(HOST_PEER, NetWire.Message.COMMAND, body)


func send_call(call: int, point: Vector2 = Vector2.INF) -> void:
	_send_around(NetWire.Message.CALL, NetWire.call_out(my_slot, call, point))


func send_voice(data: PackedByteArray) -> void:
	if data.is_empty() or data.size() > MAX_VOICE:
		return
	var body: PackedByteArray = PackedByteArray([my_slot])
	body.append_array(data)
	_send_around(NetWire.Message.VOICE, body)


func close() -> void:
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
	var slot: int = _crew.slot_of_peer(peer_id) if role == Role.HOST else 0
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
	if _rejoin_until == 0:
		_rejoin_until = now + rejoin_msec
		_join_started = now - RETRY_MSEC
		rejoining.emit()


func _retry(now: int) -> void:
	if now >= _rejoin_until:
		_fail("NET_LOST")
	elif now - _join_started >= RETRY_MSEC and _dial() != OK:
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
	if slot <= 0:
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


func _say_bye(to: int, reason: String, detail: String = "") -> void:
	_lines.send(to, NetWire.Message.BYE, NetWire.bye(reason, detail))
	_lines.cut_later(to, Time.get_ticks_msec() + BYE_MSEC)


## The number of the newest input, then the last few inputs, oldest first.
func _read_inputs(slot: int, body: PackedByteArray) -> void:
	var inputs: Array[PlayerInput] = NetWire.read_inputs(body)
	for index: int in inputs.size():
		input_received.emit(slot, body.decode_u32(0) - inputs.size() + 1 + index, inputs[index])


## A call or a piece of voice of a guest: for the host itself and for everybody else.
func _pass_on(slot: int, type: NetWire.Message, body: PackedByteArray) -> void:
	if body.size() < 2 or body.size() > MAX_VOICE + 1:
		return
	body[0] = slot
	if type == NetWire.Message.CALL and not _crew.may_call(slot, Time.get_ticks_msec()):
		return
	_deliver(type, body)
	for guest: int in _crew.guests():
		if _crew.slot_of_peer(guest) != slot:
			_lines.send(guest, type, body)


func _deliver(type: int, body: PackedByteArray) -> void:
	if type == NetWire.Message.VOICE:
		if body.size() > 1:
			voice_received.emit(body[0], body.slice(1))
		return
	var heard: Dictionary = NetWire.read_call(body)
	if not heard.is_empty():
		call_received.emit(heard["slot"], heard["call"], heard["point"])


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
		NetWire.Message.PLAN:
			plan_bytes = body
			plan_changed.emit()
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


func _send_hello() -> void:
	_lines.send(HOST_PEER, NetWire.Message.HELLO, NetWire.hello(_own_id(), _name, _hat, version))


func _send_roster() -> void:
	roster = _crew.public_list()
	_send_all(NetWire.Message.ROSTER, var_to_bytes(roster))
	roster_changed.emit()


## From this player to everybody else. The host passes on what a guest sends.
func _send_around(type: NetWire.Message, body: PackedByteArray) -> void:
	if role == Role.HOST:
		_send_all(type, body)
	elif role == Role.CLIENT and _said_hello:
		_lines.send(HOST_PEER, type, body)


func _send_seat(type: NetWire.Message, body: PackedByteArray, slot: int) -> void:
	if slot <= 0:
		_send_all(type, body)
	elif slot < _crew.seats.size() and not _crew.is_away(slot):
		var guest: int = _crew.seats[slot]["peer"]
		_lines.send(guest, type, body)


## Host: to every guest with a seat. Strangers hear nothing.
func _send_all(type: NetWire.Message, body: PackedByteArray) -> void:
	for guest: int in _crew.guests():
		_lines.send(guest, type, body)
