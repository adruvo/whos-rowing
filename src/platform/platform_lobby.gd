class_name PlatformLobby
extends RefCounted
## Co-op lobby and network session of the platform. Game code gets it from
## Platform.backend.lobby() and never talks to a platform SDK.
##
## Flow for the host: create() -> created(true) -> create_host_peer() -> give the peer to
## multiplayer.multiplayer_peer -> show_invite_dialog(). Flow for a guest: invite_accepted
## (or launch_lobby_id() at boot) -> join(id) -> joined(true) -> create_client_peer().
## This base class is the "no lobby on this platform" answer: every request fails.

## Result of create(). On success lobby_id() is valid and the player is the owner.
signal created(success: bool)
## Result of join().
signal joined(success: bool)
## The player left the lobby (leave() or kicked).
signal left
## The player accepted an invite or pressed "Join game" in the friends list while the game
## runs. The game decides when to call join(id).
signal invite_accepted(id: String)
## Somebody entered or left the lobby.
signal members_changed

enum Visibility { PRIVATE, FRIENDS, PUBLIC }

## Lobby data key that says who may join, readable by every member.
const ACCESS_KEY: String = "access"
## Lobby data that tells a guest about another game version before it connects.
const PROTOCOL_KEY: String = "protocol"
const VERSION_KEY: String = "version"
const ACCESS_NAMES: PackedStringArray = ["invite", "friends", "public"]

## Launch argument Steam adds when the game is started from an invite.
const LAUNCH_ARGUMENT: String = "+connect_lobby"

## A lobby to join as soon as the main menu opens (invite accepted in a game).
static var pending_invite: String = ""


func is_available() -> bool:
	return false


## PRIVATE means invite only.
func create(_max_members: int = 2, _visibility: Visibility = Visibility.PRIVATE) -> void:
	created.emit(false)


func join(_id: String) -> void:
	joined.emit(false)


func leave() -> void:
	pass


func is_in_lobby() -> bool:
	return lobby_id() != ""


## Empty when the player is in no lobby.
func lobby_id() -> String:
	return ""


func is_owner() -> bool:
	return false


func owner_id() -> String:
	return ""


## Player ids in the lobby, the same ids as PlatformBackend.player_id().
func member_ids() -> PackedStringArray:
	return PackedStringArray()


func member_name(_player_id: String) -> String:
	return ""


## Small key and value strings every member can read. Only the owner can write.
func set_data(_key: String, _value: String) -> bool:
	return false


func get_data(_key: String) -> String:
	return ""


## Changes who may join from now on. Only the owner can.
func set_visibility(_visibility: Visibility) -> bool:
	return false


## False closes the door: not even an invite works.
func set_joinable(_joinable: bool) -> bool:
	return false


## Makes another member the owner. Only the owner can.
func give_to(_player_id: String) -> bool:
	return false


## Who may join, as the lobby itself says. PRIVATE when it says nothing.
func visibility() -> Visibility:
	return maxi(ACCESS_NAMES.find(get_data(ACCESS_KEY)), 0) as Visibility


## True when the platform can tell who the members are and who is a friend.
func knows_players() -> bool:
	return false


func local_player_id() -> String:
	return ""


func is_friend(_player_id: String) -> bool:
	return false


## Player id behind a connection of a peer made by create_host_peer(), "" when unknown.
func player_of_peer(_peer: MultiplayerPeer, _peer_id: int) -> String:
	return ""


## Opens the platform's friend picker for this lobby. False when there is none.
func show_invite_dialog() -> bool:
	return false


## Peer for the lobby owner (always peer id 1). Null when it cannot be made.
func create_host_peer() -> MultiplayerPeer:
	return null


## Peer that connects to the lobby owner. Null when it cannot be made.
func create_client_peer() -> MultiplayerPeer:
	return null


## Lobby id from the command line when the game was started from an invite, else "".
func launch_lobby_id() -> String:
	return parse_launch_lobby_id(OS.get_cmdline_args())


static func parse_launch_lobby_id(arguments: PackedStringArray) -> String:
	var index: int = arguments.find(LAUNCH_ARGUMENT)
	if index < 0 or index + 1 >= arguments.size():
		return ""
	var value: String = arguments[index + 1]
	return value if value.is_valid_int() else ""
