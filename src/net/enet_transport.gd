class_name EnetTransport
extends NetTransport
## Direct connection over UDP with ENet: the host opens a port, friends type the address.
## All automated tests use this on localhost.

const DEFAULT_PORT: int = 24642
## More than a crew needs, so somebody who is turned away can be told why.
const MAX_CLIENTS: int = 8
## So far above the port of a captain its heart beats (Pulse).
const PULSE_OFFSET: int = 100

var address: String = "127.0.0.1"
var port: int = DEFAULT_PORT


func _init(new_address: String = "127.0.0.1", new_port: int = DEFAULT_PORT) -> void:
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


## The address friends in the same house type, "" when there is none.
static func home_address() -> String:
	for found: String in IP.get_local_addresses():
		if found.begins_with("192.168.") or found.begins_with("10."):
			return found
	return ""


func label() -> String:
	return "enet %s:%d" % [address, port]
