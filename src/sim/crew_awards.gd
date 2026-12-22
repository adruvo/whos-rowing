class_name CrewAwards
extends RefCounted
## The awards after a leg and a voyage: who swam most, who rowed too fast, who kept the beat.
## Mishaps come first, they are what a crew laughs about. Each award goes to one player;
## a player gets a second one only when nobody else is left to get it. The last four are for
## somebody alone and tell what kind of a leg it was, or the metronome would win every time.

enum Award {
	SWIMMER,
	HASTY,
	BRIDGE,
	LIFEGUARD,
	METRONOME,
	ENGINE,
	PORTER,
	TOURIST,
	DUCK_PARENT,
	LIGHT_LOAD,
	SAFE_HANDS,
	SLOW_BOAT,
}

const TITLE_KEYS: Array[String] = [
	"AWARD_SWIMMER",
	"AWARD_HASTY",
	"AWARD_BRIDGE",
	"AWARD_LIFEGUARD",
	"AWARD_METRONOME",
	"AWARD_ENGINE",
	"AWARD_PORTER",
	"AWARD_TOURIST",
	"AWARD_DUCK_PARENT",
	"AWARD_LIGHT_LOAD",
	"AWARD_SAFE_HANDS",
	"AWARD_SLOW_BOAT",
]
const DETAIL_KEYS: Array[String] = [
	"AWARD_SWIMMER_TEXT",
	"AWARD_HASTY_TEXT",
	"AWARD_BRIDGE_TEXT",
	"AWARD_LIFEGUARD_TEXT",
	"AWARD_METRONOME_TEXT",
	"AWARD_ENGINE_TEXT",
	"AWARD_PORTER_TEXT",
	"AWARD_TOURIST_TEXT",
	"AWARD_DUCK_PARENT_TEXT",
	"AWARD_LIGHT_LOAD_TEXT",
	"AWARD_SAFE_HANDS_TEXT",
	"AWARD_SLOW_BOAT_TEXT",
]
const LIMIT: int = 3
## The beat award needs this many own strokes, else two lucky strokes win it.
const BEAT_STROKES: int = 8
## A metronome kept at least this share of its strokes in time.
const BEAT_SHARE: float = 0.5
## A tourist rowed less than this share of the busiest rower.
const TOURIST_SHARE: float = 0.5
## What a leg alone must have had: ducklings, crates left of a full boat, crates all kept, seconds
## (and no early bird bonus).
const PARENT_DUCKLINGS: int = 2
const LIGHT_CRATES: int = 2
const SAFE_CRATES: int = 5
const SLOW_SECONDS: float = 140.0
## Awards on the pay slip of somebody alone: the picture of the rower needs the rest of the room.
const LIMIT_ALONE: int = 2


## Up to LIMIT awards: dictionaries with "award" (Award), "slot" and "count" (a number for
## the detail line, a percentage for the metronome). present: slots that may get one.
static func pick(log: CrewLog, present: PackedInt32Array, limit: int = LIMIT) -> Array[Dictionary]:
	var candidates: Array[Dictionary] = []
	for award: int in Award.size():
		var found: Dictionary = _winner(award, log, present)
		if not found.is_empty():
			candidates.append(found)
	var picked: Array[Dictionary] = []
	var honoured: PackedInt32Array = PackedInt32Array()
	# First pass: one award per player, in the order of the enum.
	for found: Dictionary in candidates:
		var slot: int = found["slot"]
		if picked.size() < limit and not honoured.has(slot):
			picked.append(found)
			honoured.append(slot)
	# Second pass: fill up with the rest, still in order.
	for found: Dictionary in candidates:
		if picked.size() < limit and not picked.has(found):
			picked.append(found)
	picked.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return _rank(a) < _rank(b))
	return picked


## The awards of somebody alone after a leg: one about the leg first, another one each time as
## far as there is a choice, then the best of the usual ones.
static func pick_alone(log: CrewLog, slot: int, leg: LegResult) -> Array[Dictionary]:
	var about: Array[Dictionary] = []
	if leg.ducklings >= PARENT_DUCKLINGS:
		about.append({"award": Award.DUCK_PARENT, "slot": slot, "count": leg.ducklings})
	if leg.loaded > LIGHT_CRATES * 2 and leg.delivered <= LIGHT_CRATES:
		about.append({"award": Award.LIGHT_LOAD, "slot": slot, "count": leg.delivered})
	if leg.delivered >= SAFE_CRATES and leg.delivered == leg.loaded:
		about.append({"award": Award.SAFE_HANDS, "slot": slot, "count": leg.delivered})
	if leg.time_bonus <= 0 and leg.seconds > SLOW_SECONDS:
		about.append({"award": Award.SLOW_BOAT, "slot": slot, "count": roundi(leg.seconds)})
	var picked: Array[Dictionary] = []
	if not about.is_empty():
		picked.append(about[roundi(leg.seconds) % about.size()])
	for found: Dictionary in pick(log, PackedInt32Array([slot])):
		if picked.size() < LIMIT_ALONE:
			picked.append(found)
	return picked


static func _rank(found: Dictionary) -> int:
	var award: int = found["award"]
	return award


## The player who earned one award, {} when nobody did.
static func _winner(award: int, log: CrewLog, present: PackedInt32Array) -> Dictionary:
	var best_slot: int = -1
	var best: float = 0.0
	var shown: int = 0
	for slot: int in present:
		var value: float = _score(award, log, slot, present)
		# Equal scores: the lower slot wins, so every machine picks the same player.
		if value > best:
			best = value
			best_slot = slot
			shown = _shown(award, log, slot)
	if best_slot < 0:
		return {}
	return {"award": award, "slot": best_slot, "count": shown}


## How much a player deserves an award, 0 = not at all.
static func _score(award: int, log: CrewLog, slot: int, present: PackedInt32Array) -> float:
	match award:
		Award.SWIMMER:
			return float(log.count(CrewLog.Stat.SWIMS, slot))
		Award.HASTY:
			return float(log.count(CrewLog.Stat.CRABS, slot))
		Award.BRIDGE:
			return float(log.count(CrewLog.Stat.BONKS, slot))
		Award.LIFEGUARD:
			return float(log.count(CrewLog.Stat.PULLS, slot))
		Award.METRONOME:
			var strokes: int = log.count(CrewLog.Stat.STROKES, slot)
			if strokes < BEAT_STROKES:
				return 0.0
			var share: float = float(log.count(CrewLog.Stat.SYNCED, slot)) / float(strokes)
			return share if share >= BEAT_SHARE else 0.0
		Award.ENGINE:
			return float(log.count(CrewLog.Stat.STROKES, slot)) if present.size() > 1 else 0.0
		Award.PORTER:
			return float(log.count(CrewLog.Stat.CARRIED, slot)) if present.size() > 1 else 0.0
		Award.TOURIST:
			return _tourist(log, slot, present)
	return 0.0


## Only in a crew: fewer strokes than half of the busiest rower. Fewer strokes score higher.
static func _tourist(log: CrewLog, slot: int, present: PackedInt32Array) -> float:
	if present.size() < 2:
		return 0.0
	var most: int = 0
	for other: int in present:
		most = maxi(most, log.count(CrewLog.Stat.STROKES, other))
	var own: int = log.count(CrewLog.Stat.STROKES, slot)
	if most < BEAT_STROKES or float(own) >= float(most) * TOURIST_SHARE:
		return 0.0
	return float(most - own)


static func _shown(award: int, log: CrewLog, slot: int) -> int:
	match award:
		Award.SWIMMER:
			return log.count(CrewLog.Stat.SWIMS, slot)
		Award.HASTY:
			return log.count(CrewLog.Stat.CRABS, slot)
		Award.BRIDGE:
			return log.count(CrewLog.Stat.BONKS, slot)
		Award.LIFEGUARD:
			return log.count(CrewLog.Stat.PULLS, slot)
		Award.METRONOME:
			var strokes: int = maxi(log.count(CrewLog.Stat.STROKES, slot), 1)
			return roundi(100.0 * float(log.count(CrewLog.Stat.SYNCED, slot)) / float(strokes))
		Award.PORTER:
			return log.count(CrewLog.Stat.CARRIED, slot)
	return log.count(CrewLog.Stat.STROKES, slot)
