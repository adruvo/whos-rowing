class_name ShopCatalog
extends RefCounted
## What the yard sells between legs: a repair, a spare oar with a duck on it, and the next step of
## each of the two kits aboard (KitDefs). Fixed prices and fixed content: nothing here is random.

const REPAIR: String = "repair"
const SPARE_OAR: String = "spare_oar"
const IDS: PackedStringArray = [
	"racer", "tinker", "fisher", "icebreaker", "circus", "smuggler", "repair", "spare_oar"
]
const REPAIR_COST: int = 40
const SPARE_OAR_COST: int = 130
const REPAIR_AMOUNT: float = 50.0


## What hangs in the yard for a boat with these upgrades: its kits first, then the rest.
static func offers(upgrades: Dictionary) -> PackedStringArray:
	var found: PackedStringArray = KitDefs.packed(upgrades)
	found.append(REPAIR)
	found.append(SPARE_OAR)
	return found


static func count() -> int:
	return IDS.size()


static func index_of(id: String) -> int:
	return IDS.find(id)


static func is_kit(id: String) -> bool:
	return KitDefs.index_of(id) >= 0


static func name_key(id: String) -> String:
	return KitDefs.name_key(id) if is_kit(id) else "SHOP_" + id.to_upper()


## What the next one brings. level: how many the boat has.
static func description_key(id: String, level: int = 0) -> String:
	return KitDefs.step_key(id, level + 1) if is_kit(id) else "SHOP_" + id.to_upper() + "_DESC"


## Price of the next one. level: how many the boat has.
static func cost(id: String, level: int = 0) -> int:
	if is_kit(id):
		return KitDefs.cost(level + 1)
	match id:
		REPAIR:
			return REPAIR_COST
		SPARE_OAR:
			return SPARE_OAR_COST
	return 0


## How many times an item can be bought in one voyage. 0 = any number of times.
static func max_level(id: String) -> int:
	if is_kit(id):
		return KitDefs.STEPS
	return 2 if id == SPARE_OAR else 0


## Why an item cannot be bought, "" when it can. Returns a translation key. free_seats: how many
## seats nobody sits on without spare oars (BoatSpec.free_seats), one more oar needs one.
static func blocked_reason(
	id: String, level: int, coins: int, hull_missing: float, free_seats: int = 2
) -> String:
	if IDS.find(id) < 0:
		return "SHOP_UNKNOWN"
	if is_kit(id) and level <= 0:
		return "SHOP_NOT_PACKED"
	if id == REPAIR and hull_missing <= 0.5:
		return "SHOP_NOT_NEEDED"
	var limit: int = max_level(id)
	if limit > 0 and level >= limit:
		return "SHOP_OWNED"
	if id == SPARE_OAR and level >= free_seats:
		return "SHOP_NO_SEAT"
	if coins < cost(id, level):
		return "SHOP_TOO_EXPENSIVE"
	return ""
