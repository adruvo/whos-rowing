class_name LobbyWatch
extends CaptainWatch
## The captain's watch of a crew in a platform lobby (Steam). The lobby outlives the captain, and
## the platform names one new owner as soon as the old one's game is gone: that owner has the
## helm. A captain who is only frozen still owns the lobby, so nobody takes over too early.

## The platform needs a moment to name the new owner. Until then the way back is tried again.
const COME_BACK_MSEC: int = 3000

var _lobby: PlatformLobby
## Player id of the captain this guest is with.
var _captain: String = ""
## The lobby of this crew, also when the platform threw us out of it for a while.
var _lobby_id: String = ""
var _next_try: int = 0


func _init(lobby: PlatformLobby) -> void:
	_lobby = lobby
	_follows = lobby.knows_players()
	_captain = lobby.owner_id()
	_lobby_id = lobby.lobby_id()


func look(now: int, silence: int, is_lost: bool) -> Verdict:
	_last_look = now
	if not is_lost and gone_at == 0 and silence < SUSPECT_MSEC:
		return Verdict.WAIT
	if not _is_in_lobby(now):
		return Verdict.WAIT
	var owner: String = _lobby.owner_id()
	if owner.is_empty() or owner == _captain:
		return Verdict.WAIT
	gone_at = maxi(now, 1)
	way = LobbyTransport.new(_lobby)
	if not _lobby.is_owner():
		_captain = owner
		return Verdict.DIAL
	if _passed:
		return Verdict.WAIT
	_captain = owner
	return Verdict.TAKE


## A captain the platform lost for a while is no owner any more. With guests on board the voyage
## goes on as it is; alone it goes to whoever has the helm now.
func find_better(now: int, here: int) -> NetTransport:
	_last_look = now
	if here > 1 or not will.sailing or not _is_in_lobby(now):
		return null
	var owner: String = _lobby.owner_id()
	if owner.is_empty() or _lobby.is_owner():
		return null
	_captain = owner
	return LobbyTransport.new(_lobby)


## The guest whose turn it is becomes the owner, not whoever the platform picks.
func retire(heir: String) -> void:
	if not _lobby.is_owner() or heir.is_empty():
		return
	for id: String in _lobby.member_ids():
		if CrewRoster.key_of(id) == heir:
			_lobby.give_to(id)
			return


func way_back() -> Dictionary:
	return {"kind": "lobby", "id": _lobby_id} if not _lobby_id.is_empty() else {}


func _is_in_lobby(now: int) -> bool:
	if _lobby.is_in_lobby():
		return true
	if now >= _next_try and not _lobby_id.is_empty():
		_next_try = now + COME_BACK_MSEC
		_lobby.join(_lobby_id)
	return false
