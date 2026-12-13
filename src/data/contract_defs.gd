class_name ContractDefs
extends RefCounted
## Contracts the crew can take in the boatyard for the next leg: one extra goal, fixed pay,
## no punishment when it fails. Parallel tables, index = contract. The rules are in Contract.

const IDS: PackedStringArray = [
	"fragile", "express", "dry", "full_load", "rhythm", "zoo", "icebox", "tower"
]
const REWARDS: PackedInt32Array = [90, 90, 60, 110, 90, 100, 100, 120]
## Crates the client adds to the dock, as a CrateDefs id ("" = none) and how many.
const EXTRA_TYPES: PackedStringArray = ["china", "", "", "", "", "goat", "ice", ""]
const EXTRA_COUNTS: PackedInt32Array = [2, 0, 0, 0, 0, 3, 3, 0]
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
	if id == "tower":
		return not RiverDefs.has_segment(river, leg, RiverDefs.Seg.BRIDGE)
	return IDS.has(id)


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
