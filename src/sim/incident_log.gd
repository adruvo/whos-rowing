class_name IncidentLog
extends RefCounted
## What happened on a leg, kept for the river court, and the choice of the pictures.

const MOST: int = 24
## The same thing to the same one again within so many ticks is one moment.
const ONE_MOMENT: int = 60
## Somebody who has just worn the bucket is less likely to be in a picture again.
const SPARED: float = 0.4

var incidents: Array[Incident] = []


func read(leg: LegSim) -> void:
	var faces: PackedVector2Array = faces_of(leg)
	for event: SimEvent in leg.events:
		note(Incident.of(event, faces, leg.tick))


## Where everybody is in the world, INF for whoever is not here.
static func faces_of(leg: LegSim) -> PackedVector2Array:
	var faces: PackedVector2Array = PackedVector2Array()
	for member: CrewMember in leg.crew.members:
		match member.state:
			CrewMember.State.AWAY:
				faces.append(Vector2.INF)
			CrewMember.State.SWIMMING:
				faces.append(member.position)
			_:
				faces.append(leg.boat.to_world(member.position))
	return faces


func note(fresh: Incident) -> void:
	if fresh == null:
		return
	for old: Incident in incidents:
		if old.who != fresh.who or fresh.tick - old.tick > ONE_MOMENT:
			continue
		# A bridge, then the splash of the same head: one moment, told by its better half.
		if old.weight() >= fresh.weight():
			return
		incidents.erase(old)
		break
	incidents.append(fresh)
	if incidents.size() > MOST:
		var least: Incident = incidents[0]
		for incident: Incident in incidents:
			if incident.weight() < least.weight():
				least = incident
		incidents.erase(least)


## Up to limit pictures in the order they happened: the weightiest ones, of different people and
## different kinds as far as there are. here: slots of who sits in the court. spared: who has
## just had the bucket, or -1. has_picture: asked about an incident, whether there is a good
## photograph of it. One without is only taken when there is none at all.
func choose(
	limit: int, here: PackedInt32Array, spared: int = -1, has_picture: Callable = Callable()
) -> Array[Incident]:
	var chosen: Array[Incident] = []
	var from: Array[Incident] = incidents
	if has_picture.is_valid():
		from = incidents.filter(has_picture)
		from = from if not from.is_empty() else incidents
	while chosen.size() < limit:
		var best: Incident = null
		var most: float = 0.0
		for incident: Incident in from:
			if chosen.has(incident) or not here.has(incident.who):
				continue
			var worth: float = incident.weight() * (SPARED if incident.who == spared else 1.0)
			for other: Incident in chosen:
				worth *= 0.45 if other.who == incident.who else 1.0
				if other.kind == incident.kind:
					# Two waterfalls are the same picture, two swimmers are not. The same one bitten
					# twice is, also in words.
					var is_other: bool = other.who != incident.who
					worth *= 0.3 if is_other and Incident.names_someone(incident.kind) else 0.0
			if worth > most:
				most = worth
				best = incident
		if best == null:
			break
		chosen.append(best)
	chosen.sort_custom(func(a: Incident, b: Incident) -> bool: return a.tick < b.tick)
	return chosen
