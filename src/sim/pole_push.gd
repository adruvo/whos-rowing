class_name PolePush
extends RefCounted
## The pole at the bow: finds what it can be planted on and shoves the bow away from it. The
## pictures look for the same place, so the pole points at what it pushes.

## How far the pole reaches from the bow (m), and with the fishing kit.
const REACH: float = 3.4
const REACH_LONG: float = 5.0
## One push: so many ticks until the pole stands, so many until the next one.
const PLANT: int = 7
const CYCLE: int = 24
## What a push gives the boat (m/s) away from the place, and how it swings the bow (rad/s).
const SHOVE: float = 0.75
const SWING: float = 0.42
const BOW: Vector2 = Vector2(0.0, 2.6)


## The nearest place on a rock, a floe or a bank that the pole reaches, Vector2.INF for none.
static func target(river: River, boat_at: Vector2, heading: float, reach: float) -> Vector2:
	var ahead: Vector2 = Vector2(sin(heading), cos(heading))
	var bow: Vector2 = boat_at + ahead * BOW.y
	var best: Vector2 = Vector2.INF
	var least: float = reach
	var index: int = river.first_rock_at(bow.y - reach - 2.0)
	while index < river.rocks.size() and river.rocks[index].y <= bow.y + reach + 2.0:
		var rock: Vector3 = river.rocks[index]
		index += 1
		var apart: Vector2 = Vector2(rock.x, rock.y) - bow
		var gap: float = apart.length() - rock.z
		if gap < least and apart.dot(ahead) > -0.6:
			least = gap
			best = bow + apart.normalized() * maxf(gap, 0.1)
	for floe: Vector3 in river.floes_near(bow.y, reach + 2.0):
		var apart: Vector2 = Vector2(floe.x, floe.y) - bow
		var gap: float = apart.length() - floe.z
		if gap < least:
			least = gap
			best = bow + apart.normalized() * maxf(gap, 0.1)
	var center: float = river.center_at(bow.y)
	var side: float = 1.0 if bow.x > center else -1.0
	var bank: float = river.half_width_at(bow.y) - absf(bow.x - center)
	if bank < least:
		best = bow + Vector2(side * maxf(bank, 0.1), 0.6)
	return best


## The pole stands on a place: the bow goes the other way.
static func push(boat: BoatSim, place: Vector2) -> void:
	var bow: Vector2 = boat.to_world(BOW)
	var away: Vector2 = (bow - place).normalized()
	# Never a brake: only what takes the boat aside counts, and a little down the river.
	away.y = maxf(away.y, 0.0)
	boat.velocity += away * SHOVE
	boat.turn_rate += signf(away.dot(boat.right())) * SWING * absf(away.x)
