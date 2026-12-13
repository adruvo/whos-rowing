class_name NetSession
extends RefCounted
## A crew over the network. The host simulates everything and sends snapshots; clients
## send their inputs and a few commands. Works on any MultiplayerPeer, polled by hand, so
## two sessions can talk inside one test process.

signal roster_changed
signal voyage_received(state: Dictionary)
signal snapshot_received(bytes: PackedByteArray)
signal input_received(slot: int, number: int, input: PlayerInput)
signal command_received(slot: int, command: int, argument: String)
signal closed(reason: String)

enum Role { NONE, HOST, CLIENT }
enum Message { HELLO = 1, ROSTER, VOYAGE, SNAPSHOT, INPUT, COMMAND }
enum Command { READY = 1, BUY }

const HOST_PEER: int = 1
const MAX_PLAYERS: int = 4
const MAX_NAME: int = 16
## Every input packet repeats the last inputs, so one lost packet loses nothing.
const INPUT_REPEATS: int = 3

var role: Role = Role.NONE
var my_slot: int = 0
## One entry per player in slot order: {"peer": int, "name": String, "hat": int}.
var roster: Array[Dictionary] = []
var bytes_sent: int = 0
var bytes_received: int = 0
var packets_sent: int = 0
## Set by the host when the voyage starts: nobody new may join.
var locked: bool = false
## How long a guest waits for the host to answer before giving up.
var connect_timeout_msec: int = 6000
## Simulated bad connection, for tests and tools. Null in real games.
var conditions: NetConditions
## Number of the last input this guest sent.
var input_number: int = 0

var _peer: MultiplayerPeer
var _name: String = ""
var _hat: int = 0
var _said_hello: bool = false
var _pending_fail: String = ""
var _join_started: int = 0
var _sent_inputs: Array[PackedByteArray] = []


func host(transport: NetTransport, player_name: String, hat: int) -> Error:
	close()
	_peer = transport.host_peer()
	if _peer == null:
		return ERR_CANT_CREATE
	role = Role.HOST
	my_slot = 0
	roster = [{"peer": HOST_PEER, "name": player_name.left(MAX_NAME), "hat": hat}]
	_connect_signals()
	return OK


func join(transport: NetTransport, player_name: String, hat: int) -> Error:
	close()
	_peer = transport.join_peer()
	if _peer == null:
		return ERR_CANT_CONNECT
	role = Role.CLIENT
	_name = player_name.left(MAX_NAME)
	_hat = hat
	_said_hello = false
	_join_started = Time.get_ticks_msec()
	_connect_signals()
	return OK


## The peer under the session (null when not connected). For checks and tools.
func peer() -> MultiplayerPeer:
	return _peer


func is_active() -> bool:
	return role != Role.NONE


func is_host() -> bool:
	return role == Role.HOST


## True for a client that reached the host and got its seat.
func is_joined() -> bool:
	return role == Role.CLIENT and _said_hello and not roster.is_empty()


func player_count() -> int:
	return roster.size()


## Stops new players from joining (the voyage has started).
func lock() -> void:
	locked = true
	if _peer != null:
		_peer.refuse_new_connections = true


## Changes the own hat and tells the others.
func set_hat(hat: int) -> void:
	_hat = hat
	if role == Role.HOST:
		roster[0]["hat"] = hat
		_send_roster()
	elif role == Role.CLIENT and _said_hello:
		_send_hello()


## Reads everything that arrived. Call once per frame.
func poll() -> void:
	if _peer == null:
		return
	_peer.poll()
	if not _pending_fail.is_empty():
		var reason: String = _pending_fail
		_pending_fail = ""
		_fail(reason)
		return
	if role == Role.CLIENT:
		var status: MultiplayerPeer.ConnectionStatus = _peer.get_connection_status()
		if status == MultiplayerPeer.CONNECTION_DISCONNECTED:
			_fail("NET_LOST")
			return
		var waited: int = Time.get_ticks_msec() - _join_started
		if status == MultiplayerPeer.CONNECTION_CONNECTING and waited > connect_timeout_msec:
			_fail("NET_LOST")
			return
		if status == MultiplayerPeer.CONNECTION_CONNECTED and not _said_hello:
			_said_hello = true
			_send_hello()
	while _peer != null and _peer.get_available_packet_count() > 0:
		var from: int = _peer.get_packet_peer()
		var bytes: PackedByteArray = _peer.get_packet()
		bytes_received += bytes.size()
		if bytes.is_empty():
			continue
		if conditions == null:
			_handle(from, bytes)
		else:
			var loose: bool = bytes[0] == Message.SNAPSHOT or bytes[0] == Message.INPUT
			conditions.hold(from, bytes, not loose, float(Time.get_ticks_usec()) / 1000.0)
	if conditions != null:
		for packet: Dictionary in conditions.take_due(float(Time.get_ticks_usec()) / 1000.0):
			var from: int = packet["from"]
			var bytes: PackedByteArray = packet["bytes"]
			if _peer != null:
				_handle(from, bytes)


func send_voyage(state: Dictionary) -> void:
	if role == Role.HOST:
		_send(0, Message.VOYAGE, var_to_bytes(state), true)


func send_snapshot(bytes: PackedByteArray) -> void:
	if role == Role.HOST:
		_send(0, Message.SNAPSHOT, bytes, false)


func send_input(input: PlayerInput) -> void:
	if role == Role.CLIENT and _said_hello:
		input_number += 1
		_sent_inputs.append(input.encode())
		if _sent_inputs.size() > INPUT_REPEATS:
			_sent_inputs.pop_front()
		var body: PackedByteArray = PackedByteArray()
		body.resize(4)
		body.encode_u32(0, input_number)
		for old: PackedByteArray in _sent_inputs:
			body.append_array(old)
		_send(HOST_PEER, Message.INPUT, body, false)


func send_command(command: Command, argument: String = "") -> void:
	if role == Role.CLIENT and _said_hello:
		var body: PackedByteArray = PackedByteArray([command])
		body.append_array(argument.to_utf8_buffer())
		_send(HOST_PEER, Message.COMMAND, body, true)


func close() -> void:
	if _peer != null:
		_peer.close()
	_peer = null
	role = Role.NONE
	roster = []
	locked = false
	_said_hello = false
	_pending_fail = ""
	_sent_inputs.clear()
	input_number = 0


func slot_of_peer(peer_id: int) -> int:
	for slot: int in roster.size():
		if roster[slot]["peer"] == peer_id:
			return slot
	return -1


func _connect_signals() -> void:
	_peer.peer_disconnected.connect(_on_peer_disconnected)


func _on_peer_disconnected(peer_id: int) -> void:
	if role == Role.CLIENT:
		# Closing the peer inside its own poll crashes the engine: fail after the poll.
		if peer_id == HOST_PEER:
			_pending_fail = "NET_HOST_LEFT"
		return
	var slot: int = slot_of_peer(peer_id)
	if slot <= 0:
		return
	if locked:
		# Mid voyage the seat stays, it just stops rowing.
		roster[slot]["peer"] = 0
	else:
		roster.remove_at(slot)
	_send_roster()
	roster_changed.emit()


func _fail(reason: String) -> void:
	close()
	closed.emit(reason)


func _handle(from: int, bytes: PackedByteArray) -> void:
	var type: int = bytes[0]
	var body: PackedByteArray = bytes.slice(1)
	if role == Role.HOST:
		_handle_as_host(from, type, body)
	elif from == HOST_PEER:
		_handle_as_client(type, body)


func _handle_as_host(from: int, type: int, body: PackedByteArray) -> void:
	var slot: int = slot_of_peer(from)
	match type:
		Message.HELLO:
			if body.size() < 1:
				return
			var hat: int = body[0]
			var player_name: String = body.slice(1).get_string_from_utf8().left(MAX_NAME)
			if slot < 0:
				if locked or roster.size() >= MAX_PLAYERS:
					_peer.disconnect_peer(from)
					return
				roster.append({"peer": from, "name": player_name, "hat": hat})
			else:
				roster[slot]["hat"] = hat
				roster[slot]["name"] = player_name
			_send_roster()
			roster_changed.emit()
		Message.INPUT:
			if slot > 0:
				_read_inputs(slot, body)
		Message.COMMAND:
			if slot > 0 and body.size() >= 1:
				command_received.emit(slot, body[0], body.slice(1).get_string_from_utf8())


## The number of the newest input, then the last few inputs, oldest first.
func _read_inputs(slot: int, body: PackedByteArray) -> void:
	if body.size() < 4 + PlayerInput.SIZE:
		return
	var newest: int = body.decode_u32(0)
	var count: int = mini((body.size() - 4) / PlayerInput.SIZE, INPUT_REPEATS)
	for index: int in count:
		var input: PlayerInput = PlayerInput.decode(body, 4 + index * PlayerInput.SIZE)
		input_received.emit(slot, newest - count + 1 + index, input)


func _handle_as_client(type: int, body: PackedByteArray) -> void:
	match type:
		Message.ROSTER:
			var raw: Variant = bytes_to_var(body)
			if raw is Array:
				var list: Array = raw
				_read_roster(list)
		Message.VOYAGE:
			var raw: Variant = bytes_to_var(body)
			if raw is Dictionary:
				var state: Dictionary = raw
				voyage_received.emit(state)
		Message.SNAPSHOT:
			snapshot_received.emit(body)


func _read_roster(list: Array) -> void:
	var fresh: Array[Dictionary] = []
	var own_peer: int = _peer.get_unique_id()
	for raw: Variant in list:
		if raw is Dictionary:
			var entry: Dictionary = raw
			if entry.get("peer", 0) == own_peer:
				my_slot = fresh.size()
			fresh.append(entry)
	roster = fresh
	roster_changed.emit()


func _send_hello() -> void:
	var body: PackedByteArray = PackedByteArray([_hat])
	body.append_array(_name.to_utf8_buffer())
	_send(HOST_PEER, Message.HELLO, body, true)


func _send_roster() -> void:
	_send(0, Message.ROSTER, var_to_bytes(roster), true)


## target 0 sends to everyone.
func _send(target: int, type: Message, body: PackedByteArray, reliable: bool) -> void:
	if _peer == null:
		return
	if _peer.get_connection_status() != MultiplayerPeer.CONNECTION_CONNECTED:
		return
	if role == Role.HOST and roster.size() <= 1:
		return
	var packet: PackedByteArray = PackedByteArray([type])
	packet.append_array(body)
	_peer.set_target_peer(target)
	_peer.transfer_mode = (
		MultiplayerPeer.TRANSFER_MODE_RELIABLE
		if reliable
		else MultiplayerPeer.TRANSFER_MODE_UNRELIABLE
	)
	if _peer.put_packet(packet) == OK:
		bytes_sent += packet.size()
		packets_sent += 1
