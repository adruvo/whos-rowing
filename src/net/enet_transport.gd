class_name EnetTransport
extends NetTransport
## Direct connection over UDP with ENet: the host opens a port, friends type the address.
## All automated tests use this on localhost.

const DEFAULT_PORT: int = 24642
## More than a crew needs, so somebody who is turned away can be told why.
const MAX_CLIENTS: int = 8
## So far above the port of a captain its heart beats (Pulse).
const PULSE_OFFSET: int = 100
## Where free_port looks: above the ports of the games, below those the system gives away.
const FREE_FROM: int = 27000
const FREE_COUNT: int = 20000

## The door of this machine. Tests and tools open another one, so that a game that runs beside them
## (or another test) never holds it.
static var usual_port: int = DEFAULT_PORT
static var _last_free: int = 0

var address: String = "127.0.0.1"
var port: int = usual_port


func _init(new_address: String = "127.0.0.1", new_port: int = usual_port) -> void:
	address = new_address
	port = new_port


func host_peer() -> MultiplayerPeer:
	var peer: ENetMultiplayerPeer = ENetMultiplayerPeer.new()
	if peer.create_server(port, MAX_CLIENTS) != OK:
		return null
	return peer


func join_peer() -> MultiplayerPeer:
	var peer: ENetMultiplayerPeer = ENetMultiplayerPeer.new()
	if peer.create_client(address, port) != OK:
		return null
	return peer


func address_of(peer: MultiplayerPeer, peer_id: int) -> String:
	var line: ENetPacketPeer = _enet_line(peer, peer_id)
	if line == null:
		return ""
	return line.get_remote_address().trim_prefix("::ffff:")


func captain_watch() -> CaptainWatch:
	return DoorWatch.new(self)


func listening_port() -> int:
	return port


## A port nobody uses right now, with a free one for the pulse and one for a relay beside it. Every
## process looks in a place of its own and never gives the same one twice.
static func free_port() -> int:
	if _last_free == 0:
		_last_free = FREE_FROM + (OS.get_process_id() * 7919) % FREE_COUNT
	for attempt: int in 200:
		_last_free = FREE_FROM + (_last_free - FREE_FROM + 3) % FREE_COUNT
		if _is_free(_last_free) and _is_free(_last_free + 1):
			if _is_free(_last_free + PULSE_OFFSET):
				return _last_free
	return DEFAULT_PORT


static func _is_free(number: int) -> bool:
	var probe: PacketPeerUDP = PacketPeerUDP.new()
	var is_free: bool = probe.bind(number) == OK
	probe.close()
	return is_free


## The address friends in the same house type, "" when there is none.
static func home_address() -> String:
	for found: String in IP.get_local_addresses():
		if found.begins_with("192.168.") or found.begins_with("10."):
			return found
	return ""


func label() -> String:
	return "enet %s:%d" % [address, port]
