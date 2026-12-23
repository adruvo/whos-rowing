class_name ActPlan
extends RefCounted
## Which scene stands where on the banks of a leg (BankActs plays them). Follows from the river
## alone, so everybody in the crew sees the same.

enum Kind { ANGLER, GOOSE, DIVER, COW, BEAR, PENGUINS, FROGS }

## What lives on each river (RiverDefs.IDS), in the order it turns up.
const CASTS: Dictionary[String, Array] = {
	"mellow": [Kind.ANGLER, Kind.GOOSE, Kind.DIVER, Kind.COW, Kind.BEAR],
	"murmur": [Kind.FROGS, Kind.ANGLER, Kind.GOOSE],
	"gravel": [Kind.COW, Kind.ANGLER, Kind.BEAR, Kind.GOOSE],
	"thunder": [Kind.BEAR, Kind.ANGLER, Kind.COW, Kind.GOOSE],
	"floes": [Kind.PENGUINS, Kind.ANGLER, Kind.BEAR],
	"whirls": [Kind.DIVER, Kind.GOOSE, Kind.COW, Kind.ANGLER],
}
const FIRST: float = 27.0
const STEP: float = 33.0
## Distance of each kind from the water's edge (m), negative: in the shallows.
const OUT: Dictionary[int, float] = {
	Kind.ANGLER: 0.9,
	Kind.GOOSE: 2.4,
	Kind.DIVER: 0.5,
	Kind.COW: 2.6,
	Kind.BEAR: 3.2,
	Kind.PENGUINS: 0.9,
	Kind.FROGS: -1.3,
}

static var _plan: PackedVector3Array = PackedVector3Array()
static var _plan_key: Vector4i = Vector4i.MIN


## Kind, distance down the river and side of every scene of a leg.
static func of(river: River) -> PackedVector3Array:
	var key: Vector4i = Vector4i(
		river.river_index, river.leg_index, river.seed_value, roundi(river.length)
	)
	if key == _plan_key:
		return _plan
	_plan_key = key
	_plan = PackedVector3Array()
	var id: String = RiverDefs.IDS[clampi(river.river_index, 0, RiverDefs.IDS.size() - 1)]
	var cast: Array = CASTS.get(id, CASTS["mellow"])
	var dice: SimRng = SimRng.new(river.seed_value + river.river_index * 131 + river.leg_index * 17)
	var turn: int = river.leg_index * 2 + dice.range_int(0, 4)
	var y: float = FIRST
	while y < river.finish_y() - 12.0:
		var side: float = 1.0 if dice.chance(0.5) else -1.0
		if not _has_room(river, y, side):
			side = -side
		if not _has_room(river, y, side):
			y += 4.0
			continue
		var kind: int = cast[turn % cast.size()]
		_plan.append(Vector3(float(kind), y, side))
		turn += 1
		y += STEP * dice.range_float(0.88, 1.18)
	return _plan


static func _has_room(river: River, y: float, side: float) -> bool:
	if not BankLife.is_open(river, y, 5.0) or absf(y - river.finish_y()) < 10.0:
		return false
	if LegWonders.is_built_on(river, 0.0, y):
		return false
	# The jetty of the hamlet and the landmark have the place to themselves.
	var mark: Vector2 = BankLife.landmark_place(river)
	if side == mark.x and absf(y - mark.y) < 9.0:
		return false
	return y > River.DOCK_Y + 14.0


## True where a scene stands, so no tree grows into it.
static func is_stage(river: River, side: float, offset: float, y: float) -> bool:
	if offset > 8.0:
		return false
	for act: Vector3 in of(river):
		if act.z == side and y > act.y - 9.0 and y < act.y + 4.0:
			return true
	return false
