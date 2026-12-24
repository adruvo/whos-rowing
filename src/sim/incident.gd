class_name Incident
extends RefCounted
## A moment of a leg worth a photograph in the river court. Made from events, on the captain's
## machine to choose from and on every machine to take the picture. Never a stroke that went
## wrong: a picture shows what happened, not who rows badly.

enum Kind { SWIM, BONK, TIP, CRASH, FALL, BLAST, OVERBOARD, HEAD, HAT, EAR, TOSS, RESCUE, SUNK }

## What it is worth to a crew that laughs about itself.
const WEIGHTS: PackedByteArray = [5, 9, 8, 4, 6, 7, 7, 9, 5, 6, 7, 4, 10]
const IDS: PackedStringArray = [
	"swim",
	"bonk",
	"tip",
	"crash",
	"fall",
	"blast",
	"overboard",
	"head",
	"hat",
	"ear",
	"toss",
	"rescue",
	"sunk",
]
## A knock this hard (m/s) is a crash.
const HARD: float = 2.4
## Value of a PLACE event whose crate went over the rail.
const OVER_THE_RAIL: float = -1.0
const NOBODY: int = -1

var kind: Kind = Kind.SWIM
## Whose face is in the picture, and who did it to them (NOBODY for an accident).
var who: int = NOBODY
var by: int = NOBODY
var tick: int = 0


static func create(new_kind: Kind, new_who: int, new_by: int, new_tick: int) -> Incident:
	var incident: Incident = Incident.new()
	incident.kind = new_kind
	incident.who = new_who
	incident.by = new_by
	incident.tick = new_tick
	return incident


## What an event looks like in the court, null for most of them. faces: where every player is in
## the world, INF for nobody.
static func of(event: SimEvent, faces: PackedVector2Array, now: int) -> Incident:
	match event.type:
		SimEvent.Type.SPLASH:
			return create(Kind.SWIM, event.who, NOBODY, now)
		SimEvent.Type.BONK:
			return create(Kind.BONK, event.who, NOBODY, now)
		SimEvent.Type.TIP:
			return _near(Kind.TIP, event, faces, now)
		SimEvent.Type.BUMP:
			return _near(Kind.CRASH, event, faces, now) if event.value > HARD else null
		SimEvent.Type.FALLS:
			return _near(Kind.FALL, event, faces, now)
		SimEvent.Type.CRATE_BLAST:
			return _near(Kind.BLAST, event, faces, now)
		SimEvent.Type.SUNK:
			return _near(Kind.SUNK, event, faces, now)
		SimEvent.Type.PLACE:
			var over: bool = is_equal_approx(event.value, OVER_THE_RAIL)
			return create(Kind.OVERBOARD, event.who, event.who, now) if over else null
		SimEvent.Type.PULL:
			return create(Kind.RESCUE, event.who, roundi(event.value), now)
		SimEvent.Type.PRANK:
			return _prank(event, now)
	return null


## True for a picture whose line names the one in it: the others are accidents of everybody.
static func names_someone(of_kind: Kind) -> bool:
	return not of_kind in [Kind.TIP, Kind.CRASH, Kind.FALL, Kind.BLAST, Kind.SUNK]


static func text_key(of_kind: int) -> String:
	return "COURT_PHOTO_" + IDS[of_kind].to_upper()


func weight() -> float:
	return float(WEIGHTS[kind])


static func _prank(event: SimEvent, now: int) -> Incident:
	var by_whom: int = Pranks.author_of(event.value)
	match Pranks.trick_of(event.value):
		Pranks.Trick.HAT:
			return create(Kind.HAT, event.who, by_whom, now)
		Pranks.Trick.HEAD:
			return create(Kind.HEAD, event.who, by_whom, now)
		Pranks.Trick.TOSS:
			return create(Kind.TOSS, event.who, by_whom, now)
		Pranks.Trick.EAR:
			return create(Kind.EAR, event.who, by_whom, now)
	return null


static func _near(new_kind: Kind, event: SimEvent, faces: PackedVector2Array, now: int) -> Incident:
	var nearest: int = NOBODY
	var least: float = INF
	for slot: int in faces.size():
		if not faces[slot].is_finite():
			continue
		# In steps of a hand, so that a guest who has rounded places picks the same face.
		var away: float = snappedf(faces[slot].distance_to(event.position), 0.2)
		if away < least:
			least = away
			nearest = slot
	return create(new_kind, nearest, NOBODY, now) if nearest != NOBODY else null
