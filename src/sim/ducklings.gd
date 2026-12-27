class_name Ducklings
extends RefCounted
## Lost ducklings on the river: a small reason to leave the lane. Row close to one and it swims
## behind the boat to the finish, where each pays a few coins; a hard knock scares the last one of
## the row away. They sit beside the lane, away from
## everything that already asks for attention, and never change where the rocks lie.

## Coins for each one that arrives.
const PAY: int = 8
## So close to the hull (m from its keel line) a duckling joins the boat.
const REACH: float = 2.9
## A knock this hard (m/s) scares one off.
const SCARE: float = 1.2
## More than fit into a snapshot are never placed.
const MOST: int = 12
const ALL: int = (1 << MOST) - 1
const FIRST: float = 44.0
const STEP: float = 50.0
const TRIES: int = 8
## How far beside the lane one sits (m).
const ASIDE_MIN: float = 3.4
const ASIDE_MAX: float = 6.0
const BANK_ROOM: float = 2.4
const ROCK_ROOM: float = 2.5
const NARROW: float = 7.6


## Places for a leg. A dice of its own: the river itself stays the same with and without them.
static func place(river: River, seed_value: int) -> PackedVector2Array:
	var rng: SimRng = SimRng.new(seed_value + 7331)
	var found: PackedVector2Array = PackedVector2Array()
	var y: float = FIRST
	while y < river.finish_y() - 14.0 and found.size() < MOST:
		if is_open(river, y):
			for attempt: int in TRIES:
				var side: float = 1.0 if rng.chance(0.5) else -1.0
				var x: float = river.lane_x_at(y) + side * rng.range_float(ASIDE_MIN, ASIDE_MAX)
				var spot: Vector2 = Vector2(x, y)
				if _is_free(river, spot):
					found.append(spot)
					break
		y += STEP * rng.range_float(0.85, 1.2)
	return found


## Water where nothing else happens: no fog, ice, whirlpool, narrows, bridge or fall near.
static func is_open(river: River, y: float) -> bool:
	if river.half_width_at(y) < NARROW or river.fog_at(y) >= 0 or river.fog_at(y + 12.0) >= 0:
		return false
	if Deeds.is_near(river, y, 14.0) or river.is_forked(y, 16.0):
		return false
	for bridge: float in river.bridges:
		if absf(bridge - y) < 9.0:
			return false
	for fall: float in river.falls:
		if y > fall - 26.0 and y < fall + 14.0:
			return false
	for gate: Vector4 in river.floe_gates:
		if absf(gate.x - y) < 22.0:
			return false
	for whirl: Vector4 in river.whirls:
		if absf(whirl.y - y) < whirl.z + 6.0:
			return false
	return true


static func _is_free(river: River, spot: Vector2) -> bool:
	if absf(spot.x - river.center_at(spot.y)) > river.half_width_at(spot.y) - BANK_ROOM:
		return false
	var index: int = river.first_rock_at(spot.y - 6.0)
	while index < river.rocks.size() and river.rocks[index].y < spot.y + 6.0:
		var rock: Vector3 = river.rocks[index]
		if spot.distance_to(Vector2(rock.x, rock.y)) < rock.z + ROCK_ROOM:
			return false
		index += 1
	return true


## The ducklings that join the boat now, as bits like in taken (bit 0 is the first one).
static func near(river: River, boat: BoatSim, taken: int) -> int:
	var joined: int = 0
	for index: int in river.ducklings.size():
		var spot: Vector2 = river.ducklings[index]
		if taken & (1 << index) != 0 or absf(spot.y - boat.position.y) > 8.0:
			continue
		for along: float in BoatSim.HULL_OFFSETS:
			if spot.distance_to(boat.position + boat.forward() * along) < REACH:
				joined |= 1 << index
				break
	return joined


static func count(taken: int) -> int:
	var total: int = 0
	for index: int in MOST:
		total += (taken >> index) & 1
	return total


## The next one down the river that is still on its own, Vector2.INF when there is none within
## reach (m).
static func ahead(river: River, y: float, taken: int, reach: float) -> Vector2:
	for index: int in river.ducklings.size():
		var spot: Vector2 = river.ducklings[index]
		if taken & (1 << index) == 0 and spot.y > y and spot.y < y + reach:
			return spot
	return Vector2.INF
