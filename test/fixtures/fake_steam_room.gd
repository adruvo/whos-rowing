# gdlint: disable=function-name
class_name FakeSteamRoom
extends RefCounted
## One lobby with several Steam players in one process, for what a single account cannot show: the
## owner of a lobby changes when somebody leaves or their game dies. Every player gets a Seat (a
## FakeSteam of its own) and lines that are real ENet connections on localhost underneath.


## The peer SteamLobby asks for, with the lobby calls of GodotSteam's SteamMultiplayerPeer.
class Line:
	extends ENetMultiplayerPeer

	var room: FakeSteamRoom
	var steam_id: int = 0

	func host_with_lobby(_lobby_id: int) -> Error:
		return create_server(room.port_of(steam_id), 8)

	func connect_to_lobby(_lobby_id: int) -> Error:
		var error: Error = create_client("127.0.0.1", room.port_of(room.owner))
		if error == OK:
			room.lines[get_unique_id()] = steam_id
		return error

	func get_steam_id_for_peer_id(peer_id: int) -> int:
		return room.lines.get(peer_id, 0)


## The Steam client of one player.
class Seat:
	extends FakeSteam

	var room: FakeSteamRoom
	var id: int = 0

	func getSteamID() -> int:
		return id

	func getFriendPersonaName(steam_id: int) -> String:
		return "Player %d" % (steam_id - FakeSteam.STEAM_ID)

	func createLobby(_new_type: int, _max_members: int = 2) -> void:
		room.owner = id
		room.enter(self)
		_queue.append(lobby_created.emit.bind(1, NEW_LOBBY_ID))

	func joinLobby(steam_lobby_id: int) -> void:
		room.enter(self)
		_queue.append(lobby_joined.emit.bind(steam_lobby_id, 0, false, 1))

	func leaveLobby(_steam_lobby_id: int) -> void:
		room.go(id)

	func getLobbyOwner(_steam_lobby_id: int) -> int:
		return room.owner

	func setLobbyOwner(_steam_lobby_id: int, new_owner: int) -> bool:
		if room.owner != id or not room.seats.has(new_owner):
			return false
		room.owner = new_owner
		return true

	func getNumLobbyMembers(_steam_lobby_id: int) -> int:
		return room.seats.size()

	func getLobbyMemberByIndex(_steam_lobby_id: int, member: int) -> int:
		return room.seats.keys()[member]

	func setLobbyData(_steam_lobby_id: int, key: String, value: String) -> bool:
		room.data[key] = value
		return room.owner == id

	func getLobbyData(_steam_lobby_id: int, key: String) -> String:
		return room.data.get(key, "")

	func hasFriend(_steam_id: int, _friend_flags: int) -> bool:
		return true

	func make_line() -> Object:
		var line: Line = Line.new()
		line.room = room
		line.steam_id = id
		return line


var owner: int = 0
var data: Dictionary[String, String] = {}
## Who is in the lobby, in the order they came.
var seats: Dictionary[int, Seat] = {}
## Steam id behind every connection, as Steam itself would know it.
var lines: Dictionary[int, int] = {}

var _port: int


func _init(port: int) -> void:
	_port = port


## number: 0 for the first player.
func seat(number: int) -> Seat:
	var made: Seat = Seat.new()
	made.room = self
	made.id = FakeSteam.STEAM_ID + number
	return made


func port_of(steam_id: int) -> int:
	return _port + steam_id - FakeSteam.STEAM_ID


func enter(who: Seat) -> void:
	seats[who.id] = who


## Somebody left, or Steam noticed that their game is gone: the next one owns the lobby. Steam
## promises no order, so here it is the last one, not the first guest the crew would expect.
func go(steam_id: int) -> void:
	seats.erase(steam_id)
	if owner == steam_id:
		owner = 0 if seats.is_empty() else seats.keys()[-1]
	for other: Seat in seats.values():
		other.lobby_chat_update.emit(FakeSteam.NEW_LOBBY_ID, steam_id, steam_id, 2)
