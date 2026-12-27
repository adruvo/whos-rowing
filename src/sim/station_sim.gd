class_name StationSim
extends RefCounted
## The hands on the four places of the boat, one tick at a time (docs/stations.md). It gives every
## character the job of the place (CrewMember.job) and does what the job does. Nothing is kept from
## one tick to the next but how long somebody is at it, so whoever goes on from a picture of the leg
## (LegResume) finds every place as it was.

## One stroke of the pump: ticks, and share of a full boat it throws out.
const PUMP_TICKS: int = 15
const PUMP_WATER: float = 0.11
## The same with the big pump of the tinkers.
const BIG_PUMP: float = 1.8
## A holed hull lets in so much of a full boat per second, by how many people there are to pump it
## out. Nobody alone has to run for it.
const HOLES: PackedFloat32Array = [0.0, 0.0, 0.008, 0.014, 0.022]
## Wild water that runs this fast (m/s) comes over the rail, so much of a full boat per second.
const WILD: float = 2.7
const SPRAY: PackedFloat32Array = [0.0, 0.0, 0.008, 0.015, 0.026]
## It never fills a boat further than this: spray makes it heavy, holes sink it.
const SPRAY_TO: float = 0.6

## Ticks somebody of the crew spent at each Station.Job on this leg, for tuning.
var spent: PackedInt32Array = PackedInt32Array()
## Somebody keeps the bow off with the pole right now.
var is_fending: bool = false


func _init() -> void:
	spent.resize(Station.Job.size())


## Before the boat moves. crew.step reads the jobs after it: whoever has one does not walk.
func step(leg: LegSim, inputs: Array[PlayerInput]) -> void:
	var crates: PackedVector2Array = Station.crates_of(leg.cargo)
	is_fending = false
	for crate: CrateState in leg.cargo.crates:
		crate.guarded = false
	for member: CrewMember in leg.crew.members:
		var input: PlayerInput = inputs[member.slot]
		var job: Station.Job = Station.job_of(member, input.row, input.back, crates)
		if job != member.job:
			member.job = job
			member.scoop = 0
		if job == Station.Job.NONE:
			continue
		member.scoop += 1
		spent[job] += 1
		match job:
			Station.Job.PUMP:
				_pump(leg, member)
			Station.Job.BUCKET:
				_scoop(leg, member)
			Station.Job.POLE:
				_pole(leg, member)
			Station.Job.CARGO:
				_hold(leg, member)
	leg.boat.is_fended = is_fending
	leg.bilge.add(leak(leg) * BoatSim.DT)


## Water that comes in through the holes and over the rail, share of a full boat per second.
static func leak(leg: LegSim) -> float:
	var people: int = clampi(leg.crew.active_count(), 0, HOLES.size() - 1)
	var holed: float = 1.0 - clampf(leg.boat.hull / maxf(leg.spec.hull_max, 1.0), 0.0, 1.0)
	var is_wild: bool = leg.river.current_at(leg.boat.position.y) > WILD
	is_wild = is_wild and leg.bilge.level < SPRAY_TO
	return HOLES[people] * holed + (SPRAY[people] if is_wild else 0.0)


## How far somebody at the bow reaches.
static func pole_reach(spec: BoatSpec) -> float:
	return PolePush.REACH_LONG if spec.has_hook else PolePush.REACH


## How the crew holds the tiller: the walk keys of everyone at it, -1 to 1.
static func helm(leg: LegSim, inputs: Array[PlayerInput]) -> float:
	var total: float = 0.0
	for member: CrewMember in leg.crew.members:
		if member.job == Station.Job.TILLER:
			total += inputs[member.slot].move.x
	return clampf(total, -1.0, 1.0)


func _pump(leg: LegSim, member: CrewMember) -> void:
	if member.scoop % PUMP_TICKS != 0:
		return
	StationTrouble.hose(leg, member.slot)
	var level: float = leg.bilge.level
	if level > 0.0:
		var water: float = PUMP_WATER * (BIG_PUMP if leg.spec.has_pump else 1.0)
		leg.bilge.level = maxf(level - water, 0.0)
	else:
		leg.kits.tar(leg)
		level = CrewSim.DRY_BUCKET
	_tell(leg, SimEvent.Type.BAIL, member, level if level < 0.0 else leg.bilge.level)


func _scoop(leg: LegSim, member: CrewMember) -> void:
	if member.scoop % Bilge.SCOOP_TICKS != 0:
		return
	# Nobody stops anybody from emptying a dry boat (ErrandDefs.Errand.BUCKET).
	var level: float = leg.bilge.level if leg.bilge.scoop() else CrewSim.DRY_BUCKET
	_tell(leg, SimEvent.Type.BAIL, member, level)


func _pole(leg: LegSim, member: CrewMember) -> void:
	var boat: BoatSim = leg.boat
	var reach: float = pole_reach(leg.spec)
	var place: Vector2 = PolePush.target(leg.river, boat.position, boat.heading, reach)
	is_fending = is_fending or place != Vector2.INF
	var records: Array[TroubleRecord] = leg.troubles.records()
	var them: Vector2 = StationTrouble.pole_place(records, boat.position, boat.heading, reach)
	if boat.is_airborne() or member.scoop % PolePush.CYCLE != PolePush.PLANT:
		return
	if them != Vector2.INF and StationTrouble.push(leg, member.slot, reach):
		leg.events.append(SimEvent.create(SimEvent.Type.POLE, member.slot, 1.0, them))
		return
	if leg.crew.hook(member, boat, leg.cargo, reach):
		return
	if place == Vector2.INF:
		_tell(leg, SimEvent.Type.POLE, member, 0.0)
		return
	PolePush.push(boat, place)
	leg.events.append(SimEvent.create(SimEvent.Type.POLE, member.slot, 1.0, place))


func _hold(leg: LegSim, member: CrewMember) -> void:
	for crate: CrateState in leg.cargo.crates:
		if crate.zone != CrateState.Zone.DECK:
			continue
		if crate.position.distance_to(member.position) < Station.CARGO_REACH:
			crate.guarded = true


func _tell(leg: LegSim, type: SimEvent.Type, member: CrewMember, value: float) -> void:
	var at: Vector2 = leg.boat.to_world(member.position)
	leg.events.append(SimEvent.create(type, member.slot, value, at))
