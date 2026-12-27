class_name TroubleBell
extends Trouble
## The ice bell. It rings, and the next door of floes stays shut and presses the hull. The pole at
## the bow opens it, by itself it takes very long.
##
## Record: place the middle of the door, progress how far it is open, way half of its gap in twos
## of a meter, count the doors that are done.

## The bell rings when the bow is so near to the door (m).
const RING: float = 20.0
const PUSH: float = 0.34
const PRESS_NEAR: float = 6.5
## By the number of the crew, hull per second.
const PRESS: PackedFloat32Array = [0.5, 0.8, 1.1, 1.1]
const DUCKS: float = 4.0
const OPENS: float = 0.05

var _gate: int = -1


## What the doors of a river do because of the bell. On every machine, with every picture.
static func show(river: River, records: Array[TroubleRecord]) -> void:
	river.shut = -1
	for record: TroubleRecord in records:
		var holds: bool = record.phase in [TroubleRecord.Phase.HERE, TroubleRecord.Phase.BUSY]
		if record.kind != TroubleDefs.Kind.BELL or not holds:
			continue
		river.shut = _gate_at(river, record.place.y)
		river.shut_gap = record.way * 2.0


static func _gate_at(river: River, y: float) -> int:
	for gate: int in river.floe_gates.size():
		if absf(river.floe_gates[gate].x - y) < 1.0:
			return gate
	return -1


func adopt(leg: LegSim, picture: TroubleRecord, rng: SimRng) -> void:
	super(leg, picture, rng)
	_gate = _gate_at(leg.river, now.place.y)


func _arrive(leg: LegSim, _y: float) -> void:
	_look(leg, leg.boat.position.y)


## The next door of the bell after y. None left: it is over.
func _look(leg: LegSim, y: float) -> void:
	var river: River = leg.river
	_gate = river.next_floe_gate(y + 6.0)
	now.progress = 0.0
	now.way = 0.0
	if _gate >= river.floe_gates.size():
		_gate = -1
		return
	var data: Vector4 = river.floe_gates[_gate]
	now.place = Vector2(river.center_at(data.x) + data.y, data.x)


func _step(leg: LegSim) -> void:
	if _gate < 0:
		finish(leg, TroubleRecord.Phase.BEATEN)
		return
	var gap: float = now.place.y - leg.boat.position.y - BoatSpec.HALF_LENGTH
	match now.phase:
		TroubleRecord.Phase.COMING:
			if gap < RING:
				enter(TroubleRecord.Phase.HERE)
				tell(leg, Beat.HERE)
		TroubleRecord.Phase.HERE:
			now.progress += pace(1.0 / DUCKS if leg.is_lone() else 1.0)
			# It creaks open a little with every push, too little for a boat.
			now.way = move_toward(now.way, now.progress * River.FLOE_PASS * 0.4, OPENS)
			if gap < PRESS_NEAR:
				var press: float = StageDefs.for_crew(PRESS, leg.crew.active_count())
				press *= leg.spec.damage_scale * BoatSim.DT
				leg.boat.hull = maxf(leg.boat.hull - press, 1.0)
				leg.hull_lost += press
			if now.progress >= 1.0:
				enter(TroubleRecord.Phase.BUSY)
				tell(leg, Beat.MOVES)
		TroubleRecord.Phase.BUSY:
			now.way = move_toward(now.way, River.FLOE_GAP * 0.5, OPENS)
			if gap < -BoatSpec.HALF_LENGTH * 2.0 - River.FLOE_RADIUS:
				now.count += 1
				_look(leg, leg.boat.position.y)
				enter(TroubleRecord.Phase.COMING)
	TroubleBell.show(leg.river, [now] as Array[TroubleRecord])


func finish(leg: LegSim, phase: TroubleRecord.Phase, slot: int = -1) -> void:
	super(leg, phase, slot)
	leg.river.shut = -1


## A crate in the water is nothing to it.
func fed(_leg: LegSim, _crate: CrateState, _slot: int) -> void:
	pass


func poled(leg: LegSim, slot: int) -> void:
	now.progress = minf(now.progress + PUSH, 1.0)
	tell(leg, Beat.HIT, -1, slot)
