class_name CrewLog
extends RefCounted
## What each player did on a leg (or a whole voyage): strokes, strokes in time, mishaps and
## help. Ducks are not counted. CrewAwards turns it into the awards after a leg.

enum Stat { STROKES, SYNCED, CRABS, SWIMS, PULLS, BONKS, CARRIED }

const KEYS: Array[String] = ["strokes", "synced", "crabs", "swims", "pulls", "bonks", "carried"]
## More slots than this never come from the network.
const MAX_PLAYERS: int = 8
const MAX_COUNT: int = 1000000

## One PackedInt32Array per Stat, one entry per player slot.
var counts: Array[PackedInt32Array] = []


func _init(players: int = 0) -> void:
	for stat: int in KEYS.size():
		counts.append(PackedInt32Array())
	fit(players)


## Makes room for this many player slots. Existing counts stay.
func fit(players: int) -> void:
	var size: int = clampi(players, 0, MAX_PLAYERS)
	if size <= player_count():
		return
	for stat: int in counts.size():
		counts[stat].resize(size)


func player_count() -> int:
	return counts[0].size()


func add(stat: Stat, slot: int, amount: int = 1) -> void:
	if slot < 0 or slot >= player_count():
		return
	counts[stat][slot] = mini(counts[stat][slot] + amount, MAX_COUNT)


func count(stat: Stat, slot: int) -> int:
	if slot < 0 or slot >= player_count():
		return 0
	return counts[stat][slot]


func is_empty() -> bool:
	for stat: PackedInt32Array in counts:
		for value: int in stat:
			if value > 0:
				return false
	return true


## Who fell in, pulled somebody out, met a bridge or carried a crate (events of CrewSim).
func read(events: Array[SimEvent]) -> void:
	for event: SimEvent in events:
		match event.type:
			SimEvent.Type.SPLASH:
				add(Stat.SWIMS, event.who)
			SimEvent.Type.PULL:
				add(Stat.PULLS, roundi(event.value))
			SimEvent.Type.BONK:
				add(Stat.BONKS, event.who)
			SimEvent.Type.PLACE:
				add(Stat.CARRIED, event.who)


## Adds the counts of another log (a leg to the voyage).
func merge(other: CrewLog) -> void:
	fit(other.player_count())
	for stat: int in counts.size():
		for slot: int in other.player_count():
			add(stat as Stat, slot, other.counts[stat][slot])


func to_dict() -> Dictionary:
	var data: Dictionary = {}
	for stat: int in KEYS.size():
		data[KEYS[stat]] = Array(counts[stat])
	return data


## Reads a log from the voyage state. The bytes come from the network: every list is cut
## to MAX_PLAYERS and every count clamped.
static func from_dict(data: Dictionary) -> CrewLog:
	var players: int = 0
	for key: String in KEYS:
		var raw: Variant = data.get(key, [])
		if raw is Array:
			var list: Array = raw
			players = maxi(players, mini(list.size(), MAX_PLAYERS))
	var log: CrewLog = CrewLog.new(players)
	for stat: int in KEYS.size():
		var raw: Variant = data.get(KEYS[stat], [])
		if not raw is Array:
			continue
		var list: Array = raw
		for slot: int in mini(list.size(), players):
			var value: Variant = list[slot]
			if value is int or value is float:
				var number: float = value
				log.counts[stat][slot] = clampi(int(number), 0, MAX_COUNT)
	return log
