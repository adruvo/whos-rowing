class_name Station
extends RefCounted
## The four places of the boat besides the benches (docs/stations.md) and what somebody who stands
## there does with the row button held. Pure functions: the captain's rules, the prediction of a
## guest and the pictures ask the same ones, so nothing about a station has to be sent but the
## button.

## PUMP, POLE, TILLER and CARGO are the places. BUCKET: water and nothing better in reach.
enum Job { NONE, PUMP, POLE, TILLER, CARGO, BUCKET }

## The pump stands between the cargo and the benches at the stern.
const PUMP_AT: Vector2 = Vector2(0.0, -1.62)
const PUMP_REACH: float = 0.75
const POLE_AT: Vector2 = Vector2(0.0, 2.75)
const TILLER_AT: Vector2 = Vector2(0.0, -2.75)
## Crates this close to somebody are held.
const CARGO_REACH: float = 1.45


## The job of the place somebody stands at, whether they do it or not. crates: where the ones on the
## deck are, in boat axes.
static func place_of(at: Vector2, crates: PackedVector2Array) -> Job:
	if CrewMotion.is_at_stern(at):
		return Job.TILLER
	if CrewMotion.is_at_bow(at):
		return Job.POLE
	if at.distance_to(PUMP_AT) < PUMP_REACH:
		return Job.PUMP
	for crate: Vector2 in crates:
		if crate.distance_to(at) < CARGO_REACH:
			return Job.CARGO
	return Job.BUCKET


## What a character does right now: on two feet, with empty hands and the button held. The tiller
## also takes the back stroke button, as it did before there were stations.
static func job_of(member: CrewMember, row: float, back: float, crates: PackedVector2Array) -> Job:
	if member.state != CrewMember.State.STANDING or member.held >= 0 or member.stun > 0:
		return Job.NONE
	if row <= OarSim.HOLD_THRESHOLD and back <= OarSim.HOLD_THRESHOLD:
		return Job.NONE
	var place: Job = place_of(member.position, crates)
	if row <= OarSim.HOLD_THRESHOLD and place != Job.TILLER:
		return Job.NONE
	return place


## Where the crates on the deck are, for place_of.
static func crates_of(cargo: CargoSim) -> PackedVector2Array:
	var found: PackedVector2Array = PackedVector2Array()
	for crate: CrateState in cargo.crates:
		if crate.zone == CrateState.Zone.DECK:
			found.append(crate.position)
	return found


## The same out of a snapshot.
static func crates_in(snapshot: LegSnapshot) -> PackedVector2Array:
	var found: PackedVector2Array = PackedVector2Array()
	for id: int in snapshot.crate_zone.size():
		if snapshot.crate_zone[id] == CrateState.Zone.DECK:
			found.append(snapshot.crate_position[id])
	return found


## Where to stand for a job.
static func spot_of(job: Job) -> Vector2:
	match job:
		Job.PUMP:
			return PUMP_AT
		Job.POLE:
			return POLE_AT
		Job.TILLER:
			return TILLER_AT
	return Vector2.ZERO
