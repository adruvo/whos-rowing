class_name HullDefs
extends RefCounted
## Boats the crew can pick before a voyage. Each one rows in its own way; none is simply
## better. Parallel tables, index = hull. BoatSpec turns them into numbers.
##
## dinghy: the boat everybody knows.
## tub: round and deep. Every single stroke turns it, so it dodges on the spot but only goes
##   straight when both sides pull together. Rocks spin it more than they hurt it, crates sit
##   deep and slide less.
## barge: long, heavy and flat. Strokes hardly turn it at all; it is steered by holding an
##   oar in the water (a brace), early. It glides far, takes a beating and its flat deck
##   lets crates slide.

const IDS: PackedStringArray = ["dinghy", "tub", "barge"]
## Multipliers of the base boat.
const INERTIA: PackedFloat32Array = [1.0, 0.42, 1.75]
const TURN_DRAG: PackedFloat32Array = [1.0, 0.55, 2.4]
const SIDE_DRAG: PackedFloat32Array = [1.0, 0.7, 1.25]
const FORWARD_DRAG: PackedFloat32Array = [1.0, 1.35, 0.8]
const OAR_FORCE: PackedFloat32Array = [1.0, 0.95, 1.12]
const BRACE: PackedFloat32Array = [1.0, 0.8, 4.2]
const DAMAGE: PackedFloat32Array = [1.0, 0.45, 0.85]
const GRIP: PackedFloat32Array = [1.0, 1.35, 0.8]
## Added to the base mass (kg) and to the hull points.
const MASS: PackedFloat32Array = [0.0, -40.0, 160.0]
const HULL: PackedFloat32Array = [0.0, 10.0, 50.0]
## Lifetime stat that unlocks the hull ("" = always there) and the value it must reach.
const UNLOCK_STATS: PackedStringArray = ["", "voyages_won", "contracts_done"]
const UNLOCK_VALUES: PackedInt32Array = [0, 1, 4]


static func count() -> int:
	return IDS.size()


## Index of a hull id, 0 (the dinghy) for anything unknown.
static func index_of(id: String) -> int:
	return maxi(IDS.find(id), 0)


static func id_at(index: int) -> String:
	return IDS[clampi(index, 0, IDS.size() - 1)]


static func name_key(id: String) -> String:
	return "HULL_" + IDS[index_of(id)].to_upper()


static func description_key(id: String) -> String:
	return name_key(id) + "_DESC"


## The demo rows the dinghy only. stats: SaveProfile.stats.
static func is_unlocked(id: String, stats: Dictionary, full_game: bool) -> bool:
	var index: int = IDS.find(id)
	if index < 0:
		return false
	if index == 0:
		return true
	if not full_game:
		return false
	return Loose.number(stats, UNLOCK_STATS[index]) >= UNLOCK_VALUES[index]


static func unlocked(stats: Dictionary, full_game: bool) -> PackedStringArray:
	var result: PackedStringArray = PackedStringArray()
	for id: String in IDS:
		if is_unlocked(id, stats, full_game):
			result.append(id)
	return result
