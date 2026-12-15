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
	return clampf(1.0 - float(snapshot.air_ticks) / float(BoatSim.AIR_TICKS), 0.0, 1.0)


## How far things lift off the deck while the boat drops away under them.
static func float_up(snapshot: LegSnapshot, index: int, height: float) -> float:
	if snapshot.air_ticks <= 0:
		return 0.0
	var own: float = 0.6 + 0.4 * absf(sin(float(index) * 2.4 + 1.0))
	return sin(flight(snapshot) * PI) * height * own


static func seat_mood(crew: FaceModel.Mood, phase: int) -> FaceModel.Mood:
	if crew == FaceModel.Mood.HAPPY and phase == OarSim.Phase.PULL:
		return FaceModel.Mood.STRAIN
	return crew


static func stroke_lean(snapshot: LegSnapshot, seat: int) -> float:
	var progress: float = snapshot.oar_progress[seat]
	match snapshot.oar_phase[seat]:
		OarSim.Phase.PULL:
			return lerpf(-1.0, 1.0, progress) * float(snapshot.oar_direction[seat])
		OarSim.Phase.BRACE:
			return 0.6
		OarSim.Phase.RECOVER:
			return lerpf(1.0, -1.0, progress) * float(snapshot.oar_direction[seat])
	return -1.0
