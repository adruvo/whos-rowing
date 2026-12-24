class_name LobbyTransport
extends NetTransport
## Travels through the platform's lobby: Steam lobbies with SteamMultiplayerPeer on Steam,
## ENet on localhost with the local stand-in. The lobby must already be created (host) or
## joined (guest) when the peer is asked for; the lobby screen waits for those signals.

var lobby: PlatformLobby


func _init(new_lobby: PlatformLobby) -> void:
	lobby = new_lobby


func host_peer() -> MultiplayerPeer:
	return lobby.create_host_peer() if lobby != null else null


func join_peer() -> MultiplayerPeer:
	return lobby.create_client_peer() if lobby != null else null


func label() -> String:
	return "lobby %s" % (lobby.lobby_id() if lobby != null else "")


## The local stand-in has no friend list to invite from.
func can_invite() -> bool:
	return lobby != null and lobby.is_in_lobby() and not lobby is LocalLobby


func invite() -> bool:
	return lobby != null and lobby.show_invite_dialog()


func captain_watch() -> CaptainWatch:
	return LobbyWatch.new(lobby) if lobby != null else CaptainWatch.new()


func own_identity() -> String:
	return lobby.local_player_id() if lobby != null else ""


func identity_of(peer: MultiplayerPeer, peer_id: int) -> String:
	return lobby.player_of_peer(peer, peer_id) if lobby != null else ""


## Only people who are in the lobby, and in a friends lobby only friends of the host: the
## platform also lets in friends of other members, which is not what "friends" promises.
func is_welcome(identity: String) -> bool:
	if lobby == null:
		return false
	if not lobby.knows_players():
		return true
	if not lobby.member_ids().has(identity):
		return false
	if lobby.visibility() == PlatformLobby.Visibility.FRIENDS:
		return lobby.is_friend(identity)
	return true
