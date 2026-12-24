class_name HatDefs
extends RefCounted
## Hats are the only thing a player keeps between voyages, next to stats. They are earned
## by playing, never bought.

const IDS: PackedStringArray = [
	"none",
	"captain",
	"bucket",
	"duck",
	"cone",
	"chef",
	"crown",
	"pirate",
	"beanie",
	"fez",
	"viking",
	"propeller",
	"sombrero",
	"tophat",
	"beret",
	"lampshade",
	"beekeeper",
	"nest",
	"parrot",
	"snorkel",
	"earmuffs",
	"laurel",
	"wig",
	"disguise",
]
## Profile stat that unlocks the hat ("" = free) and the value it must reach. Each one asks
## for something a crew does, not for hours.
const UNLOCK_STATS: PackedStringArray = [
	"",
	"",
	"",
	"crates_delivered",
	"swims",
	"synced_strokes",
	"voyages_won",
	"voyages_won",
	"delivered_ice",
	"contracts_done",
	"won_wild",
	"falls",
	"best_streak",
	"best_voyage",
	"calls",
	"won_murmur",
	"delivered_honey",
	"delivered_egg",
	"delivered_parrot",
	"swims",
	"won_floes",
	"rivers_won",
	"tickets",
	"tickets",
]
const UNLOCK_VALUES: PackedInt32Array = [
	0, 0, 0, 12, 8, 150, 1, 3, 6, 5, 1, 5, 12, 1200, 80, 1, 6, 6, 4, 25, 1, 6, 4, 12
]
## Hats that need the full game (their goals lie beyond the demo river).
const FULL_GAME_ONLY: PackedStringArray = [
	"pirate",
	"viking",
	"propeller",
	"lampshade",
	"beekeeper",
	"nest",
	"parrot",
	"earmuffs",
	"laurel",
	"beanie",
]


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


## The locked hat that is closest: {"id", "stat", "now", "goal"}, empty when all are on
## the shelf.
static func next_goal(stats: Dictionary, full_game: bool) -> Dictionary:
	var best: Dictionary = {}
	var best_part: float = -1.0
	for index: int in IDS.size():
		var id: String = IDS[index]
		if is_unlocked(id, stats, full_game) or (FULL_GAME_ONLY.has(id) and not full_game):
			continue
		var now: int = stats.get(UNLOCK_STATS[index], 0)
		var part: float = float(now) / float(UNLOCK_VALUES[index])
		if part > best_part:
			best_part = part
			best = {"id": id, "stat": UNLOCK_STATS[index], "now": now, "goal": UNLOCK_VALUES[index]}
	return best


static func unlocked(stats: Dictionary, full_game: bool) -> PackedStringArray:
	var result: PackedStringArray = PackedStringArray()
	for id: String in IDS:
		if is_unlocked(id, stats, full_game):
			result.append(id)
	return result
