class_name FakeSteamPeer
extends OfflineMultiplayerPeer
## Stand-in for GodotSteam's SteamMultiplayerPeer: the two calls SteamLobby makes.

var hosted_lobby: int = 0
var connected_lobby: int = 0
var error: Error = OK
var steam_ids: Dictionary[int, int] = {}


func host_with_lobby(lobby_id: int) -> Error:
	hosted_lobby = lobby_id
	return error


func connect_to_lobby(lobby_id: int) -> Error:
	connected_lobby = lobby_id
	return error


func get_steam_id_for_peer_id(peer_id: int) -> int:
	return steam_ids.get(peer_id, 0)
