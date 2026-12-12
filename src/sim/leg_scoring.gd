class_name LegScoring
extends RefCounted
## Turns the state at the end of a leg into coins.

const TIME_COINS_PER_SECOND: float = 1.5
const TIME_BONUS_CAP: int = 60
const SYNC_COINS: int = 1
const SYNC_BONUS_CAP: int = 80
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
	synced: int,
	swims: int
) -> LegResult:
	var result: LegResult = LegResult.new()
	result.outcome = outcome
	result.loaded = loaded
	result.seconds = seconds
	result.synced = synced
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
	result.sync_bonus = mini(synced * SYNC_COINS, SYNC_BONUS_CAP)
	result.dry_bonus = DRY_BONUS if swims == 0 else 0
	return result
