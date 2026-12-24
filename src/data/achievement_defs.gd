class_name AchievementDefs
extends RefCounted
## The logbook: forty things a crew can do. Every entry is one lifetime stat (SaveProfile.stats)
## reaching a value, so an achievement is never lost and needs no own save. Parallel tables,
## index = achievement. The Steam name is the id in capitals; nothing is sent to Steam while
## the app id is the test app (the platform layer refuses).

const IDS: PackedStringArray = [
	"first_leg",
	"first_voyage",
	"ten_voyages",
	"crew_of_four",
	"crates_100",
	"crates_500",
	"sync_200",
	"sync_2000",
	"streak_8",
	"streak_20",
	"crabs_25",
	"swims_10",
	"pulls_5",
	"fished_10",
	"honks_100",
	"calls_50",
	"falls_10",
	"bumps_500",
	"cracks_50",
	"clean_legs_5",
	"full_loads_10",
	"contracts_1",
	"contracts_25",
	"contract_kinds",
	"won_mellow",
	"won_murmur",
	"won_gravel",
	"won_thunder",
	"rivers_all",
	"won_gentle",
	"won_wild",
	"wild_5",
	"won_tub",
	"won_barge",
	"daily_1",
	"daily_7",
	"goats_10",
	"ice_10",
	"eggs_10",
	"best_1500",
]
const STATS: PackedStringArray = [
	"legs_delivered",
	"voyages_won",
	"voyages_won",
	"crew_of_four",
	"crates_delivered",
	"crates_delivered",
	"synced_strokes",
	"synced_strokes",
	"best_streak",
	"best_streak",
	"crabs",
	"swims",
	"pulls",
	"fished",
	"honks",
	"calls",
	"falls",
	"bumps",
	"cracks",
	"clean_legs",
	"full_loads",
	"contracts_done",
	"contracts_done",
	"contract_kinds",
	"won_mellow",
	"won_murmur",
	"won_gravel",
	"won_thunder",
	"rivers_won",
	"won_gentle",
	"won_wild",
	"won_wild",
	"won_tub",
	"won_barge",
	"daily_done",
	"daily_done",
	"delivered_goat",
	"delivered_ice",
	"delivered_egg",
	"best_voyage",
]
const GOALS: PackedInt32Array = [
	1,
	1,
	10,
	1,
	100,
	500,
	200,
	2000,
	8,
	20,
	25,
	10,
	5,
	10,
	100,
	50,
	10,
	500,
	50,
	5,
	10,
	1,
	25,
	25,
	1,
	1,
	1,
	1,
	6,
	1,
	1,
	5,
	1,
	1,
	1,
	7,
	10,
	10,
	10,
	1500,
]
## Stats that keep the highest value instead of adding up.
const MAX_STATS: PackedStringArray = ["best_streak", "best_voyage", "tide"]


static func count() -> int:
	return IDS.size()


static func index_of(id: String) -> int:
	return IDS.find(id)


static func name_key(id: String) -> String:
	return "ACH_" + id.to_upper()


static func description_key(id: String) -> String:
	return "ACH_" + id.to_upper() + "_DESC"


static func steam_name(id: String) -> String:
	return id.to_upper()


static func goal(id: String) -> int:
	var index: int = IDS.find(id)
	return GOALS[index] if index >= 0 else 0


static func stat(id: String) -> String:
	var index: int = IDS.find(id)
	return STATS[index] if index >= 0 else ""


## How far the stats are: the value of the stat, at most the goal.
static func progress(id: String, stats: Dictionary) -> int:
	return mini(Loose.number(stats, stat(id)), goal(id))


## True when only the full game can earn the entry, by the rules of the demo: its one river and
## first legs (RiverDefs.DEMO_RIVERS, DEMO_LEGS), the dinghy (HullDefs) and the crates of
## those legs (CrateDefs.weights).
static func needs_full_game(id: String) -> bool:
	var key: String = stat(id)
	# Every river, and every kind of contract (fish, flour, hens and floes never reach the demo).
	if key == "rivers_won" or key == "contract_kinds":
		return true
	if key == "falls":
		return not _demo_has(RiverDefs.Seg.FALLS)
	if key.begins_with("won_"):
		var what: String = key.substr(4)
		var river: int = RiverDefs.IDS.find(what)
		if river >= 0:
			return not RiverDefs.is_in_demo(river)
		if HullDefs.IDS.has(what):
			return not HullDefs.is_unlocked(what, {}, false)
		return false
	if key.begins_with("delivered_"):
		var type: int = CrateDefs.IDS.find(key.substr(10))
		return type >= 0 and not _demo_carries(type)
	return false


static func _demo_has(kind: RiverDefs.Seg) -> bool:
	for river: int in RiverDefs.DEMO_RIVERS:
		for leg: int in RiverDefs.DEMO_LEGS:
			if RiverDefs.has_segment(river, leg, kind):
				return true
	return false


static func _demo_carries(type: int) -> bool:
	for river: int in RiverDefs.DEMO_RIVERS:
		for leg: int in RiverDefs.DEMO_LEGS:
			if CrateDefs.weights(river, leg)[type] > 0.0:
				return true
	return false


static func is_unlocked(id: String, stats: Dictionary) -> bool:
	return IDS.has(id) and Loose.number(stats, stat(id)) >= goal(id)


static func unlocked(stats: Dictionary) -> PackedStringArray:
	var result: PackedStringArray = PackedStringArray()
	for id: String in IDS:
		if is_unlocked(id, stats):
			result.append(id)
	return result


## Achievements that are unlocked in after and were not in before.
static func fresh(before: Dictionary, after: Dictionary) -> PackedStringArray:
	var result: PackedStringArray = PackedStringArray()
	for id: String in IDS:
		if is_unlocked(id, after) and not is_unlocked(id, before):
			result.append(id)
	return result
