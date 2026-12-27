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
## HullDefs index of the boat.
var hull_type: int = 0
## Multiplier of the drag of a blade held in the water.
var brace_scale: float = 1.0
## Multiplier of the hull points a hit costs (hull and difficulty).
var damage_scale: float = 1.0
## Push of a stroke that nobody matched (DifficultyDefs.off_beat).
var off_beat: float = 1.0
## How far a stroke nobody answers rocks the hull (HullDefs.ROLL).
var roll_kick: float = 0.0
## Step of each kit, index = KitDefs.Kit. The rules are in KitRules.
var kits: PackedByteArray = [0, 0, 0, 0, 0, 0]
## The bow goes through rocks when it is fast (KitRules.RAM_SPEED).
var rams: bool = false
## Jugglers aboard: a thrown crate finds whoever can catch it (ThrowAim.helped).
var has_jugglers: bool = false
## Parts that change a rule, they come with the kits (KitDefs.PARTS).
var has_pump: bool = false
var has_bumpers: bool = false
var has_hook: bool = false
var has_drum: bool = false
var has_ladder: bool = false
var has_icebreaker: bool = false


## upgrades: kits and parts to steps (KitDefs.parts). players: humans aboard.
## hull: HullDefs index, difficulty: DifficultyDefs.Level.
static func from_upgrades(
	upgrades: Dictionary, players: int, hull: int = 0, difficulty: int = DifficultyDefs.Level.NORMAL
) -> BoatSpec:
	var spec: BoatSpec = BoatSpec.new()
	var levels: Dictionary = KitDefs.parts(upgrades)
	for kit: int in KitDefs.count():
		spec.kits[kit] = KitDefs.step_of(upgrades, KitDefs.IDS[kit])
	spec.rams = spec.kits[KitDefs.Kit.ICEBREAKER] >= 3
	spec.has_jugglers = spec.kits[KitDefs.Kit.CIRCUS] >= 2
	spec.hull_type = clampi(hull, 0, HullDefs.count() - 1)
	var kind: int = spec.hull_type
	spec.inertia_scale *= HullDefs.INERTIA[kind]
	spec.drag_turn *= HullDefs.TURN_DRAG[kind]
	spec.drag_sideways *= HullDefs.SIDE_DRAG[kind]
	spec.drag_forward *= HullDefs.FORWARD_DRAG[kind]
	spec.oar_force *= HullDefs.OAR_FORCE[kind]
	spec.brace_scale = HullDefs.BRACE[kind]
	spec.grip = HullDefs.GRIP[kind]
	spec.base_mass += HullDefs.MASS[kind]
	spec.hull_max += HullDefs.HULL[kind]
	spec.damage_scale = HullDefs.DAMAGE[kind] * DifficultyDefs.damage(difficulty)
	spec.off_beat = DifficultyDefs.off_beat(difficulty)
	spec.rail_speed += DifficultyDefs.rail_bonus(difficulty) + HullDefs.RAIL[kind]
	spec.roll_kick = HullDefs.ROLL[kind]
	spec.seat_count = MAX_SEATS - free_seats(players)
	spec.seat_count = mini(spec.seat_count + Loose.number(levels, "spare_oar"), MAX_SEATS)
	spec.oar_force *= 1.0 + 0.18 * float(Loose.number(levels, "big_blades"))
	# More oars are stronger together, but each one counts for a little less.
	spec.oar_force *= pow(2.0 / float(spec.seat_count), 0.55)
	spec.drag_turn *= 1.0 + 0.45 * float(Loose.number(levels, "keel"))
	spec.rail_speed += 0.8 * float(Loose.number(levels, "high_rails"))
	spec.grip *= 1.0 + 0.35 * float(Loose.number(levels, "grippy_deck"))
	spec.hull_max += 40.0 * float(Loose.number(levels, "hull_plates"))
	spec.sail_force = 150.0 * float(Loose.number(levels, "sail"))
	spec.has_anchor = Loose.number(levels, "anchor") > 0
	spec.has_horn = Loose.number(levels, "horn") > 0
	spec.has_pump = Loose.number(levels, "pump") > 0
	spec.has_bumpers = Loose.number(levels, "bumpers") > 0
	spec.has_hook = Loose.number(levels, "boathook") > 0
	spec.has_drum = Loose.number(levels, "drum") > 0
	spec.has_ladder = Loose.number(levels, "ladder") > 0
	spec.has_icebreaker = Loose.number(levels, "icebreaker") > 0
	return spec


## Seats without an oar in a boat with so many people, before any spare one.
static func free_seats(players: int) -> int:
	return MAX_SEATS - clampi(players, 2, MAX_SEATS)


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
