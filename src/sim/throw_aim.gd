class_name ThrowAim
extends RefCounted
## Throwing a crate as pure functions: how far, how long, and where it comes down. The captain's
## rules, the prediction of a guest, the ring on the water and the bots ask the same ones.

## Ticks until the arms are all the way back, and what a tap is worth.
const FULL: int = 27
const NEAR: float = 2.2
const FAR: float = 11.0
## Seconds in the air: these, and so many more for every metre.
const HANG: float = 0.42
const HANG_PER_METER: float = 0.045
## The ring is drawn to somebody who can catch from so near (m), and by so much of the way.
const HELP_REACH: float = 2.6
const HELP: float = 0.32
## The same with jugglers aboard (KitDefs.Kit.CIRCUS), and how much farther a friend reaches.
const JUGGLED_REACH: float = 4.6
const JUGGLED: float = 0.75
const JUGGLED_CATCH: float = 1.7
## How near (m) a crate has to come down to be caught.
const CATCH: float = 1.9
const FRIEND_CATCH: float = 1.35


## How far it goes after so many ticks of the button.
static func reach(charge: int) -> float:
	return lerpf(NEAR, FAR, clampf(float(charge) / float(FULL), 0.0, 1.0))


## The ticks of the button for a distance.
static func charge_for(distance: float) -> int:
	return clampi(roundi(inverse_lerp(NEAR, FAR, distance) * float(FULL)), 1, FULL)


static func ticks_for(distance: float) -> int:
	return roundi((HANG + HANG_PER_METER * distance) * float(LegSim.TICKS_PER_SECOND))


## Where a crate that leaves the hands now comes down, in the world. It keeps the speed of the boat.
static func goal(from: Vector2, way: Vector2, distance: float, velocity: Vector2) -> Vector2:
	var seconds: float = float(ticks_for(distance)) * BoatSim.DT
	return from + way.normalized() * distance + velocity * seconds


## The goal, drawn a little to the nearest of those who can catch.
static func helped(at: Vector2, catchers: PackedVector2Array, juggled: bool = false) -> Vector2:
	var best: Vector2 = Vector2.INF
	for catcher: Vector2 in catchers:
		if at.distance_to(catcher) < (JUGGLED_REACH if juggled else HELP_REACH):
			if not best.is_finite() or at.distance_to(catcher) < at.distance_to(best):
				best = catcher
	return at.lerp(best, JUGGLED if juggled else HELP) if best.is_finite() else at


## Everybody outside of the boat who can catch or be hit near a place: those on the piers, and the
## Haddocks in their tub.
static func catchers(
	river: River, near: Vector2, troubles: Array[TroubleRecord]
) -> PackedVector2Array:
	var found: PackedVector2Array = PackedVector2Array()
	for pier: Vector4 in river.piers:
		if absf(pier.y - near.y) < 24.0:
			found.append(Vector2(pier.x, pier.y))
	for record: TroubleRecord in troubles:
		if record.kind == TroubleDefs.Kind.HADDOCK and not record.is_over():
			found.append(record.place)
	return found
