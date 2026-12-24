class_name Pulse
extends RefCounted
## The heartbeat of a captain, for crews by direct address. It answers a short question on a port
## of its own and from a thread of its own, so it goes on while the game itself stands still: a
## captain who is only frozen can be told from one whose game is gone.
##
## Question and answer have the same length, so nobody can use it to flood somebody else.

const ASK: String = "WRP?"
const ANSWER: String = "WRP!"
const SIZE: int = 32
## The game has not called beat() for so long: it stands still.
const FROZEN_MSEC: int = 2500
const NAP_MSEC: int = 20

var _udp: PacketPeerUDP = PacketPeerUDP.new()
var _thread: Thread
var _lock: Mutex = Mutex.new()
var _running: bool = false
var _token: PackedByteArray = PackedByteArray()
var _door: int = 0
var _term: int = 0
var _here: int = 0
var _beat: int = 0


## Returns false when the port is taken: then nobody hears this captain's heart, no more.
func start(port: int, token: String, door: int, term: int) -> bool:
	stop()
	_udp = PacketPeerUDP.new()
	if port <= 0 or port > 65535 or _udp.bind(port) != OK:
		return false
	_token = _mark(token)
	_door = door
	_term = term
	_running = true
	beat(1)
	_thread = Thread.new()
	return _thread.start(_answer_all) == OK


## Call every frame. here: how many people are in this boat right now, the captain too.
func beat(here: int) -> void:
	_lock.lock()
	_here = here
	_beat = Time.get_ticks_msec()
	_lock.unlock()


func is_running() -> bool:
	return _thread != null


func stop() -> void:
	if _thread == null:
		return
	_lock.lock()
	_running = false
	_lock.unlock()
	_thread.wait_to_finish()
	_thread = null
	_udp.close()


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and _thread != null:
		_running = false
		_thread.wait_to_finish()


static func question(token: String) -> PackedByteArray:
	var packet: PackedByteArray = ASK.to_ascii_buffer()
	packet.append_array(_mark(token))
	packet.resize(SIZE)
	return packet


## {"door", "term", "here", "frozen"}, or {} for anything that is no answer of this crew.
static func read_answer(packet: PackedByteArray, token: String) -> Dictionary:
	if packet.size() != SIZE or packet.slice(0, 4) != ANSWER.to_ascii_buffer():
		return {}
	if packet.slice(4, 20) != _mark(token):
		return {}
	return {
		"door": packet[20],
		"term": packet.decode_u16(21),
		"here": packet[23],
		"frozen": packet[24] == 1,
	}


## The token of a crew as 16 bytes.
static func _mark(token: String) -> PackedByteArray:
	return token.md5_buffer()


func _answer_all() -> void:
	while true:
		_lock.lock()
		var goes_on: bool = _running
		var here: int = _here
		var frozen: bool = Time.get_ticks_msec() - _beat > FROZEN_MSEC
		_lock.unlock()
		if not goes_on:
			return
		while _udp.get_available_packet_count() > 0:
			var packet: PackedByteArray = _udp.get_packet()
			if packet.size() != SIZE or packet.slice(0, 4) != ASK.to_ascii_buffer():
				continue
			if packet.slice(4, 20) != _token:
				continue
			_udp.set_dest_address(_udp.get_packet_ip(), _udp.get_packet_port())
			_udp.put_packet(_answer(here, frozen))
		OS.delay_msec(NAP_MSEC)


func _answer(here: int, frozen: bool) -> PackedByteArray:
	var packet: PackedByteArray = ANSWER.to_ascii_buffer()
	packet.append_array(_token)
	packet.resize(SIZE)
	packet[20] = _door
	packet.encode_u16(21, _term)
	packet[23] = here
	packet[24] = 1 if frozen else 0
	return packet
