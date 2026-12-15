class_name DifficultyDefs
extends RefCounted
## How hard the river is on the crew. Each step changes what the crew has to do, not only
## numbers. Parallel tables, index = difficulty.
##
## gentle: rocks are soft, the yard mends the whole hull for free, and the ducks steer the
##   boat for the crew (also in the fog). A first evening with friends who never played.
## normal: the game as designed.
## wild: no arrows on the water, so the crew reads the river itself. Rocks bite harder, the
##   yard patches nothing, and a stroke out of rhythm pulls weaker. Pays a quarter more.

enum Level { GENTLE, NORMAL, WILD }

const IDS: PackedStringArray = ["gentle", "normal", "wild"]
const DAMAGE: PackedFloat32Array = [0.55, 1.0, 1.35]
## Part of the hull the boatyard mends for free between legs.
const YARD_HULL: PackedFloat32Array = [1.0, 0.5, 0.0]
## Push of a stroke that nobody matched.
const OFF_BEAT: PackedFloat32Array = [1.0, 1.0, 0.8]
## Arrows on the water that show where the boat goes.
const ARROWS: PackedByteArray = [1, 1, 0]
## Ducks steer the boat even when no person tells them where to go.
const DUCKS_GUIDE: PackedByteArray = [1, 0, 0]
## Added to the speed a crate must hit the rail with to go overboard.
const RAIL_BONUS: PackedFloat32Array = [0.6, 0.0, 0.0]
## Extra pay for a delivered leg, in percent of what it paid.
const BONUS_PERCENT: PackedInt32Array = [0, 0, 25]


static func count() -> int:
	return IDS.size()


static func clamp_level(level: int) -> int:
	return clampi(level, 0, IDS.size() - 1)


static func index_of(id: String) -> int:
	var index: int = IDS.find(id)
	return index if index >= 0 else Level.NORMAL


static func name_key(level: int) -> String:
	return "DIFFICULTY_" + IDS[clamp_level(level)].to_upper()


static func description_key(level: int) -> String:
	return name_key(level) + "_DESC"


static func damage(level: int) -> float:
	return DAMAGE[clamp_level(level)]


static func yard_hull(level: int) -> float:
	return YARD_HULL[clamp_level(level)]


static func off_beat(level: int) -> float:
	return OFF_BEAT[clamp_level(level)]


static func has_arrows(level: int) -> bool:
	return ARROWS[clamp_level(level)] == 1


static func ducks_guide(level: int) -> bool:
	return DUCKS_GUIDE[clamp_level(level)] == 1


static func rail_bonus(level: int) -> float:
	return RAIL_BONUS[clamp_level(level)]


static func bonus(level: int, pay: int) -> int:
	return roundi(float(maxi(pay, 0)) * float(BONUS_PERCENT[clamp_level(level)]) / 100.0)
