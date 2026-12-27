class_name CargoSim
extends RefCounted
## Crates on the dock, on the deck, in hands and in the water. On the deck they keep
## their own momentum: when the boat is knocked or spins, they slide, bump each other,
## fall off their stack and go over the rail.

const SIZE: float = 0.8
const EDGE_X: float = BoatSpec.HALF_WIDTH - 0.42
const EDGE_Y: float = 1.75
const MAX_LEVEL: int = 2
const STICK_SPEED: float = 0.11
const KINETIC_SPEED: float = 0.055
const STACK_GRIP: float = 0.6
## Share of a knock that reaches the cargo.
const FELT: float = 0.7
const CRACK_KNOCK: float = 1.1
## A push (m/s) that would have moved a crate somebody leans on: worth a word.
const HELD_BACK: float = 0.7
const SUPPORT_RADIUS: float = 0.55
const STACK_SNAP: float = 0.6
const FLOAT_SPEED: float = 0.92
## An animal in the river paddles after the boat (m/s) until it is this close.
const PADDLE: float = 1.1
const PADDLE_TO: float = 2.6
const LOST_BEHIND: float = 45.0
const DECK_SPOTS: int = 6
const DOCK_COLUMNS: PackedFloat32Array = [-3.3, -4.3]
const DOCK_ROW_START: float = -2.4
const DOCK_ROW_STEP: float = 0.96
const DOCK_ROWS: int = 6
## A rolling crate that meets another one faster than this breaks it.
const ROLL_CRACK: float = 0.55
## On the first leg one knock (everything within so many ticks) throws half of the load overboard
## at most: the first pay should not hang on the first rock.
const SPILL_TICKS: int = 45
## spills: no limit.
const ANY: int = -1

## The parcel for the pier ahead: hands find it among the others (Mail), -1 for none.
var wanted: int = -1
var crates: Array[CrateState] = []
var events: Array[SimEvent] = []
## The first leg of a voyage forgives.
var is_merciful: bool = false
## What white water may still take on this leg, ANY for all of it.
var spills: int = ANY
## So many crates are tied down: one, more for somebody who has nobody to hold them.
var tied: int = 1

var _spill_ticks: int = 0
var _spill_left: int = 0
var _is_white: bool = false


## Puts one crate per entry of types on the dock.
func setup(types: PackedInt32Array) -> void:
	crates.clear()
	for index: int in types.size():
		var crate: CrateState = CrateState.new()
		crate.id = index
		crate.type = types[index]
		crate.position = dock_slot(index)
		crates.append(crate)


## Adds what waits in the arms of the river (River.finds).
func moor(finds: PackedVector4Array) -> void:
	for find: Vector4 in finds:
		var crate: CrateState = CrateState.new()
		crate.id = crates.size()
		crate.type = clampi(roundi(find.z), 0, CrateDefs.count() - 1)
		crate.zone = CrateState.Zone.MOORED
		crate.position = Vector2(find.x, find.y)
		crate.arm = roundi(find.w)
		crates.append(crate)


## The crates that stood on the dock.
func from_dock() -> int:
	var total: int = 0
	for crate: CrateState in crates:
		total += 1 if crate.arm == 0 else 0
	return total


static func dock_slot(index: int) -> Vector2:
	var column: int = (index / DOCK_ROWS) % DOCK_COLUMNS.size()
	var row: int = index % DOCK_ROWS
	return Vector2(DOCK_COLUMNS[column], DOCK_ROW_START + float(row) * DOCK_ROW_STEP)


## Deck spots a tidy loader fills first, then stacks on.
static func deck_slot(index: int) -> Vector2:
	var spot: int = index % DECK_SPOTS
	return Vector2(-0.44 + 0.88 * float(spot % 2), -0.9 + 0.9 * float(spot / 2))


func count_in(zone: CrateState.Zone) -> int:
	var total: int = 0
	for crate: CrateState in crates:
		if crate.zone == zone:
			total += 1
	return total


func aboard_count() -> int:
	var total: int = 0
	for crate: CrateState in crates:
		total += 1 if crate.is_aboard() else 0
	return total


func aboard_mass() -> float:
	var total: float = 0.0
	for crate: CrateState in crates:
		if crate.is_aboard():
			total += CrateDefs.MASS[crate.type]
	return total


## Nearest crate of a zone within reach of a point (same space as the zone), or null.
func nearest(zone: CrateState.Zone, point: Vector2, reach: float) -> CrateState:
	var best: CrateState = null
	var best_distance: float = reach
	for crate: CrateState in crates:
		if crate.zone != zone:
			continue
		var distance: float = crate.position.distance_to(point)
		# Prefer the top of a stack: you cannot pull a crate from under another.
		if zone == CrateState.Zone.DECK and is_covered(crate):
			continue
		if distance <= reach and crate.id == wanted:
			return crate
		if distance <= best_distance:
			best_distance = distance
			best = crate
	return best


func pick_up(crate: CrateState, slot: int) -> void:
	if CargoLife.handled(crate):
		events.append(SimEvent.create(SimEvent.Type.CRATE_CALM, crate.id, 0.0, crate.position))
	crate.zone = CrateState.Zone.HELD
	crate.holder = slot
	crate.slide = Vector2.ZERO
	crate.level = 0


## Puts a held crate on the deck at a point in boat axes. Stacks on a crate that is
## already there. Returns false when the stack is full.
func place_on_deck(crate: CrateState, point: Vector2) -> bool:
	var target: Vector2 = Vector2(
		clampf(point.x, -EDGE_X, EDGE_X), clampf(point.y, -EDGE_Y, EDGE_Y)
	)
	var level: int = 0
	for other: CrateState in crates:
		if other == crate or other.zone != CrateState.Zone.DECK:
			continue
		if other.position.distance_to(target) < STACK_SNAP and other.level + 1 > level:
			level = other.level + 1
			target = other.position
	if level > MAX_LEVEL:
		return false
	crate.zone = CrateState.Zone.DECK
	crate.holder = -1
	crate.position = target
	crate.level = level
	crate.slide = Vector2.ZERO
	return true


## The deck spot with the lowest stack, the nearest one along the boat first. Vector2.INF when
## every stack is full.
func free_spot(along: float) -> Vector2:
	var best: Vector2 = Vector2.INF
	var least: float = INF
	for index: int in DECK_SPOTS:
		var spot: Vector2 = deck_slot(index)
		var level: int = 0
		for crate: CrateState in crates:
			if crate.zone == CrateState.Zone.DECK and crate.position.distance_to(spot) < STACK_SNAP:
				level = maxi(level, crate.level + 1)
		var cost: float = float(level) * 10.0 + absf(spot.y - along)
		if level <= MAX_LEVEL and cost < least:
			least = cost
			best = spot
	return best


func place_on_dock(crate: CrateState, point: Vector2) -> void:
	crate.zone = CrateState.Zone.DOCK
	crate.holder = -1
	crate.position = point
	crate.level = 0
	crate.slide = Vector2.ZERO


func drop_in_water(crate: CrateState, world: Vector2) -> void:
	crate.zone = CrateState.Zone.WATER
	crate.holder = -1
	crate.position = world
	crate.level = 0
	crate.slide = Vector2.ZERO
	events.append(SimEvent.create(SimEvent.Type.CRATE_OVERBOARD, crate.id, 0.0, world))


func emit(type: SimEvent.Type, crate: CrateState, world: Vector2) -> void:
	events.append(SimEvent.create(type, crate.id, crate.condition, world))


## One tick for the crates on the deck and in the water.
## knock: change of the boat's velocity on this tick, in boat axes.
## spin: the boat's turn rate, spin_change: how much it changed on this tick.
## wet: friction multiplier of a deck with water on it.
func step(
	boat: BoatSim,
	river: River,
	spec: BoatSpec,
	knock: Vector2,
	spin: float,
	spin_change: float,
	wet: float = 1.0
) -> void:
	_spill_ticks = maxi(_spill_ticks - 1, 0)
	_is_white = river.current_at(boat.position.y) > StationSim.WILD
	for crate: CrateState in crates:
		if crate.zone == CrateState.Zone.DECK:
			_slide(crate, boat, spec, knock, Vector2(spin, spin_change), wet)
		elif crate.zone == CrateState.Zone.WATER:
			_float(crate, boat, river)
	_separate(boat)
	_settle()


## Throws every deck crate in a seeded random direction (waterfall landing).
func scatter(strength: float, rng: SimRng, boat: BoatSim) -> void:
	for crate: CrateState in crates:
		if crate.zone != CrateState.Zone.DECK or crate.guarded:
			continue
		var angle: float = rng.range_float(0.0, TAU)
		var grip: float = CrateDefs.GRIP[crate.type]
		crate.slide += Vector2.RIGHT.rotated(angle) * strength * rng.range_float(0.5, 1.0) / grip
		_crack(crate, strength, boat.to_world(crate.position))


## Sweeps crates at or above a level off the boat (low bridge).
func sweep_level(level: int, boat: BoatSim) -> int:
	var swept: int = 0
	for crate: CrateState in crates:
		if crate.zone == CrateState.Zone.DECK and crate.level >= level:
			drop_in_water(crate, boat.to_world(crate.position + Vector2(0.0, -1.0)))
			swept += 1
	return swept


## spin: the turn rate and its change on this tick.
func _slide(
	crate: CrateState, boat: BoatSim, spec: BoatSpec, knock: Vector2, spin: Vector2, wet: float
) -> void:
	var at: Vector2 = crate.position
	var felt: Vector2 = -(knock + Vector2(at.y, -at.x) * spin.y) * FELT
	felt += at * spin.x * spin.x * BoatSim.DT
	if crate.guarded:
		if (crate.slide + felt).length() > HELD_BACK:
			emit(SimEvent.Type.CRATE_HELD, crate, boat.to_world(at))
		crate.slide = Vector2.ZERO
		return
	CargoLife.knocked(crate, felt.length())
	var grip: float = (
		spec.grip * CrateDefs.GRIP[crate.type] * wet * CargoLife.stickiness(self, crate)
	)
	if crate.level > 0:
		grip *= STACK_GRIP
	var slide: Vector2 = crate.slide + felt
	if crate.slide == Vector2.ZERO and slide.length() < STICK_SPEED * grip:
		return
	_crack(crate, felt.length(), boat.to_world(at))
	slide = slide.move_toward(Vector2.ZERO, KINETIC_SPEED * grip)
	at += slide * BoatSim.DT
	var over_x: bool = absf(at.x) > EDGE_X
	var over_y: bool = absf(at.y) > BoatSpec.HALF_LENGTH - 0.42
	if over_x or over_y:
		var out_speed: float = absf(slide.x) if over_x else absf(slide.y)
		# Nobody arrives with nothing to laugh about (tied).
		var loose: bool = crate.level > 0 or out_speed > spec.rail_speed
		if loose and _may_leave():
			var outward: Vector2 = (
				Vector2(signf(at.x), 0.0) if over_x else Vector2(0.0, signf(at.y))
			)
			drop_in_water(crate, boat.to_world(at + outward * 0.7))
			return
		if over_x:
			at.x = signf(at.x) * EDGE_X
			slide.x *= -0.2
		else:
			at.y = signf(at.y) * (BoatSpec.HALF_LENGTH - 0.42)
			slide.y *= -0.2
	crate.position = at
	crate.slide = slide


## Whether one more crate may go over the rail now.
func _may_leave() -> bool:
	var aboard: int = aboard_count()
	if aboard <= tied or _is_white and spills == 0:
		return false
	if _is_white and spills > 0:
		spills -= 1
		return true
	if not is_merciful:
		return true
	if _spill_ticks == 0:
		_spill_ticks = SPILL_TICKS
		_spill_left = aboard / 2
	_spill_left -= 1
	return _spill_left >= 0


func _float(crate: CrateState, boat: BoatSim, river: River) -> void:
	crate.position += river.water_velocity(crate.position) * FLOAT_SPEED * BoatSim.DT
	var after: Vector2 = boat.position - crate.position
	if ErrandDefs.is_animal(crate.type) and after.length() > PADDLE_TO:
		crate.position += after.normalized() * PADDLE * BoatSim.DT
	if not river.forks.is_empty():
		var edges: Vector2 = river.edges_at(crate.position)
		crate.position.x = clampf(crate.position.x, edges.x + 0.4, edges.y - 0.4)
	if boat.position.y - crate.position.y > LOST_BEHIND or crate.position.y > river.length:
		crate.zone = CrateState.Zone.LOST
		events.append(SimEvent.create(SimEvent.Type.CRATE_LOST, crate.id, 0.0, crate.position))


func _crack(crate: CrateState, knock: float, world: Vector2) -> void:
	if knock < CRACK_KNOCK or not CrateDefs.is_fragile(crate.type):
		return
	if crate.condition <= CrateDefs.CONDITION_FLOOR:
		return
	crate.condition = maxf(crate.condition - CrateDefs.CRACK_STEP, CrateDefs.CONDITION_FLOOR)
	events.append(SimEvent.create(SimEvent.Type.CRATE_CRACK, crate.id, crate.condition, world))


## Pushes overlapping crates of the same level apart and passes the push on.
func _separate(boat: BoatSim) -> void:
	for first: int in crates.size():
		var a: CrateState = crates[first]
		if a.zone != CrateState.Zone.DECK:
			continue
		for second: int in range(first + 1, crates.size()):
			var b: CrateState = crates[second]
			if b.zone != CrateState.Zone.DECK or b.level != a.level:
				continue
			var apart: Vector2 = b.position - a.position
			var distance: float = apart.length()
			if distance >= SIZE or distance < 0.001:
				continue
			var normal: Vector2 = apart / distance
			var push: Vector2 = normal * (SIZE - distance) * 0.5
			a.position -= push
			b.position += push
			var closing: float = (a.slide - b.slide).dot(normal)
			if closing > 0.0:
				a.slide -= normal * closing * 0.5
				b.slide += normal * closing * 0.5
				if closing > ROLL_CRACK:
					_bowl_over(a, b, boat)


## Bowling balls break what they roll into.
func _bowl_over(a: CrateState, b: CrateState, boat: BoatSim) -> void:
	for pair: Array in [[a, b], [b, a]]:
		var ball: CrateState = pair[0]
		var victim: CrateState = pair[1]
		if CrateDefs.nature(ball.type) == CrateDefs.Nature.ROLLS:
			_crack(victim, CRACK_KNOCK, boat.to_world(victim.position))


## Stacked crates without a crate under them fall one level.
func _settle() -> void:
	for crate: CrateState in crates:
		if crate.zone != CrateState.Zone.DECK or crate.level == 0:
			continue
		var supported: bool = false
		for other: CrateState in crates:
			if other.zone != CrateState.Zone.DECK or other.level != crate.level - 1:
				continue
			if other.position.distance_to(crate.position) < SUPPORT_RADIUS:
				supported = true
				break
		if not supported:
			crate.level -= 1
			events.append(SimEvent.create(SimEvent.Type.CRATE_DROP, crate.id, 0.0, Vector2.ZERO))


## Something stands on it.
func is_covered(crate: CrateState) -> bool:
	for other: CrateState in crates:
		if other.zone != CrateState.Zone.DECK or other.level != crate.level + 1:
			continue
		if other.position.distance_to(crate.position) < SUPPORT_RADIUS:
			return true
	return false
