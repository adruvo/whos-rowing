class_name BoatSpec
extends RefCounted
## Numbers that describe the boat for one leg: the base boat plus the bought upgrades.

const HALF_WIDTH: float = 1.3
const HALF_LENGTH: float = 3.4
const SEAT_X: float = 0.85
const SEAT_ALONG: float = 2.5
## Distance of the blade from the keel line: the lever arm of an oar.
const OAR_REACH: float = 2.3
const MAX_SEATS: int = 4
const BASE_HULL: float = 100.0

var seat_count: int = 2
var base_mass: float = 320.0
var inertia_scale: float = 2.4
var oar_force: float = 620.0
var drag_forward: float = 0.36
var drag_sideways: float = 2.3
var drag_turn: float = 1.6
## A level 0 crate stays aboard when it reaches the rail slower than this (m/s).
var rail_speed: float = 1.5
var grip: float = 1.0
var hull_max: float = BASE_HULL
var sail_force: float = 0.0
var has_anchor: bool = false
var has_horn: bool = false


## levels: ShopCatalog id to how many times it was bought. players: humans aboard.
static func from_upgrades(levels: Dictionary, players: int) -> BoatSpec:
	var spec: BoatSpec = BoatSpec.new()
	spec.seat_count = clampi(maxi(players, 2) + _level(levels, "spare_oar"), 2, MAX_SEATS)
	spec.oar_force *= 1.0 + 0.18 * float(_level(levels, "big_blades"))
	# More oars are stronger together, but each one counts for a little less.
	spec.oar_force *= pow(2.0 / float(spec.seat_count), 0.55)
	spec.drag_turn *= 1.0 + 0.45 * float(_level(levels, "keel"))
	spec.rail_speed += 0.8 * float(_level(levels, "high_rails"))
	spec.grip *= 1.0 + 0.35 * float(_level(levels, "grippy_deck"))
	spec.hull_max += 40.0 * float(_level(levels, "hull_plates"))
	spec.sail_force = 170.0 * float(_level(levels, "sail"))
	spec.has_anchor = _level(levels, "anchor") > 0
	spec.has_horn = _level(levels, "horn") > 0
	return spec


## -1 for a left seat, 1 for a right seat. Seats alternate, starting on the left.
static func seat_side(seat: int) -> int:
	return -1 if seat % 2 == 0 else 1


## Position of a seat along the boat: the first pair rows at the stern, the next at the bow.
static func seat_along(seat: int) -> float:
	return -SEAT_ALONG if seat < 2 else SEAT_ALONG


## With an odd number of oars the lonely one is longer, so both sides can pull the same.
func side_balance(seat: int) -> float:
	if seat_count % 2 == 0:
		return 1.0
	var left: float = float((seat_count + 1) / 2)
	var right: float = float(seat_count / 2)
	var middle: float = (left + right) * 0.5
	return middle / (left if seat_side(seat) < 0 else maxf(right, 1.0))


static func seat_position(seat: int) -> Vector2:
	return Vector2(float(seat_side(seat)) * SEAT_X, seat_along(seat))


func mass(cargo_mass: float) -> float:
	return base_mass + 70.0 * float(seat_count) + cargo_mass


func inertia(cargo_mass: float) -> float:
	return mass(cargo_mass) * inertia_scale


static func _level(levels: Dictionary, id: String) -> int:
	var raw: Variant = levels.get(id, 0)
	if raw is int or raw is float:
		var number: float = raw
		return int(number)
	return 0
