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
