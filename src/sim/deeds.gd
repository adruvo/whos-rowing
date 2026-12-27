class_name Deeds
extends RefCounted
## What stops the boat until every hand aboard does something, and where it waits on a river: a jam
## that breaks when the crew pulls together, and a waterfall the boat hangs on until everybody has
## left the oar and run to the bow. DeedSim has the rules.
##
## None of them costs hull, and all of them give way in the end: a crew that does nothing still
## gets through.

enum Kind { JAM, BRINK }

## Coins for each one that was done together.
const PAY: int = 10
const NONE: int = -1
## What waits on each leg, four legs per river in the order of RiverDefs.IDS. The first leg of the
## first river opens with the one that teaches rowing together, half a minute after the dock.
const PLAN: Array[int] = [
	Kind.JAM,
	NONE,
	Kind.JAM,
	NONE,
	Kind.JAM,
	NONE,
	Kind.JAM,
	NONE,
	NONE,
	Kind.JAM,
	NONE,
	Kind.JAM,
	Kind.JAM,
	Kind.BRINK,
	NONE,
	Kind.BRINK,
	NONE,
	Kind.JAM,
	NONE,
	Kind.JAM,
	Kind.JAM,
	NONE,
	Kind.JAM,
	NONE,
]
## Room without rocks around one.
const CLEAR: float = 11.0
const FIRST: float = 56.0
## Where the very first one waits: a new crew that rows badly is there in half a minute.
const WELCOME: float = 62.0
const LAST: float = 34.0
const NARROW: float = 7.4
const STEP: float = 3.0
## Where the river runs no faster than this (m/s) nothing foams.
const CALM: float = 1.9


## The place of a leg as (kind, x, y), or none. Clears the rocks around it.
static func place(river: River) -> PackedVector3Array:
	var found: PackedVector3Array = PackedVector3Array()
	var kind: int = PLAN[
		clampi(river.river_index, 0, RiverDefs.count() - 1) * RiverDefs.LEGS_PER_RIVER
		+ posmod(river.leg_index, RiverDefs.LEGS_PER_RIVER)
	]
	if kind == Kind.BRINK and not river.falls.is_empty():
		# The last fall of a leg: by then the crew has rowed over one without a stop.
		var fall: float = river.falls[river.falls.size() - 1]
		found.append(Vector3(float(kind), river.center_at(fall), fall))
	elif kind == Kind.JAM:
		var is_first: bool = river.river_index + river.leg_index == 0
		var y: float = _place_near(river, WELCOME if is_first else river.length * 0.5)
		if y > 0.0:
			_clear(river, y)
			found.append(Vector3(float(kind), river.center_at(y), y))
	return found


static func kind_of(deed: Vector3) -> Kind:
	return clampi(roundi(deed.x), 0, Kind.size() - 1) as Kind


## True when something of the kind that has a place is so near.
static func is_near(river: River, y: float, room: float) -> bool:
	for deed: Vector3 in river.deeds:
		if absf(deed.z - y) < room:
			return true
	return false


## The free place nearest to y, in calm water when there is some. -1 when the leg has none.
static func _place_near(river: River, y: float) -> float:
	for fastest: float in [CALM, INF]:
		var found: float = _search(river, y, fastest)
		if found > 0.0:
			return found
	return -1.0


static func _search(river: River, y: float, fastest: float) -> float:
	for step: int in 90:
		for way: float in [1.0, -1.0]:
			var at: float = y + way * float(step) * STEP
			if at <= FIRST or at >= river.finish_y() - LAST or not is_open_water(river, at):
				continue
			if river.current_at(at) <= fastest and river.current_at(at + CLEAR) <= fastest:
				return at
	return -1.0


## No bend of rocks, fog, bridge, fall, floes or whirlpool near: somebody can stand here.
static func is_open_water(river: River, y: float) -> bool:
	for near: float in [-CLEAR, 0.0, CLEAR]:
		if river.half_width_at(y + near) < NARROW or river.fog_at(y + near) >= 0:
			return false
	if river.is_forked(y, CLEAR + 14.0):
		return false
	for bridge: float in river.bridges:
		if absf(bridge - y) < CLEAR + 6.0:
			return false
	for fall: float in river.falls:
		if y > fall - 30.0 and y < fall + 24.0:
			return false
	for gate: Vector4 in river.floe_gates:
		if absf(gate.x - y) < River.FLOE_DRAW + 6.0:
			return false
	for whirl: Vector4 in river.whirls:
		if absf(whirl.y - y) < whirl.z + CLEAR:
			return false
	return true


static func _clear(river: River, y: float) -> void:
	var kept: PackedVector3Array = PackedVector3Array()
	for rock: Vector3 in river.rocks:
		if absf(rock.y - y) > CLEAR:
			kept.append(rock)
	river.rocks = kept
