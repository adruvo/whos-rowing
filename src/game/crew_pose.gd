class_name CrewPose
extends RefCounted
## Small answers about a snapshot that the world view poses the boat and the crew by.


## The player at this screen stands at the bow, where the lookout perch is.
static func perched(snapshot: LegSnapshot, slot: int) -> bool:
	if slot < 0 or slot >= snapshot.player_state.size():
		return false
	if snapshot.player_state[slot] != CrewMember.State.STANDING:
		return false
	return CrewMotion.is_at_bow(snapshot.player_position[slot])


## Part of a waterfall flight that is over, 0..1.
static func flight(snapshot: LegSnapshot) -> float:
	var left: float = snapshot.air if snapshot.air > 0.0 else float(snapshot.air_ticks)
	return clampf(1.0 - left / float(BoatSim.AIR_TICKS), 0.0, 1.0)


## How far things lift off the deck: a little while the boat hangs over the edge, then it drops
## away under them.
static func float_up(snapshot: LegSnapshot, index: int, height: float) -> float:
	if snapshot.air_ticks <= 0:
		return 0.0
	var own: float = 0.6 + 0.4 * absf(sin(float(index) * 2.4 + 1.0))
	var part: float = flight(snapshot)
	var light: float = 0.16 * smoothstep(0.0, FallShow.HANG, part)
	var down: float = FallShow.plunge_at(part)
	return maxf(sin(sqrt(down) * PI), light * (1.0 - down)) * height * own


static func seat_mood(crew: FaceModel.Mood, phase: int) -> FaceModel.Mood:
	if crew == FaceModel.Mood.HAPPY and phase == OarSim.Phase.PULL:
		return FaceModel.Mood.STRAIN
	return crew


## How a rower leans with the oar, -1 reaching forward, 1 all the way back. A stroke starts
## with a snap and slows, the way back is easy and ends with a reach before the next catch.
static func stroke_lean(snapshot: LegSnapshot, seat: int) -> float:
	if seat >= snapshot.oar_phase.size():
		return 0.0
	var progress: float = snapshot.oar_progress[seat]
	var way: float = float(snapshot.oar_direction[seat])
	match snapshot.oar_phase[seat]:
		OarSim.Phase.PULL:
			return lerpf(-1.15, 1.1, 1.0 - pow(1.0 - progress, 1.9)) * way
		OarSim.Phase.BRACE:
			return 0.75
		OarSim.Phase.RECOVER:
			return lerpf(1.1, -1.15, smoothstep(0.08, 0.95, progress)) * way
	return -1.0


## The waterfall the boat is flying off.
static func lip_of(river: River, snapshot: LegSnapshot) -> float:
	var lip: float = snapshot.boat_position.y
	for fall_y: float in river.falls:
		if fall_y <= snapshot.boat_position.y + 0.5:
			lip = fall_y
	return lip
