class_name ShopCatalog
extends RefCounted
## Boat parts and silly add-ons sold between legs. They last for one voyage.
## Fixed prices and fixed content: nothing here is random.
##
## The add-ons from pump on each change who does what aboard:
## pump: water runs out by itself, slowly, so the bucket is needed less often. In a hull that leaks
##   (DifficultyDefs) it only keeps up with half of the leak.
## perch: whoever stands at the bow sees through the fog, like the wisp's rower.
## bumpers: hits on the bow cost no hull and bounce the boat off: push off rocks on purpose.
## tiller: whoever stands at the stern and holds back steers with left and right.
## boathook: a person on the deck takes crates out of the water from far away.
## drum: the ducks row on a fixed drum beat and the crew follows the drum, not each other.
## ladder: swimmers are back aboard at once, from anywhere along the hull.
## icebreaker: the bow cuts through floes, and ice costs the hull nothing.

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
	"pump",
	"perch",
	"bumpers",
	"tiller",
	"boathook",
	"drum",
	"ladder",
	"icebreaker",
]
const COSTS: PackedInt32Array = [
	40, 110, 90, 80, 100, 75, 80, 90, 130, 25, 85, 70, 70, 95, 60, 90, 55, 80
]
## How many times an item can be bought in one voyage. 0 = any number of times.
const MAX_LEVELS: PackedInt32Array = [0, 2, 2, 2, 2, 1, 1, 1, 2, 1, 1, 1, 1, 1, 1, 1, 1, 1]
const REPAIR_AMOUNT: float = 50.0

## How many parts the yard recommends, and in which order.
const PICKS: int = 4
## Parts that give somebody something to do come before the ones that only change a number.
const PICK_ORDER: PackedStringArray = [
	"tiller",
	"boathook",
	"drum",
	"perch",
	"bumpers",
	"horn",
	"anchor",
	"icebreaker",
	"pump",
	"ladder",
	"sail",
	"high_rails",
	"grippy_deck",
	"hull_plates",
	"big_blades",
	"keel",
	"spare_oar",
]
## Hull points that must be missing before the repair is recommended.
const PICK_REPAIR_FROM: float = 15.0


## The few parts that help this boat the most right now: what the crew can pay for comes
## first. The rest of the catalog is one press away. river: RiverDefs index, -1 for any;
## parts for fog or ice are only recommended where there is some. free_seats: see blocked_reason.
static func picks(
	levels: Dictionary, coins: int, hull_missing: float, river: int = -1, free_seats: int = 2
) -> PackedStringArray:
	var now: PackedStringArray = PackedStringArray()
	var later: PackedStringArray = PackedStringArray()
	if hull_missing >= PICK_REPAIR_FROM:
		now.append("repair")
	for id: String in PICK_ORDER:
		var level: int = levels.get(id, 0)
		if level >= max_level(id) or not suits(id, river):
			continue
		if id == "spare_oar" and level >= free_seats:
			continue
		if coins >= cost(id):
			now.append(id)
		else:
			later.append(id)
	now.append_array(later)
	return now.slice(0, PICKS)


## Whether a part is worth recommending on a river (-1: any river).
static func suits(id: String, river: int) -> bool:
	if river < 0:
		return true
	match id:
		"perch":
			return _river_has(river, RiverDefs.Seg.FOG)
		"icebreaker":
			return _river_has(river, RiverDefs.Seg.FLOES)
	return true


static func _river_has(river: int, kind: RiverDefs.Seg) -> bool:
	for leg: int in RiverDefs.leg_count(river):
		if RiverDefs.has_segment(river, leg, kind):
			return true
	return false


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


## Why an item cannot be bought, "" when it can. Returns a translation key. free_seats: how many
## seats nobody sits on without spare oars (BoatSpec.free_seats), one more oar needs one.
static func blocked_reason(
	id: String, level: int, coins: int, hull_missing: float, free_seats: int = 2
) -> String:
	if IDS.find(id) < 0:
		return "SHOP_UNKNOWN"
	if id == "repair" and hull_missing <= 0.5:
		return "SHOP_NOT_NEEDED"
	var limit: int = max_level(id)
	if limit > 0 and level >= limit:
		return "SHOP_OWNED"
	if id == "spare_oar" and level >= free_seats:
		return "SHOP_NO_SEAT"
	if coins < cost(id):
		return "SHOP_TOO_EXPENSIVE"
	return ""
