class_name CosmeticDefs
extends RefCounted
## Things to show off, next to the hats: the paint of the boat and the pennant at its stern.
## Earned by playing, never sold, nothing random. The captain's choice is the crew's boat.
## Parallel tables per kind, index = item. The first item of a kind is always there.

enum Kind { HAT, PAINT, PENNANT }

const PAINTS: PackedStringArray = [
	"classic",
	"mint",
	"sunset",
	"navy",
	"candy",
	"lemon",
	"forest",
	"frost",
	"storm",
	"royal",
	"copper",
	"lagoon",
]
const PAINT_STATS: PackedStringArray = [
	"",
	"delivered_fish",
	"legs_delivered",
	"won_barge",
	"synced_strokes",
	"crates_delivered",
	"won_gravel",
	"floe_hits",
	"won_thunder",
	"best_voyage",
	"won_shell",
	"won_whirls",
]
const PAINT_VALUES: PackedInt32Array = [0, 6, 20, 1, 600, 150, 1, 20, 1, 2000, 1, 1]
## Paint and trim per paint as one flat list. The classic paint keeps each hull's own.
const PAINT_COLORS: PackedColorArray = [
	Color(0.0, 0.0, 0.0, 0.0),
	Color(0.0, 0.0, 0.0, 0.0),
	Color("8fd6b4"),
	Color("f6f1e1"),
	Color("ff7b54"),
	Color("ffd56b"),
	Color("25427a"),
	Color("f2f2f2"),
	Color("ff8fb1"),
	Color("ffffff"),
	Color("ffd23f"),
	Color("3a3a3a"),
	Color("3f7d4e"),
	Color("e8d8a8"),
	Color("bfe3f2"),
	Color("ffffff"),
	Color("4b5563"),
	Color("ffc93c"),
	Color("6a4c93"),
	Color("ffd700"),
	Color("b5653a"),
	Color("2f2f2f"),
	Color("2a9d8f"),
	Color("e9c46a"),
]
## The pattern each paint draws along the hull below the rail (BoatLivery), in the trim color.
const PAINT_PATTERNS: PackedStringArray = [
	"plain",
	"waves",
	"bands",
	"pinstripe",
	"dots",
	"checker",
	"chevrons",
	"flakes",
	"zigzag",
	"stars",
	"rivets",
	"waves",
]
const PENNANTS: PackedStringArray = [
	"none", "stripes", "duck", "skull", "star", "checker", "waves", "auntie"
]
const PENNANT_STATS: PackedStringArray = [
	"",
	"voyages_won",
	"delivered_ducks",
	"won_raft",
	"daily_done",
	"contract_kinds",
	"tide",
	"auntie"
]
const PENNANT_VALUES: PackedInt32Array = [0, 2, 30, 1, 3, 12, 3, 1]


static func ids(kind: Kind) -> PackedStringArray:
	match kind:
		Kind.PAINT:
			return PAINTS
		Kind.PENNANT:
			return PENNANTS
	return HatDefs.IDS


static func count(kind: Kind) -> int:
	return ids(kind).size()


## All kinds together: the forty one things a crew can earn to wear and fly.
static func total() -> int:
	return HatDefs.count() + PAINTS.size() + PENNANTS.size()


static func name_key(kind: Kind, id: String) -> String:
	match kind:
		Kind.PAINT:
			return "PAINT_" + id.to_upper()
		Kind.PENNANT:
			return "PENNANT_" + id.to_upper()
	return HatDefs.name_key(id)


static func stat_of(kind: Kind, index: int) -> String:
	match kind:
		Kind.PAINT:
			return PAINT_STATS[index]
		Kind.PENNANT:
			return PENNANT_STATS[index]
	return HatDefs.UNLOCK_STATS[index]


static func goal_of(kind: Kind, index: int) -> int:
	match kind:
		Kind.PAINT:
			return PAINT_VALUES[index]
		Kind.PENNANT:
			return PENNANT_VALUES[index]
	return HatDefs.UNLOCK_VALUES[index]


## Paints and pennants past the first need the full game, hats say so themselves.
static func needs_full_game(kind: Kind, id: String) -> bool:
	if kind == Kind.HAT:
		return HatDefs.FULL_GAME_ONLY.has(id)
	return ids(kind).find(id) > 0


static func is_unlocked(kind: Kind, id: String, stats: Dictionary, full_game: bool) -> bool:
	var index: int = ids(kind).find(id)
	if index < 0:
		return false
	if index == 0:
		return true
	if needs_full_game(kind, id) and not full_game:
		return false
	var stat: String = stat_of(kind, index)
	return stat.is_empty() or Loose.number(stats, stat) >= goal_of(kind, index)


static func unlocked(kind: Kind, stats: Dictionary, full_game: bool) -> PackedStringArray:
	var result: PackedStringArray = PackedStringArray()
	for id: String in ids(kind):
		if is_unlocked(kind, id, stats, full_game):
			result.append(id)
	return result


## What a voyage opened: {"kind", "id"} for every item unlocked in after but not in before.
static func fresh(before: Dictionary, after: Dictionary, full_game: bool) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for kind: int in Kind.size():
		var which: Kind = kind as Kind
		for id: String in ids(which):
			if (
				is_unlocked(which, id, after, full_game)
				and not is_unlocked(which, id, before, full_game)
			):
				result.append({"kind": which, "id": id})
	return result


## The locked item that is closest, of any kind: {"kind", "id", "stat", "now", "goal"}, empty
## when everything is earned. Ties go to the earlier kind and item. only: one Kind, -1 for all.
static func next_goal(stats: Dictionary, full_game: bool, only: int = -1) -> Dictionary:
	var best: Dictionary = {}
	var best_part: float = -1.0
	for kind: int in Kind.size():
		if only >= 0 and kind != only:
			continue
		var which: Kind = kind as Kind
		var list: PackedStringArray = ids(which)
		for index: int in list.size():
			var id: String = list[index]
			if is_unlocked(which, id, stats, full_game):
				continue
			if needs_full_game(which, id) and not full_game:
				continue
			var now: int = Loose.number(stats, stat_of(which, index))
			var part: float = float(now) / float(maxi(goal_of(which, index), 1))
			if part > best_part:
				best_part = part
				best = {
					"kind": which,
					"id": id,
					"stat": stat_of(which, index),
					"now": now,
					"goal": goal_of(which, index),
				}
	return best


## Paint and trim of a paint for a hull: the classic paint is the hull's own.
static func paint_colors(id: String, hull_paint: Color, hull_trim: Color) -> PackedColorArray:
	var index: int = maxi(PAINTS.find(id), 0)
	if index == 0:
		return PackedColorArray([hull_paint, hull_trim])
	return PackedColorArray([PAINT_COLORS[index * 2], PAINT_COLORS[index * 2 + 1]])


## The hull pattern of a paint, "plain" for an unknown one.
static func paint_pattern(id: String) -> String:
	return PAINT_PATTERNS[maxi(PAINTS.find(id), 0)]


static func paint_or_default(id: String) -> String:
	return id if PAINTS.has(id) else PAINTS[0]


static func pennant_or_default(id: String) -> String:
	return id if PENNANTS.has(id) else PENNANTS[0]
