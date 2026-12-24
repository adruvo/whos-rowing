class_name SteamLobby
extends PlatformLobby
## Steam lobbies (ISteamMatchmaking) and the SteamMultiplayerPeer that GodotSteam bundles,
## so Godot's high-level multiplayer runs over Steam networking (relay, no port forwarding).
##
## Made and owned by SteamBackend. The Steam singleton is reached through call() only, so
## the file compiles without the extension (see test/fixtures/fake_steam.gd).

const PEER_CLASS: StringName = &"SteamMultiplayerPeer"
const RESULT_OK: int = 1
## Steam.ChatRoomEnterResponse.CHAT_ROOM_ENTER_RESPONSE_SUCCESS
const ENTER_SUCCESS: int = 1
## Steam.FriendFlags.FRIEND_FLAG_IMMEDIATE
const FRIEND_IMMEDIATE: int = 4
## Steam.LobbyType values by Visibility.
const LOBBY_TYPES: Dictionary[int, int] = {
	Visibility.PRIVATE: 0,
	Visibility.FRIENDS: 1,
	Visibility.PUBLIC: 2,
}

var _steam: Object
var _peer_factory: Callable
var _lobby: int = 0
var _creating: bool = false
var _wanted: Visibility = Visibility.PRIVATE
var _joining: int = 0


## peer_factory returns a new SteamMultiplayerPeer; tests pass their own.
func _init(steam_singleton: Object, peer_factory: Callable = Callable()) -> void:
	_steam = steam_singleton
	_peer_factory = peer_factory if peer_factory.is_valid() else _new_steam_peer
	_connect("lobby_created", _on_lobby_created)
	_connect("lobby_joined", _on_lobby_joined)
	_connect("lobby_chat_update", _on_lobby_chat_update)
	_connect("lobby_kicked", _on_lobby_kicked)
	_connect("join_requested", _on_join_requested)


func is_available() -> bool:
	return _steam != null


func create(max_members: int = 2, new_visibility: Visibility = Visibility.PRIVATE) -> void:
	if _steam == null or _creating or _lobby != 0:
		created.emit(false)
		return
	_creating = true
	_wanted = new_visibility
	_steam.call("createLobby", LOBBY_TYPES[new_visibility], maxi(max_members, 1))


func join(id: String) -> void:
	if _steam == null or not id.is_valid_int() or _lobby != 0 or _joining != 0:
		joined.emit(false)
		return
	_joining = id.to_int()
	_steam.call("joinLobby", _joining)


func leave() -> void:
	if _lobby == 0:
		return
	_steam.call("leaveLobby", _lobby)
	_lobby = 0
	left.emit()


func lobby_id() -> String:
	return str(_lobby) if _lobby != 0 else ""


func is_owner() -> bool:
	return _lobby != 0 and _owner() == _local_id()


func owner_id() -> String:
	return str(_owner()) if _lobby != 0 else ""


func member_ids() -> PackedStringArray:
	var result: PackedStringArray = PackedStringArray()
	if _lobby == 0:
		return result
	var count: int = _steam.call("getNumLobbyMembers", _lobby)
	for index: int in count:
		var member: int = _steam.call("getLobbyMemberByIndex", _lobby, index)
		result.append(str(member))
	return result


func member_name(player_id: String) -> String:
	if _steam == null or not player_id.is_valid_int():
		return ""
	return str(_steam.call("getFriendPersonaName", player_id.to_int()))


func set_data(key: String, value: String) -> bool:
	if _lobby == 0:
		return false
	var ok: bool = _steam.call("setLobbyData", _lobby, key, value)
	return ok


func get_data(key: String) -> String:
	if _lobby == 0:
		return ""
	return str(_steam.call("getLobbyData", _lobby, key))


func show_invite_dialog() -> bool:
	if _lobby == 0:
		return false
	var overlay: bool = _steam.call("isOverlayEnabled")
	if not overlay:
		return false
	_steam.call("activateGameOverlayInviteDialog", _lobby)
	return true


func set_visibility(new_visibility: Visibility) -> bool:
	if not is_owner():
		return false
	var changed: bool = _steam.call("setLobbyType", _lobby, LOBBY_TYPES[new_visibility])
	return changed and set_data(ACCESS_KEY, ACCESS_NAMES[new_visibility])


func set_joinable(joinable: bool) -> bool:
	if not is_owner():
		return false
	var changed: bool = _steam.call("setLobbyJoinable", _lobby, joinable)
	return changed


func give_to(player_id: String) -> bool:
	if not is_owner() or not player_id.is_valid_int():
		return false
	var given: bool = _steam.call("setLobbyOwner", _lobby, player_id.to_int())
	return given


func knows_players() -> bool:
	return _steam != null


func local_player_id() -> String:
	return str(_local_id()) if _steam != null else ""


func is_friend(player_id: String) -> bool:
	if _steam == null or not player_id.is_valid_int():
		return false
	var friend: bool = _steam.call("hasFriend", player_id.to_int(), FRIEND_IMMEDIATE)
	return friend


func player_of_peer(peer: MultiplayerPeer, peer_id: int) -> String:
	if peer == null or not peer.has_method("get_steam_id_for_peer_id"):
		return ""
	var id: int = peer.call("get_steam_id_for_peer_id", peer_id)
	return str(id) if id != 0 else ""


func create_host_peer() -> MultiplayerPeer:
	if not is_owner():
		return null
	return _make_peer("host_with_lobby")


func create_client_peer() -> MultiplayerPeer:
	if _lobby == 0 or is_owner():
		return null
	return _make_peer("connect_to_lobby")


func _make_peer(method: String) -> MultiplayerPeer:
	var made: Variant = _peer_factory.call()
	if not made is MultiplayerPeer:
		return null
	var peer: MultiplayerPeer = made
	if not peer.has_method(method):
		return null
	var error: int = peer.call(method, _lobby)
	return peer if error == OK else null


func _new_steam_peer() -> Object:
	if not ClassDB.class_exists(PEER_CLASS):
		return null
	return ClassDB.instantiate(PEER_CLASS)


func _owner() -> int:
	var id: int = _steam.call("getLobbyOwner", _lobby)
	return id


func _local_id() -> int:
	var id: int = _steam.call("getSteamID")
	return id


func _connect(signal_name: String, target: Callable) -> void:
	if _steam != null and _steam.has_signal(signal_name):
		_steam.connect(signal_name, target)


func _on_lobby_created(result: int, id: int) -> void:
	if not _creating:
		return
	_creating = false
	if result != RESULT_OK or id == 0:
		created.emit(false)
		return
	_lobby = id
	set_data(ACCESS_KEY, ACCESS_NAMES[_wanted])
	created.emit(true)
	members_changed.emit()


## Steam also sends this to the creator right after lobby_created.
func _on_lobby_joined(id: int, _permissions: int, _locked: bool, response: int) -> void:
	if _joining == 0 or id != _joining:
		return
	_joining = 0
	if response != ENTER_SUCCESS:
		joined.emit(false)
		return
	_lobby = id
	joined.emit(true)
	members_changed.emit()


func _on_lobby_chat_update(id: int, _changed: int, _by: int, _state: int) -> void:
	if id == _lobby and _lobby != 0:
		members_changed.emit()


func _on_lobby_kicked(id: int, _admin: int, _due_to_disconnect: int) -> void:
	if id == _lobby and _lobby != 0:
		_lobby = 0
		left.emit()


func _on_join_requested(id: int, _friend: int) -> void:
	invite_accepted.emit(str(id))
