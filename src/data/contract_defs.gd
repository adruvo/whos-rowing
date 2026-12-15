class_name ContractDefs
extends RefCounted
## Contracts the crew can take in the boatyard for the next leg: one extra goal, fixed pay,
## no punishment when it fails. Parallel tables, index = contract. The rules are in Contract.

## quiet: no call and no honk on the river. stern_first: cross the finish backwards.
## no_scratch: the hull takes no hit. polar_dip: everybody swims once. fish_out: take two
## crates out of the water. long_streak: eight strokes in a row in time. scenic: arrive no
## sooner than a third over the par time. anvils: three anvils, all of them arrive.
## fish_market: three crates of fish, two arrive fresh (keep water in the boat).
## bakery: three sacks of flour arrive dry. henhouse: three crates of hens, all arrive.
## wet_feet: arrive with the boat a third full of water. forward_only: no back stroke by a
## person. clean_blades: no oar catches a crab. pirouette: the boat turns a whole circle.
## lookout: somebody stands through the last quarter of the river. floe_free: not one floe
## touched (only where there are floes).
const IDS: PackedStringArray = [
	"fragile",
	"express",
	"dry",
	"full_load",
	"rhythm",
	"zoo",
	"icebox",
	"tower",
	"quiet",
	"stern_first",
	"no_scratch",
	"polar_dip",
	"fish_out",
	"long_streak",
	"scenic",
	"anvils",
	"fish_market",
	"bakery",
	"henhouse",
	"wet_feet",
	"forward_only",
	"clean_blades",
	"pirouette",
	"lookout",
	"floe_free",
]
const REWARDS: PackedInt32Array = [
	90,
	90,
	60,
	110,
	90,
	100,
	100,
	120,
	100,
	130,
	110,
	80,
	90,
	100,
	80,
	110,
	100,
	110,
	110,
	100,
	90,
	80,
	90,
	90,
	120
]
## Crates the client adds to the dock, as a CrateDefs id ("" = none) and how many.
const EXTRA_TYPES: PackedStringArray = [
	"china",
	"",
	"",
	"",
	"",
	"goat",
	"ice",
	"",
	"",
	"",
	"",
	"",
	"",
	"",
	"",
	"anvils",
	"fish",
	"flour",
	"hens",
	"",
	"",
	"",
	"",
	"",
	""
]
const EXTRA_COUNTS: PackedInt32Array = [
	2, 0, 0, 0, 0, 3, 3, 0, 0, 0, 0, 0, 0, 0, 0, 3, 3, 3, 3, 0, 0, 0, 0, 0, 0
]
## First leg of a voyage (0 based) on which a contract may hang on the board. Contracts that
## turn the boat around or empty the deck wait until the crew knows the boat.
const FROM_LEG: PackedInt32Array = [
	1, 1, 1, 1, 1, 1, 1, 1, 1, 2, 1, 2, 2, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1
]
## How many contracts hang on the board.
const OFFERS: int = 2


static func count() -> int:
	return IDS.size()


static func index_of(id: String) -> int:
	return IDS.find(id)


static func name_key(id: String) -> String:
	return "CONTRACT_" + id.to_upper()


static func description_key(id: String) -> String:
	return "CONTRACT_" + id.to_upper() + "_DESC"


static func reward(id: String) -> int:
	var index: int = IDS.find(id)
	return REWARDS[index] if index >= 0 else 0


## Crate type the contract adds, -1 for none.
static func extra_type(id: String) -> int:
	var index: int = IDS.find(id)
	return CrateDefs.index_of(EXTRA_TYPES[index]) if index >= 0 else -1


static func extra_count(id: String) -> int:
	var index: int = IDS.find(id)
	return EXTRA_COUNTS[index] if index >= 0 else 0


## A low bridge sweeps every tower away, so that contract is not offered there.
static func fits(id: String, river: int, leg: int) -> bool:
	var index: int = IDS.find(id)
	if index < 0 or leg < FROM_LEG[index]:
		return false
	if id == "tower":
		return not RiverDefs.has_segment(river, leg, RiverDefs.Seg.BRIDGE)
	if id == "floe_free":
		return RiverDefs.has_segment(river, leg, RiverDefs.Seg.FLOES)
	return true


## What hangs on the board before a leg. The same for everyone with the same seed.
static func offers(river: int, leg: int, seed_value: int) -> PackedStringArray:
	var fitting: Array = []
	for id: String in IDS:
		if fits(id, river, leg):
			fitting.append(id)
	var rng: SimRng = SimRng.new(
		SimRng.seed_from_string("contract/%d/%d/%d" % [seed_value, river, leg])
	)
	rng.shuffle(fitting)
	return PackedStringArray(fitting.slice(0, OFFERS))
