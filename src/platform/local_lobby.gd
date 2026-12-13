class_name LocalLobby
extends PlatformLobby
## Lobby of NullBackend: two instances of the game on one machine, over ENet on localhost.
## Lets co-op be developed and tested without Steam. There is no invite dialog; the second
## instance calls join(LOBBY_ID).

const LOBBY_ID: String = "local"
const HOST_ID: String = "local"
const GUEST_ID: String = "local_guest"
const ADDRESS: String = "127.0.0.1"

## UDP port of the local session.
var port: int = 24565

var _in_lobby: bool = false
var _owner: bool = false
var _max_members: int = 2
var _data: Dictionary[String, String] = {}


func is_available() -> bool:
	return true


func create(max_members: int = 2, new_visibility: Visibility = Visibility.PRIVATE) -> void:
	_in_lobby = true
	_owner = true
	_max_members = maxi(max_members, 1)
	_data = {ACCESS_KEY: ACCESS_NAMES[new_visibility]}
	created.emit(true)
	members_changed.emit()


func join(id: String) -> void:
	if id != LOBBY_ID:
		joined.emit(false)
		return
	_in_lobby = true
	_owner = false
	joined.emit(true)
	members_changed.emit()


func leave() -> void:
	if not _in_lobby:
		return
	_in_lobby = false
	_owner = false
	left.emit()


func lobby_id() -> String:
	return LOBBY_ID if _in_lobby else ""


func is_owner() -> bool:
	return _in_lobby and _owner


func owner_id() -> String:
	return HOST_ID if _in_lobby else ""


func member_ids() -> PackedStringArray:
	if not _in_lobby:
		return PackedStringArray()
	return PackedStringArray([HOST_ID] if _owner else [HOST_ID, GUEST_ID])


func member_name(player_id: String) -> String:
	return "Player 1" if player_id == HOST_ID else "Player 2"


func set_data(key: String, value: String) -> bool:
	if not is_owner():
		return false
	_data[key] = value
	return true


func get_data(key: String) -> String:
	return _data.get(key, "")


func set_visibility(new_visibility: Visibility) -> bool:
	return set_data(ACCESS_KEY, ACCESS_NAMES[new_visibility])


func create_host_peer() -> MultiplayerPeer:
	if not is_owner():
		return null
	var peer: ENetMultiplayerPeer = ENetMultiplayerPeer.new()
	if peer.create_server(port, maxi(_max_members - 1, 1)) != OK:
		return null
	return peer


func create_client_peer() -> MultiplayerPeer:
	if not _in_lobby or _owner:
		return null
	var peer: ENetMultiplayerPeer = ENetMultiplayerPeer.new()
	if peer.create_client(ADDRESS, port) != OK:
		return null
	return peer
