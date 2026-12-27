class_name StationShow
extends RefCounted
## Poses whoever works at one of the four places of the boat, and whoever has both oars. Reads only
## the picture of the leg: the job (LegSnapshot.player_job) and where people and crates are.

## Seconds of a push with the pole, like PolePush.CYCLE.
const PUSH: float = float(PolePush.CYCLE) / float(LegSim.TICKS_PER_SECOND)

## How the player at this screen holds the tiller, -1 to 1: the arm follows the own hand at once.
var helm: float = 0.0

var _time: float = 0.0
## Per slot how long somebody is at it.
var _since: PackedFloat32Array = PackedFloat32Array()


## Before anybody is posed. The tiller goes where the hand at it wants it, or with the boat.
func begin(boat: BoatModel, snapshot: LegSnapshot, slot: int, delta: float) -> void:
	_time += delta
	boat.stations.begin(delta)
	var is_mine: bool = (
		slot >= 0
		and slot < snapshot.player_job.size()
		and snapshot.player_job[slot] == Station.Job.TILLER
	)
	boat.stations.steer(helm if is_mine else clampf(snapshot.boat_turn * 0.8, -1.0, 1.0), delta)


## The hands of a player, after CharacterModel.pose.
func pose(
	model: CharacterModel,
	snapshot: LegSnapshot,
	slot: int,
	boat: BoatModel,
	river: River,
	delta: float
) -> void:
	_since.resize(snapshot.player_state.size())
	var job: int = snapshot.player_job[slot]
	if snapshot.player_state[slot] != CrewMember.State.STANDING or job == Station.Job.NONE:
		_since[slot] = 0.0
		model.work.rest()
		return
	_since[slot] += delta
	if job != Station.Job.BUCKET:
		model.work.rest()
	match job:
		Station.Job.BUCKET:
			model.work.bail(delta)
		Station.Job.PUMP:
			_pump(model, boat, snapshot.water > 0.0, delta)
		Station.Job.TILLER:
			_steer(model, snapshot, boat)
		Station.Job.POLE:
			_push(model, snapshot, slot, boat, river)
		Station.Job.CARGO:
			_lean_on(model, snapshot, slot, boat)


## A rower on the bench, with one oar or both.
static func pose_rower(
	model: CharacterModel, snapshot: LegSnapshot, boat: BoatModel, seat: int
) -> void:
	if DoubleOar.is_shown(snapshot, seat):
		pose_double(model, boat, seat)
	else:
		model.hold(boat.handle_position(seat), boat.handle_way(seat))


## A duck at its oar, or with a bucket.
static func pose_duck(
	duck: CharacterModel, snapshot: LegSnapshot, boat: BoatModel, seat: int, delta: float
) -> void:
	duck.position.x = BoatSpec.seat_position(seat).x + shift(snapshot, seat)
	duck.hold(boat.handle_position(seat), boat.handle_way(seat))
	if DoubleOar.is_shown(snapshot, seat):
		pose_double(duck, boat, seat)
	if snapshot.oar_bail[seat] == 1:
		duck.work.bail(delta)
	else:
		duck.work.rest()


## Both oars in the hands of one: in the middle of the bench, a hand for each.
static func pose_double(model: CharacterModel, boat: BoatModel, seat: int) -> void:
	var mate: int = DoubleOar.mate_of(seat)
	var left: int = seat if BoatSpec.seat_side(seat) > 0 else mate
	# Rowers look to the stern: their left hand is on the right side of the boat.
	model.work.spread(boat.handle_position(left), boat.handle_position(DoubleOar.mate_of(left)))


## How far toward the middle of the boat a rower with both oars sits (m, in boat axes).
static func shift(snapshot: LegSnapshot, seat: int) -> float:
	if not DoubleOar.is_shown(snapshot, seat):
		return 0.0
	return -float(BoatSpec.seat_side(seat)) * BoatSpec.SEAT_X


func _pump(model: CharacterModel, boat: BoatModel, is_wet: bool, delta: float) -> void:
	var tools: BoatStations = boat.stations
	tools.pump(delta, is_wet)
	var side: float = 1.0 if boat.to_local(model.global_position).x >= 0.0 else -1.0
	var end: Vector3 = tools.lever_end(side)
	_face(model, end, delta)
	var low: float = tools.lever_low(side)
	model.work.grip(end, boat.global_basis.z, lerpf(0.12, -0.75, low * 0.5 + 0.5))


func _steer(model: CharacterModel, snapshot: LegSnapshot, boat: BoatModel) -> void:
	model.rotation.y = -snapshot.boat_heading
	var lean: float = clampf(-boat.stations.tiller_way().dot(boat.global_basis.z) * 1.4, -0.7, 0.7)
	model.work.grip(boat.stations.tiller_grip(), boat.stations.tiller_way(), -0.1, lean * 0.5)


## Plant, push with the whole body, take it back.
func _push(
	model: CharacterModel, snapshot: LegSnapshot, slot: int, boat: BoatModel, river: River
) -> void:
	var tools: BoatStations = boat.stations
	var reach: float = maxf(tools.pole_length - 0.9, PolePush.REACH)
	var place: Vector2 = PolePush.target(
		river, snapshot.boat_position, snapshot.boat_heading, reach
	)
	var them: Vector2 = StationTrouble.pole_place(
		snapshot.troubles, snapshot.boat_position, snapshot.boat_heading, reach
	)
	place = them if them != Vector2.INF else place
	for id: int in snapshot.crate_zone.size():
		if snapshot.crate_zone[id] == CrateState.Zone.WATER:
			if snapshot.crate_world(id).distance_to(snapshot.player_world(slot)) < reach:
				place = snapshot.crate_world(id)
	var part: float = fmod(_since[slot], PUSH) / PUSH
	var push: float = sin(clampf((part - 0.25) / 0.6, 0.0, 1.0) * PI)
	var hands: Vector3 = model.global_position + Vector3(0.0, 1.0 + 0.12 * push, 0.0)
	if place == Vector2.INF:
		# Ready, upright like a lance, and a hand's breadth of swaying.
		var ahead: Vector3 = -boat.global_basis.z
		hands += ahead * 0.35
		tools.aim(hands, hands + ahead * 2.0 + Vector3(sin(_time * 1.4) * 0.3, 1.9, 0.0))
		model.work.grip(hands, boat.global_basis.x, -0.12)
		return
	var tip: Vector3 = Vector3(place.x, model.global_position.y - 0.25, -place.y)
	var way: Vector3 = (tip - hands).normalized()
	hands += way * lerpf(0.1, 0.5, push)
	var lift: float = (1.0 - smoothstep(0.0, 0.25, part)) * 0.9
	tools.aim(hands, tip + Vector3(0.0, lift, 0.0))
	model.rotation.y = lerp_angle(model.rotation.y, atan2(-way.x, -way.z), 0.35)
	model.work.grip(hands, way.cross(Vector3.UP), lerpf(-0.1, -0.7, push))


## Over the crates with both arms.
func _lean_on(model: CharacterModel, snapshot: LegSnapshot, slot: int, boat: BoatModel) -> void:
	var here: Vector2 = snapshot.player_position[slot]
	var best: int = -1
	for id: int in snapshot.crate_zone.size():
		if snapshot.crate_zone[id] != CrateState.Zone.DECK:
			continue
		var far: float = snapshot.crate_position[id].distance_to(here)
		if best < 0 or far < snapshot.crate_position[best].distance_to(here):
			best = id
	if best < 0:
		return
	var at: Vector2 = snapshot.crate_position[best]
	var top: float = BoatModel.DECK_Y + 0.72 + CrateModel.SIZE * float(snapshot.crate_level[best])
	var point: Vector3 = boat.to_global(Vector3(at.x, minf(top, 1.35), -at.y))
	_face(model, point, 1.0)
	var aside: Vector3 = model.global_basis.x * 0.42
	var shake: Vector3 = Vector3(0.0, sin(_time * 17.0) * 0.012, 0.0)
	model.work.spread(point - aside + shake, point + aside - shake, -0.85)


func _face(model: CharacterModel, point: Vector3, part: float) -> void:
	var way: Vector3 = point - model.global_position
	model.rotation.y = lerp_angle(model.rotation.y, atan2(-way.x, -way.z), minf(part * 12.0, 1.0))
