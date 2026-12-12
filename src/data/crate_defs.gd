class_name CrateDefs
extends RefCounted
## Cargo crate types. Parallel typed tables, index = crate type.

const IDS: PackedStringArray = [
	"ducks", "china", "anvils", "socks", "pickles", "fireworks", "bees", "soup"
]
## Coins paid for a crate delivered in perfect condition.
const VALUES: PackedInt32Array = [20, 44, 30, 12, 18, 38, 28, 24]
## Fragile crates lose condition on every hard knock.
const FRAGILE: PackedByteArray = [0, 1, 0, 0, 1, 1, 0, 1]
## Kilograms added to the boat.
const MASS: PackedFloat32Array = [8.0, 20.0, 70.0, 5.0, 18.0, 14.0, 9.0, 16.0]
## Multiplier of deck friction. Anvils barely move, ducks slide.
const GRIP: PackedFloat32Array = [0.75, 1.0, 1.9, 1.0, 1.0, 0.9, 1.0, 0.85]
## How often the type shows up at a dock.
const WEIGHTS: PackedFloat32Array = [1.2, 0.8, 0.7, 1.2, 1.0, 0.6, 0.8, 0.8]
const COLORS: PackedColorArray = [
	Color("ffd23f"),
	Color("f4f1de"),
	Color("6c757d"),
	Color("e07a5f"),
	Color("81b29a"),
	Color("ef476f"),
	Color("f2a541"),
	Color("c98bdb"),
]
const CONDITION_FLOOR: float = 0.25
const CRACK_STEP: float = 0.25


static func count() -> int:
	return IDS.size()


static func label_key(type: int) -> String:
	return "CRATE_" + IDS[clampi(type, 0, IDS.size() - 1)].to_upper()


static func is_fragile(type: int) -> bool:
	return FRAGILE[clampi(type, 0, IDS.size() - 1)] == 1


## Coins for one crate in the given condition (1 = perfect).
static func payout(type: int, condition: float) -> int:
	var value: int = VALUES[clampi(type, 0, IDS.size() - 1)]
	return roundi(float(value) * clampf(condition, 0.0, 1.0))
