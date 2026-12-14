class_name ShopCatalog
extends RefCounted
## Boat parts and silly add-ons sold between legs. They last for one voyage.
## Fixed prices and fixed content: nothing here is random.

const IDS: PackedStringArray = [
	"repair",
	"hull_plates",
	"high_rails",
	"grippy_deck",
	"big_blades",
	"keel",
	"anchor",
	"sail",
	"spare_oar",
	"horn",
]
const COSTS: PackedInt32Array = [40, 110, 90, 80, 100, 75, 80, 90, 130, 25]
## How many times an item can be bought in one voyage. 0 = any number of times.
const MAX_LEVELS: PackedInt32Array = [0, 2, 2, 2, 2, 1, 1, 1, 2, 1]
const REPAIR_AMOUNT: float = 50.0

## How many parts the yard recommends, and in which order.
const PICKS: int = 4
const PICK_ORDER: PackedStringArray = [
	"high_rails",
	"grippy_deck",
	"hull_plates",
	"big_blades",
	"horn",
	"keel",
	"spare_oar",
	"sail",
	"anchor",
]
## Hull points that must be missing before the repair is recommended.
const PICK_REPAIR_FROM: float = 15.0


## The few parts that help this boat the most right now: what the crew can pay for comes
## first. The rest of the catalog is one press away.
static func picks(levels: Dictionary, coins: int, hull_missing: float) -> PackedStringArray:
	var now: PackedStringArray = PackedStringArray()
	var later: PackedStringArray = PackedStringArray()
	if hull_missing >= PICK_REPAIR_FROM:
		now.append("repair")
	for id: String in PICK_ORDER:
		var level: int = levels.get(id, 0)
		if level >= max_level(id):
			continue
		if coins >= cost(id):
			now.append(id)
		else:
			later.append(id)
	now.append_array(later)
	return now.slice(0, PICKS)


static func count() -> int:
	return IDS.size()


static func index_of(id: String) -> int:
	return IDS.find(id)


static func name_key(id: String) -> String:
	return "SHOP_" + id.to_upper()


static func description_key(id: String) -> String:
	return "SHOP_" + id.to_upper() + "_DESC"


static func cost(id: String) -> int:
	var index: int = IDS.find(id)
	return COSTS[index] if index >= 0 else 0


static func max_level(id: String) -> int:
	var index: int = IDS.find(id)
	return MAX_LEVELS[index] if index >= 0 else 0


## Why an item cannot be bought, "" when it can. Returns a translation key.
static func blocked_reason(id: String, level: int, coins: int, hull_missing: float) -> String:
	if IDS.find(id) < 0:
		return "SHOP_UNKNOWN"
	if id == "repair" and hull_missing <= 0.5:
		return "SHOP_NOT_NEEDED"
	var limit: int = max_level(id)
	if limit > 0 and level >= limit:
		return "SHOP_OWNED"
	if coins < cost(id):
		return "SHOP_TOO_EXPENSIVE"
	return ""
