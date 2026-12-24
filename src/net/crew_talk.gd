class_name CrewTalk
extends RefCounted
## The part of a NetSession that talks: everything a captain or a guest sends to the others while
## the connection holds, and the calls and voices that pass through the captain.

signal roster_changed
## The way back to this crew may have changed, see way_back.
signal will_changed
## Somebody else called something. point is INF when it points nowhere.
signal call_received(slot: int, call: int, point: Vector2)
signal voice_received(slot: int, data: PackedByteArray)

enum Role { NONE, HOST, CLIENT }
enum Command { READY = 1, BUY, CONTRACT, POINT }

const HOST_PEER: int = CrewRoster.HOST_PEER
## Time for a goodbye to arrive before the connection is cut.
const BYE_MSEC: int = 600
const MAX_VOICE: int = 1100

var role: Role = Role.NONE
var my_slot: int = 0
## One entry per player in slot order: {"peer": int (0 = away), "name": String, "hat": int}.
var roster: Array[Dictionary] = []
## Host: false turns new people away. Those who had a seat may always come back.
var accepting: bool = true:
	set(value):
		accepting = value
		_send_will()
var version: String = ""
## The voyage the captain picked as NetWire.plan bytes (read with NetWire.read_plan), empty
## until the host tells.
var plan_bytes: PackedByteArray = PackedByteArray()
## Number of the last input this guest sent.
var input_number: int = 0

var _crew: CrewRoster = CrewRoster.new()
var _lines: CrewLines = CrewLines.new()
var _watch: CaptainWatch = CaptainWatch.new()
var _name: String = ""
## The identity this crew knows the player by.
var _id: String = ""
var _hat: int = 0
var _said_hello: bool = false
var _sent_inputs: Array[PackedByteArray] = []


func is_host() -> bool:
	return role == Role.HOST


## The seat of whoever is captain now, 0 before anybody knows.
func captain_slot() -> int:
	return my_slot if role == Role.HOST else maxi(CrewRoster.seat_in(roster, HOST_PEER), 0)


func player_count() -> int:
	return roster.size()


func is_away(slot: int) -> bool:
	return slot >= 0 and slot < roster.size() and roster[slot].get("peer", 0) == 0


## slot: only this guest, -1 for everybody.
func send_voyage(state: Dictionary, slot: int = -1) -> void:
	_send_seat(NetWire.Message.VOYAGE, var_to_bytes(state), slot)


func send_snapshot(bytes: PackedByteArray) -> void:
	_send_seat(NetWire.Message.SNAPSHOT, bytes, -1)


## A snapshot after which no other one follows (the end of a leg, a boatyard): it has to
## arrive, so it is sent reliably.
func send_still(bytes: PackedByteArray) -> void:
	_send_seat(NetWire.Message.STILL, bytes, -1)


## Host: the secret letter of one guest. Nobody else may ever see these bytes, so there is no way
## to send one around.
func send_letter(letter: PackedByteArray, slot: int) -> void:
	if role == Role.HOST and slot >= 0:
		_send_seat(NetWire.Message.LETTER, letter, slot)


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


func _say_bye(to: int, reason: String, detail: String = "") -> void:
	_lines.send(to, NetWire.Message.BYE, NetWire.bye(reason, detail))
	_lines.cut_later(to, Time.get_ticks_msec() + BYE_MSEC)


## From this player to everybody else. The host passes on what a guest sends.
func _send_around(type: NetWire.Message, body: PackedByteArray) -> void:
	if role == Role.HOST:
		_send_all(type, body)
	elif role == Role.CLIENT and _said_hello:
		_lines.send(HOST_PEER, type, body)


func _send_seat(type: NetWire.Message, body: PackedByteArray, slot: int) -> void:
	if slot < 0:
		_send_all(type, body)
	elif slot < _crew.seats.size() and not _crew.is_away(slot):
		var guest: int = _crew.seats[slot]["peer"]
		_lines.send(guest, type, body)


## Host: to every guest with a seat. Strangers hear nothing.
func _send_all(type: NetWire.Message, body: PackedByteArray) -> void:
	for guest: int in _crew.guests():
		_lines.send(guest, type, body)


## Host: the voyage picked on the crew screen, for every guest now and every new one.
func set_plan(river: int, boat: int, level: int, day: int, leg: int) -> void:
	if role != Role.HOST:
		return
	plan_bytes = NetWire.plan(river, boat, level, day, leg)
	_send_all(NetWire.Message.PLAN, plan_bytes)


func _send_hello() -> void:
	_lines.send(HOST_PEER, NetWire.Message.HELLO, NetWire.hello(_id, _name, _hat, version))


func _send_roster() -> void:
	roster = _crew.public_list()
	# Seats before the own one may have been given up between two voyages.
	my_slot = _crew.captain()
	_send_all(NetWire.Message.ROSTER, var_to_bytes(roster))
	_send_will()
	roster_changed.emit()


## Host: everything a guest needs to become the captain.
func _send_will() -> void:
	if role != Role.HOST or _watch.will == null:
		return
	var will: CrewWill = _crew.will(accepting)
	will.term = _watch.will.term
	will.token = _watch.will.token
	will.port = _watch.will.port
	_watch.command(will)
	_send_all(NetWire.Message.WILL, will.to_bytes())
	will_changed.emit()
