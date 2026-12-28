class_name Season
extends RefCounted
## What a player has reached on the map (docs/season.md): the seals of every stage, by id in the
## save file, and what follows from them. Pure functions, nothing is stored here.

## What a crew can go for next, see tonight().
enum Goal { ARRIVE, BIG, WISH, FOLLY, DONE }

## The bits of the stages a crew has rowed and lost: the one after such a stage is open as well.
const LOST: String = "lost"
const OPEN_BEST: String = "open_best"
const WEEK_BEST: String = "week_best"
const WEEK: String = "week"
const MET: String = "met"
## Stretches of the open river since something new was met there.
const DRY: String = "open_dry"


## The seals of a stage (StageDefs.ARRIVED, WISH, FOLLY).
static func seals(saved: Dictionary, stage: int) -> int:
	return Loose.number(saved, StageDefs.IDS[stage]) & 7 if StageDefs.is_stage(stage) else 0


static func has(saved: Dictionary, stage: int, seal: int) -> bool:
	return seals(saved, stage) & seal != 0


## The map with more seals on a stage. The given one is left as it was.
static func with(saved: Dictionary, stage: int, more: int) -> Dictionary:
	var after: Dictionary = saved.duplicate()
	if StageDefs.is_stage(stage):
		after[StageDefs.IDS[stage]] = seals(saved, stage) | (more & 7)
	return after


## Open: the first one, whatever has a seal, what comes after an arrival or a loss, up to `free` the
## stages of the rivers a crew had won before there was a map.
static func is_open(saved: Dictionary, stage: int, full_game: bool = true) -> bool:
	if not StageDefs.is_stage(stage) or not full_game and stage >= StageDefs.IN_DEMO:
		return false
	if stage == 0 or stage < Loose.number(saved, "free") or seals(saved, stage) != 0:
		return true
	return has(saved, stage - 1, StageDefs.ARRIVED) or is_lost(saved, stage - 1)


static func total(saved: Dictionary) -> int:
	var found: int = 0
	for stage: int in StageDefs.count():
		var mine: int = seals(saved, stage)
		for bit: int in StageDefs.SEALS:
			found += 1 if mine & (1 << bit) else 0
	return found


static func most() -> int:
	return StageDefs.count() * StageDefs.SEALS


## The first open stage nobody has arrived on, those that were lost last: a crew sees all of the
## river first and comes back for what it owes. NONE when all are done.
static func next(saved: Dictionary, full_game: bool = true) -> int:
	var owed: int = StageDefs.NONE
	for stage: int in StageDefs.count():
		if not is_open(saved, stage, full_game) or has(saved, stage, StageDefs.ARRIVED):
			continue
		if not is_lost(saved, stage):
			return stage
		owed = stage if owed < 0 else owed
	return owed


## The goal of tonight, x: Goal, y: its stage.
static func tonight(saved: Dictionary, full_game: bool = true) -> Vector2i:
	var ahead: int = next(saved, full_game)
	if ahead >= 0:
		return Vector2i(Goal.BIG if StageDefs.is_big(ahead) else Goal.ARRIVE, ahead)
	for seal: int in [StageDefs.WISH, StageDefs.FOLLY]:
		for stage: int in StageDefs.count():
			if is_open(saved, stage, full_game) and not has(saved, stage, seal):
				return Vector2i(Goal.WISH if seal == StageDefs.WISH else Goal.FOLLY, stage)
	return Vector2i(Goal.DONE, StageDefs.count() - 1)


## The goal of the season: the next big one nobody has beaten, the last one when all are.
static func big_ahead(saved: Dictionary) -> int:
	for stage: int in StageDefs.count():
		if StageDefs.is_big(stage) and not has(saved, stage, StageDefs.ARRIVED):
			return stage
	return StageDefs.count() - 1


## The map of a save file from before there was one: stats as in SaveProfile.stats.
static func from_old(stats: Dictionary) -> Dictionary:
	var free: int = 0
	var wins: int = Loose.number(stats, "voyages_won")
	for stage: int in StageDefs.count():
		# Every won voyage opened one more river.
		var is_won: bool = Loose.number(stats, "won_" + StageDefs.RIVERS[stage]) > 0
		if is_won or StageDefs.river(stage) < wins:
			free = stage + 1
	return {"free": free} if free > 0 else {}


## The map after a stage was lost: the river goes on, only the seal is missing.
static func with_loss(saved: Dictionary, stage: int) -> Dictionary:
	var after: Dictionary = saved.duplicate()
	if StageDefs.is_stage(stage):
		after[LOST] = Loose.number(saved, LOST) | 1 << stage
	return after


static func is_lost(saved: Dictionary, stage: int) -> bool:
	return StageDefs.is_stage(stage) and Loose.number(saved, LOST) & (1 << stage) != 0


## The open river: how many stretches a crew has behind it at most, and in the week given.
static func open_best(saved: Dictionary, week: int = -1) -> int:
	if week < 0:
		return Loose.number(saved, OPEN_BEST)
	return Loose.number(saved, WEEK_BEST) if Loose.number(saved, WEEK) == week else 0


## The pairs of a rule and a big one this crew has rowed (MixCode.pairing), and the visitors.
static func met(saved: Dictionary) -> PackedInt32Array:
	return OpenRun.pairings_in(saved.get(MET))


static func has_open_water(saved: Dictionary, full_game: bool) -> bool:
	var last: int = StageDefs.OPEN_FROM
	var is_met: bool = is_lost(saved, last) or seals(saved, last) != 0
	return full_game and (is_met or Loose.number(saved, "free") > last)


static func with_open(
	saved: Dictionary, behind: int, week: int, pairings: PackedInt32Array, dry: int = 0
) -> Dictionary:
	var after: Dictionary = saved.duplicate()
	after[OPEN_BEST] = maxi(open_best(saved), behind)
	if week >= 0:
		after[WEEK_BEST] = maxi(open_best(saved, week), behind)
		after[WEEK] = week
	else:
		after[DRY] = dry
	var all: PackedInt32Array = met(saved)
	for one: int in pairings:
		if not all.has(one):
			all.append(one)
	after[MET] = Array(all)
	return after


## What a save file or another machine says, without what this build does not know.
static func clean(raw: Dictionary) -> Dictionary:
	var saved: Dictionary = {}
	for id: String in StageDefs.IDS:
		var mine: int = Loose.number(raw, id) & 7
		if mine != 0:
			saved[id] = mine
	var free: int = clampi(Loose.number(raw, "free"), 0, StageDefs.count())
	if free > 0:
		saved["free"] = free
	var lost: int = Loose.number(raw, LOST) & ((1 << StageDefs.count()) - 1)
	if lost > 0:
		saved[LOST] = lost
	for key: String in [OPEN_BEST, WEEK_BEST, WEEK, DRY]:
		if Loose.number(raw, key) > 0:
			saved[key] = Loose.number(raw, key)
	if not met(raw).is_empty():
		saved[MET] = Array(met(raw))
	if Loose.number(raw, Harbour.HAD) > 0:
		saved[Harbour.HAD] = 1
	return saved
