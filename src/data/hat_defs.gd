class_name HatDefs
extends RefCounted
## Hats are the only thing a player keeps between voyages, next to stats. They are earned
## by playing, never bought.

const IDS: PackedStringArray = [
	"none", "captain", "bucket", "duck", "cone", "chef", "crown", "pirate"
]
## Profile stat that unlocks the hat ("" = free) and the value it must reach.
const UNLOCK_STATS: PackedStringArray = [
	"", "", "", "crates_delivered", "swims", "synced_strokes", "voyages_won", "voyages_won"
]
const UNLOCK_VALUES: PackedInt32Array = [0, 0, 0, 12, 8, 150, 1, 3]
## Hats that need the full game.
const FULL_GAME_ONLY: PackedStringArray = ["pirate"]


static func count() -> int:
	return IDS.size()


static func name_key(id: String) -> String:
	return "HAT_" + id.to_upper()


static func index_of(id: String) -> int:
	return maxi(IDS.find(id), 0)


## True when the stats (stat name to value) reach the hat's goal.
static func is_unlocked(id: String, stats: Dictionary, full_game: bool) -> bool:
	var index: int = IDS.find(id)
	if index < 0:
		return false
	if FULL_GAME_ONLY.has(id) and not full_game:
		return false
	var stat: String = UNLOCK_STATS[index]
	if stat.is_empty():
		return true
	var raw: Variant = stats.get(stat, 0)
	var value: int = 0
	if raw is int or raw is float:
		var number: float = raw
		value = int(number)
	return value >= UNLOCK_VALUES[index]


static func unlocked(stats: Dictionary, full_game: bool) -> PackedStringArray:
	var result: PackedStringArray = PackedStringArray()
	for id: String in IDS:
		if is_unlocked(id, stats, full_game):
			result.append(id)
	return result
