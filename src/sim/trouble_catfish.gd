class_name TroubleCatfish
extends Trouble
## Old Gustav, the catfish. He takes the rope at the bow into his mouth and pulls to one side, then
## to the other, in front of everybody. Only the oars of the side he pulls to tire him, the other
## side helps him.
##
## Record: place before the bow in boat axes, way -1 while he pulls to the left and 1 to the right,
## progress how tired he is, count how often he has turned.

## He follows the boat for so long before he bites (ticks).
const FOLLOWS: int = 110
## He pulls to one side for so long, at least and at most (ticks).
const PULLS: Vector2i = Vector2i(120, 200)
const DRAG: float = 0.986
## How hard he pulls to the side (m/s2).
const SIDE: float = 0.55
## What one stroke takes out of him, by the number of the crew, and what a wrong one gives back.
const TIRES: PackedFloat32Array = [0.04, 0.055, 0.036, 0.03]
const HELPS: float = 0.6
const RESTS: float = 0.012
const FALL: float = 0.25
const CRATE: float = 0.25
const BITE: float = 12.0
## Nobody is told of every wrong stroke (ticks).
const QUIET: int = 60
const AHEAD: Vector2 = Vector2(0.0, 5.0)
const WIDE: float = 3.0

var _left: float = 1.0
var _until: int = PULLS.x
var _told: int = 0


func _arrive(_leg: LegSim, _y: float) -> void:
	now.is_aboard = true
	now.place = AHEAD
	now.way = now.side()


func adopt(leg: LegSim, picture: TroubleRecord, rng: SimRng) -> void:
	super(leg, picture, rng)
	_left = 0.5


## The side he pulls to, 0 while nobody has to do anything about it.
static func pull_of(record: TroubleRecord) -> int:
	var pulls: bool = record.kind == TroubleDefs.Kind.CATFISH
	pulls = pulls and record.phase == TroubleRecord.Phase.HERE
	return (1 if record.way > 0.0 else -1) if pulls else 0


func _step(leg: LegSim) -> void:
	if now.phase == TroubleRecord.Phase.COMING:
		if ticks >= FOLLOWS and not leg.boat.is_airborne() and not leg.deeds.hanging:
			enter(TroubleRecord.Phase.HERE)
			tell(leg, Beat.HURT)
		return
	now.place.x = move_toward(now.place.x, now.way * WIDE, 0.12)
	if leg.deeds.hanging or leg.boat.is_airborne():
		return
	leg.boat.velocity *= DRAG
	leg.boat.velocity.x += now.way * SIDE * BoatSim.DT
	now.progress = maxf(now.progress - RESTS * BoatSim.DT, 0.0)
	_told -= 1
	_until -= 1
	if _until <= 0:
		_until = _rng.range_int(PULLS.x, PULLS.y)
		now.way = -now.way
		now.count = mini(now.count + 1, 15)
		tell(leg, Beat.MOVES)
	_left -= pace()
	if _left <= 0.0:
		leg.boat.hull = maxf(leg.boat.hull - BITE, 1.0)
		leg.hull_lost += BITE
		finish(leg, TroubleRecord.Phase.WON)


func stroked(leg: LegSim, seat: int, _is_forward: bool) -> void:
	if now.phase != TroubleRecord.Phase.HERE:
		return
	var tires: float = StageDefs.for_crew(TIRES, leg.crew.active_count())
	var slot: int = DoubleOar.rower_of(leg, seat)
	if BoatSpec.seat_side(seat) != pull_of(now):
		now.progress = maxf(now.progress - tires * HELPS, 0.0)
		if slot >= 0 and _told <= 0:
			_told = QUIET
			tell(leg, Beat.SLIP, slot)
		return
	_tire(leg, tires, slot)


func landed(leg: LegSim) -> void:
	if now.phase == TroubleRecord.Phase.HERE:
		_tire(leg, FALL * BoatSim.DT, TroubleRecord.NOBODY)


## A crate is something to chew on, so he lets go for a moment.
func fed(leg: LegSim, crate: CrateState, slot: int) -> void:
	if now.phase != TroubleRecord.Phase.HERE:
		return
	take(crate)
	_tire(leg, CRATE, slot)


func _tire(leg: LegSim, by: float, slot: int) -> void:
	now.progress = minf(now.progress + by, 1.0)
	if now.progress >= 1.0:
		finish(leg, TroubleRecord.Phase.BEATEN, slot)
