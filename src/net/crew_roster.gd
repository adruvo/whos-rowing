class_name CrewRoster
extends RefCounted
## Who sits where, kept by the host. A seat belongs to an identity (a platform player id,
## or the random crew id from the player's save), not to a connection: whoever drops out of
## a running voyage finds the same seat again. Identities stay on the host; the others only
## get what public_list() says.

const HOST_PEER: int = 1
const MAX_SEATS: int = 4
const MAX_NAME: int = 16
## The seat of a dropped player is kept free for this long, then a new one may take it.
const RESERVE_MSEC: int = 90000

## One per seat: {"peer": int (0 = away), "name": String, "hat": int, "id": String,
## "gone": int (msec when the player dropped out)}.
var seats: Array[Dictionary] = []
## True once the voyage runs: seats then never move and never disappear.
var sailing: bool = false

var _banned: PackedStringArray = PackedStringArray()
var _last_call: Dictionary[int, int] = {}


## The roster as it came from the host: only entries that are dictionaries, no more than seats.
static func read_list(body: PackedByteArray) -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	var raw: Variant = bytes_to_var(body)
	if raw is Array:
		var entries: Array = raw
		for entry: Variant in entries:
			if entry is Dictionary and list.size() < MAX_SEATS:
				var seat: Dictionary = entry
				list.append(seat)
	return list


## The seat of a connection in such a list, -1 for a list from before it had one.
static func seat_in(list: Array[Dictionary], peer: int) -> int:
	for slot: int in list.size():
		if list[slot].get("peer", 0) == peer:
			return slot
	return -1


func clear() -> void:
	seats = []
	sailing = false
	_banned = PackedStringArray()
	_last_call.clear()


func open(id: String, player_name: String, hat: int) -> void:
	clear()
	seats.append(_entry(HOST_PEER, id, player_name, hat))


func slot_of_peer(peer: int) -> int:
	for slot: int in seats.size():
		if seats[slot]["peer"] == peer:
			return slot
	return -1


func slot_of_id(id: String) -> int:
	for slot: int in seats.size():
		if seats[slot]["id"] == id:
			return slot
	return -1


## The connection a known player has now, 0 for nobody, a stranger and somebody who is away.
func peer_of_id(id: String) -> int:
	var slot: int = slot_of_id(id)
	return seats[slot]["peer"] if slot > 0 else 0


func is_banned(id: String) -> bool:
	return _banned.has(id)


func is_away(slot: int) -> bool:
	return slot >= 0 and slot < seats.size() and seats[slot]["peer"] == 0


## Nobody can flood the crew with calls.
func may_call(slot: int, now_msec: int) -> bool:
	if now_msec - _last_call.get(slot, -10000) < CallDefs.COOLDOWN_MSEC / 2:
		return false
	_last_call[slot] = now_msec
	return true


## Connection ids of the guests who are here.
func guests() -> PackedInt32Array:
	var peers: PackedInt32Array = PackedInt32Array()
	for seat: Dictionary in seats:
		var peer: int = seat["peer"]
		if peer > HOST_PEER:
			peers.append(peer)
	return peers


## Gives a player a seat: their old one, a new one, or one that was given up long ago.
## Returns the slot, -1 when the crew is full.
func claim(peer: int, id: String, player_name: String, hat: int, now_msec: int) -> int:
	var slot: int = slot_of_id(id)
	if slot < 0 and seats.size() < MAX_SEATS:
		slot = seats.size()
		seats.append({})
	elif slot < 0:
		slot = _given_up_seat(now_msec)
	if slot <= 0:
		return -1
	seats[slot] = _entry(peer, id, _free_name(player_name, slot), hat)
	return slot


## Why somebody may not come in, "" when they may. accepting: the door is open for new
## people. welcome: the platform lets this player in (a friend, or invited).
func objection(id: String, accepting: bool, welcome: bool) -> String:
	if is_banned(id):
		return "NET_KICKED"
	var known: int = slot_of_id(id)
	if id.is_empty() or known == 0:
		return "NET_NOT_INVITED"
	if known > 0:
		return ""
	if not accepting:
		return "NET_NOT_ACCEPTING"
	return "" if welcome else "NET_NOT_INVITED"


## A connection is gone. Returns the slot it had, -1 for a stranger. Before the voyage
## the seat disappears, later it waits.
func drop(peer: int, now_msec: int) -> int:
	var slot: int = slot_of_peer(peer)
	if slot <= 0:
		return -1
	if sailing:
		seats[slot]["peer"] = 0
		seats[slot]["gone"] = now_msec
	else:
		seats.remove_at(slot)
	return slot


## Throws a player out for the rest of this session. The seat is free at once.
func ban(slot: int) -> void:
	if slot <= 0 or slot >= seats.size():
		return
	var id: String = seats[slot]["id"]
	if not id.is_empty() and not _banned.has(id):
		_banned.append(id)
	seats[slot]["id"] = ""


## Removes the seats nobody came back to, between two voyages.
func prune() -> void:
	for slot: int in range(seats.size() - 1, 0, -1):
		if is_away(slot):
			seats.remove_at(slot)


## The round trip of every seat in milliseconds, as the watch measured it.
func pings(watch: LinkWatch) -> PackedInt32Array:
	var found: PackedInt32Array = PackedInt32Array()
	for seat: Dictionary in seats:
		var at: int = seat["peer"]
		found.append(watch.ping_of(at))
	return found


## What everybody may know, in slot order.
func public_list() -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	for seat: Dictionary in seats:
		list.append({"peer": seat["peer"], "name": seat["name"], "hat": seat["hat"]})
	return list


## Two people of the same name are hard to tell apart: the second one gets a number.
func _free_name(wanted: String, slot: int) -> String:
	var base: String = clean_name(wanted)
	var result: String = base
	for number: int in range(2, MAX_SEATS + 2):
		var taken: bool = false
		for other: int in seats.size():
			taken = taken or (other != slot and seats[other].get("name", "") == result)
		if not taken:
			return result
		result = "%s %d" % [base.left(MAX_NAME - 2), number]
	return result


func _given_up_seat(now_msec: int) -> int:
	for slot: int in range(1, seats.size()):
		var gone: int = seats[slot]["gone"]
		var thrown_out: bool = seats[slot]["id"] == ""
		if is_away(slot) and (thrown_out or now_msec - gone >= RESERVE_MSEC):
			return slot
	return -1


static func _entry(peer: int, id: String, player_name: String, hat: int) -> Dictionary:
	return {
		"peer": peer,
		"id": id,
		"name": clean_name(player_name),
		"hat": clampi(hat, 0, 255),
		"gone": 0
	}


## A name fit for the screen: one line, not too long, never empty.
static func clean_name(raw: String) -> String:
	var cleaned: String = raw.strip_edges().strip_escapes().left(MAX_NAME).strip_edges()
	return cleaned if not cleaned.is_empty() else "?"
