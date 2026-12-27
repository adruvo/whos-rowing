class_name LegScoring
extends RefCounted
## Turns the state at the end of a leg into coins.

const TIME_COINS_PER_SECOND: float = 1.5
const TIME_BONUS_CAP: int = 60
const SYNC_BONUS_CAP: int = 90
## The sync bonus grows from this share of strokes in sync to SYNC_SHARE_FULL.
const SYNC_SHARE_FROM: float = 0.3
const SYNC_SHARE_FULL: float = 0.95
## Fewer strokes than this are luck, not rhythm.
const SYNC_MIN_STROKES: int = 20
const DRY_BONUS: int = 20
## Reference speed for the par time, meters per second.
const PAR_SPEED: float = 3.7


static func par_seconds(river_length: float) -> float:
	return river_length / PAR_SPEED


## The pay slip of a leg that is over.
static func of(leg: LegSim) -> LegResult:
	var types: PackedInt32Array = PackedInt32Array()
	var conditions: PackedFloat32Array = PackedFloat32Array()
	for crate: CrateState in leg.cargo.crates:
		if crate.is_aboard():
			types.append(crate.type)
			conditions.append(crate.condition)
	var scored: LegResult = compute(
		leg.outcome,
		types,
		conditions,
		maxi(leg.loaded, types.size()),
		float(leg.river_ticks) / float(LegSim.TICKS_PER_SECOND),
		par_seconds(leg.river.length),
		leg.rhythm,
		leg.crew.total_swims()
	)
	if leg.spec.has_drum:
		# The drum has the rhythm, not the crew.
		scored.sync_bonus /= 3
	scored.contract = leg.contract
	scored.needed = StageRules.needed(
		leg.river.stage, leg.difficulty, leg.cargo.from_dock(), leg.crew.active_count()
	)
	if scored.outcome == LegResult.Outcome.DELIVERED:
		scored.delivered = StageRules.arrived(leg)
	if scored.is_success():
		scored.mail_pay = leg.mail.earned + StageRules.lunch_pay(leg)
		scored.ducklings = Ducklings.count(leg.ducklings)
		scored.deeds = leg.deeds.count
		scored.contract_pay = Contract.pay(leg.contract, leg)
		scored.cargo_pay += leg.kits.extra(leg)
		scored.bonus_pay = DifficultyDefs.bonus(leg.difficulty, scored.total())
	return scored


## types and conditions describe the crates still aboard at the finish.
static func compute(
	outcome: LegResult.Outcome,
	types: PackedInt32Array,
	conditions: PackedFloat32Array,
	loaded: int,
	seconds: float,
	par: float,
	rhythm: RhythmMeter,
	swims: int
) -> LegResult:
	var result: LegResult = LegResult.new()
	result.outcome = outcome
	result.loaded = loaded
	result.seconds = seconds
	result.synced = rhythm.synced_total
	result.swims = swims
	if outcome != LegResult.Outcome.DELIVERED:
		return result
	result.delivered = types.size()
	for index: int in types.size():
		result.cargo_pay += CrateDefs.payout(types[index], conditions[index])
	if result.delivered == 0:
		return result
	var early: float = maxf(par - seconds, 0.0)
	result.time_bonus = mini(roundi(early * TIME_COINS_PER_SECOND), TIME_BONUS_CAP)
	result.sync_bonus = sync_bonus(rhythm.synced_total, rhythm.strokes_total)
	result.dry_bonus = DRY_BONUS if swims == 0 else 0
	return result


## synced counts pairs, strokes single strokes.
static func sync_bonus(synced: int, strokes: int) -> int:
	if strokes < SYNC_MIN_STROKES:
		return 0
	var share: float = float(synced * 2) / float(strokes)
	var part: float = clampf(inverse_lerp(SYNC_SHARE_FROM, SYNC_SHARE_FULL, share), 0.0, 1.0)
	return roundi(part * float(SYNC_BONUS_CAP))


## What this leg adds to the lifetime stats (SaveProfile.add_stats). Kinds of crates that
## arrived count under "delivered_<id>".
static func tally(leg: LegSim) -> Dictionary:
	var counts: Dictionary = {
		"legs_delivered": 1 if leg.outcome == LegResult.Outcome.DELIVERED else 0,
		"falls": leg.falls,
		"crabs": leg.crabs,
		"bumps": leg.bumps,
		"cracks": leg.cracks,
		"pulls": leg.pulls,
		"fished": leg.crew.fished,
		"honks": leg.honks,
		"calls": leg.calls,
		"best_streak": leg.rhythm.best_streak,
		"tips": leg.tips,
		"floe_hits": leg.floe_hits,
	}
	if leg.outcome == LegResult.Outcome.DELIVERED:
		for crate: CrateState in leg.cargo.crates:
			if crate.is_aboard():
				var key: String = "delivered_" + CrateDefs.IDS[crate.type]
				counts[key] = Loose.number(counts, key) + 1
		if leg.cargo.aboard_count() >= leg.cargo.from_dock():
			counts["full_loads"] = 1
		if leg.hull_lost <= 0.0:
			counts["clean_legs"] = 1
	return counts
