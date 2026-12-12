class_name FakeSteamPeer
extends OfflineMultiplayerPeer
## Stand-in for GodotSteam's SteamMultiplayerPeer: the two calls SteamLobby makes.

var hosted_lobby: int = 0
var connected_lobby: int = 0
var error: Error = OK


func host_with_lobby(lobby_id: int) -> Error:
	hosted_lobby = lobby_id
	return error


func connect_to_lobby(lobby_id: int) -> Error:
	connected_lobby = lobby_id
	return error
