class_name CrateDefs
extends RefCounted
## Cargo crate types. Parallel typed tables, index = crate type.

## What a crate does on its own. The rules are in CargoLife.
## ROLLS: hardly any friction, cracks what it hits. HOPS: gets bored and jumps. FIZZY: every
## knock adds pressure. MELTS: gets smaller and wets the deck. COLD: wants company.
## WET: live fish, want water in the boat. DRY: flour, spoils when the boat is wet.
## MIMIC: a parrot that shouts the last call again, and the ducks obey it.
## FLUTTERS: hens, a spinning boat makes them flap off the deck. STICKY: honey, crates next
## to it hardly slide.
enum Nature { PLAIN, ROLLS, HOPS, FIZZY, MELTS, COLD, WET, DRY, MIMIC, FLUTTERS, STICKY }

const IDS: PackedStringArray = [
	"ducks",
	"china",
	"anvils",
	"socks",
	"pickles",
	"fireworks",
	"bees",
	"soup",
	"bowling",
	"goat",
	"soda",
	"ice",
	"egg",
	"fish",
	"flour",
	"parrot",
	"hens",
	"honey",
]
## Coins paid for a crate delivered in perfect condition.
const VALUES: PackedInt32Array = [
	20, 44, 30, 12, 18, 38, 28, 24, 46, 52, 48, 60, 66, 54, 40, 58, 50, 22
]
## Fragile crates lose condition on every hard knock.
const FRAGILE: PackedByteArray = [0, 1, 0, 0, 1, 1, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0]
## Kilograms added to the boat.
const MASS: PackedFloat32Array = [
	8.0,
	20.0,
	70.0,
	5.0,
	18.0,
	14.0,
	9.0,
	16.0,
	46.0,
	30.0,
	18.0,
	34.0,
	12.0,
	22.0,
	25.0,
	6.0,
	14.0,
	40.0
]
## Multiplier of deck friction. Anvils barely move, ducks slide.
const GRIP: PackedFloat32Array = [
	0.75, 1.0, 1.9, 1.0, 1.0, 0.9, 1.0, 0.85, 0.2, 1.25, 1.0, 0.55, 0.9, 0.7, 1.1, 1.0, 1.1, 2.2
]
const NATURES: PackedByteArray = [
	Nature.PLAIN,
	Nature.PLAIN,
	Nature.PLAIN,
	Nature.PLAIN,
	Nature.PLAIN,
	Nature.PLAIN,
	Nature.PLAIN,
	Nature.PLAIN,
	Nature.ROLLS,
	Nature.HOPS,
	Nature.FIZZY,
	Nature.MELTS,
	Nature.COLD,
	Nature.WET,
	Nature.DRY,
	Nature.MIMIC,
	Nature.FLUTTERS,
	Nature.STICKY,
]
## How often the type shows up at a dock.
const WEIGHTS: PackedFloat32Array = [
	1.2, 0.8, 0.7, 1.2, 1.0, 0.6, 0.8, 0.8, 0.8, 0.8, 0.7, 0.7, 0.7, 0.6, 0.6, 0.5, 0.6, 0.5
]
## First leg of the first river (counted over all rivers, four per river) with the type.
## New kinds arrive one at a time so each gets its own moment.
const FROM_LEG: PackedInt32Array = [0, 0, 0, 0, 0, 0, 0, 0, 1, 2, 2, 3, 4, 5, 6, 9, 13, 7]
const COLORS: PackedColorArray = [
	Color("ffd23f"),
	Color("f4f1de"),
	Color("6c757d"),
	Color("e07a5f"),
	Color("81b29a"),
	Color("ef476f"),
	Color("f2a541"),
	Color("c98bdb"),
	Color("3d5a98"),
	Color("b98d5f"),
	Color("ff5a4f"),
	Color("a9e4f5"),
	Color("f7ead0"),
	Color("5fa8d3"),
	Color("efe6d2"),
	Color("2ec27e"),
	Color("d9603b"),
	Color("f5a623"),
]
const CONDITION_FLOOR: float = 0.25
const CRACK_STEP: float = 0.25


static func count() -> int:
	return IDS.size()


static func index_of(id: String) -> int:
	return IDS.find(id)


static func label_key(type: int) -> String:
	return "CRATE_" + IDS[clampi(type, 0, IDS.size() - 1)].to_upper()


static func is_fragile(type: int) -> bool:
	return FRAGILE[clampi(type, 0, IDS.size() - 1)] == 1


static func nature(type: int) -> Nature:
	return NATURES[clampi(type, 0, IDS.size() - 1)] as Nature


## How often each type shows up on a leg. Types that come later have weight 0.
static func weights(river: int, leg: int) -> PackedFloat32Array:
	var at: int = river * RiverDefs.LEGS_PER_RIVER + leg
	var result: PackedFloat32Array = WEIGHTS.duplicate()
	for type: int in result.size():
		if FROM_LEG[type] > at:
			result[type] = 0.0
	return result


## Coins for one crate in the given condition (1 = perfect).
static func payout(type: int, condition: float) -> int:
	var value: int = VALUES[clampi(type, 0, IDS.size() - 1)]
	return roundi(float(value) * clampf(condition, 0.0, 1.0))
