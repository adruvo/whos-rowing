class_name CrewWill
extends RefCounted
## What every guest knows in case the captain is gone: who is in the crew, in which order, and
## where each of them can be found. With it any guest can take the helm and give everybody the
## old seat (CrewRoster.inherit). Identities are only in it as keys, see CrewRoster.key_of.

const MAX_BANNED: int = 16

## Counts the captains of this crew. The one who takes the helm counts one up.
var term: int = 1
## Random, the same as long as the crew lives: strangers behind an old address are not our crew.
var token: String = ""
## The port of the first captain. Everybody has a door number of their own to add to it.
var port: int = 0
## The seat of the captain who left it.
var captain: int = 0
var sailing: bool = false
var accepting: bool = true
var banned: PackedStringArray = PackedStringArray()
## Per slot {"name", "hat", "key", "door", "at" (address, "" = unknown), "here": bool}.
var seats: Array[Dictionary] = []


func to_bytes() -> PackedByteArray:
	return var_to_bytes(
		{
			"term": term,
			"token": token,
			"port": port,
			"captain": captain,
			"sailing": sailing,
			"accepting": accepting,
			"banned": banned,
			"seats": seats,
		}
	)


## Null for anything that is no will. Everything in it is checked.
static func read(body: PackedByteArray) -> CrewWill:
	var raw: Variant = bytes_to_var(body)
	if not raw is Dictionary:
		return null
	var data: Dictionary = raw
	var will: CrewWill = CrewWill.new()
	will.term = Loose.number(data, "term")
	will.token = _text(data, "token", 32)
	will.port = clampi(Loose.number(data, "port"), 0, 65535)
	will.sailing = _flag(data, "sailing")
	will.accepting = _flag(data, "accepting")
	var raw_banned: Variant = data.get("banned")
	if raw_banned is PackedStringArray:
		var keys: PackedStringArray = raw_banned
		will.banned = keys.slice(0, MAX_BANNED)
	var raw_seats: Variant = data.get("seats")
	if raw_seats is Array:
		var list: Array = raw_seats
		for entry: Variant in list.slice(0, CrewRoster.MAX_SEATS):
			if entry is Dictionary:
				var seat: Dictionary = entry
				will.seats.append(_seat(seat))
	will.captain = clampi(Loose.number(data, "captain"), 0, maxi(will.seats.size() - 1, 0))
	return will if will.term > 0 and not will.seats.is_empty() else null


func slot_of_key(key: String) -> int:
	for slot: int in seats.size():
		if not key.is_empty() and seats[slot]["key"] == key:
			return slot
	return -1


func is_here(slot: int) -> bool:
	return slot >= 0 and slot < seats.size() and seats[slot]["here"]


## How many guests come before this one when the captain is gone.
func rank_of(slot: int) -> int:
	var before: int = 0
	for other: int in slot:
		before += 1 if is_here(other) and other != captain else 0
	return before


func name_at(slot: int) -> String:
	return str(seats[slot]["name"]) if slot >= 0 and slot < seats.size() else ""


static func _seat(raw: Dictionary) -> Dictionary:
	return {
		"name": CrewRoster.clean_name(_text(raw, "name", 64)),
		"hat": clampi(Loose.number(raw, "hat"), 0, 255),
		"key": _text(raw, "key", 32),
		"door": clampi(Loose.number(raw, "door"), 0, 99),
		"at": _text(raw, "at", 64),
		"here": _flag(raw, "here"),
	}


static func _text(data: Dictionary, key: String, longest: int) -> String:
	var raw: Variant = data.get(key, "")
	var text: String = raw if raw is String else ""
	return text.left(longest)


static func _flag(data: Dictionary, key: String) -> bool:
	var raw: Variant = data.get(key, false)
	return raw if raw is bool else false
