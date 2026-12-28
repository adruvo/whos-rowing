class_name Incident
extends RefCounted
## A moment of a leg worth a photograph in the river court. Made from events, on the captain's
## machine to choose from and on every machine to take the picture. Never a stroke that went
## wrong: a picture shows what happened, not who rows badly.

enum Kind {
	SWIM,
	BONK,
	TIP,
	CRASH,
	FALL,
	BLAST,
	OVERBOARD,
	HEAD,
	HAT,
	EAR,
	TOSS,
	RESCUE,
	SUNK,
	## With somebody who makes trouble (TroubleDefs) in the picture.
	BITE,
	SLAP,
	NOTE,
	THEFT,
	NET,
	HUG,
	## A crate that was thrown (ThrowSim), and the signpost of an island.
	MISS,
	PARCEL,
	SIGN,
}

## What it is worth to a crew that laughs about itself.
const WEIGHTS: PackedByteArray = [5, 9, 8, 4, 6, 7, 7, 9, 5, 6, 7, 4, 10, 8, 8, 7, 6, 7, 9, 7, 9, 8]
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
	"bite",
	"slap",
	"note",
	"theft",
	"net",
	"hug",
	"miss",
	"parcel",
	"sign",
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
		SimEvent.Type.TROUBLE:
			return _trouble(event, faces, now)
		SimEvent.Type.CATCH:
			return _thrown(event, now)
		SimEvent.Type.SIGNPOST:
			return _near(Kind.SIGN, event, faces, now)
	return null


## True for a picture whose line names the one in it: the others are accidents of everybody.
static func names_someone(of_kind: Kind) -> bool:
	return not (
		of_kind in [Kind.TIP, Kind.CRASH, Kind.FALL, Kind.BLAST, Kind.SUNK, Kind.THEFT, Kind.SIGN]
	)


## is_other: the second line there is for it, so that an album never says the same twice.
static func text_key(of_kind: int, is_other: bool = false) -> String:
	return "COURT_PHOTO_" + IDS[of_kind].to_upper() + ("_TOO" if is_other else "")


func weight() -> float:
	return float(WEIGHTS[kind])


## Missed, or on the head of somebody.
static func _thrown(event: SimEvent, now: int) -> Incident:
	if event.who >= ThrowRecord.PIER and ThrowSim.end_of(event.value) != ThrowSim.End.HEAD:
		return null
	match ThrowSim.end_of(event.value):
		ThrowSim.End.MISS:
			return create(Kind.MISS, event.who, event.who, now)
		ThrowSim.End.HEAD:
			var by_whom: int = event.who if event.who < ThrowRecord.PIER else NOBODY
			return create(Kind.PARCEL, ThrowSim.who_in(event.value), by_whom, now)
	return null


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


## The kind of trouble that has to be in the picture as well, NONE for none.
static func guest_of(of_kind: Kind) -> TroubleDefs.Kind:
	match of_kind:
		Kind.BITE:
			return TroubleDefs.Kind.GOOSE
		Kind.SLAP:
			return TroubleDefs.Kind.BEAVERS
		Kind.NOTE:
			return TroubleDefs.Kind.TROLL
		Kind.THEFT:
			return TroubleDefs.Kind.HADDOCK
		Kind.NET:
			return TroubleDefs.Kind.NET
		Kind.HUG:
			return TroubleDefs.Kind.KRAKEN
	return TroubleDefs.Kind.NONE


## Whoever was bitten, slapped, hugged or sang the wrong note. A stolen crate is nobody's fault:
## doing nothing is never the picture of one person.
static func _trouble(event: SimEvent, faces: PackedVector2Array, now: int) -> Incident:
	var beat: Trouble.Beat = Trouble.beat_of(event.value)
	var who: int = Trouble.who_of(event.who)
	match Trouble.kind_of(event.value):
		TroubleDefs.Kind.GOOSE:
			if beat == Trouble.Beat.HURT or beat == Trouble.Beat.SLIP:
				return create(Kind.BITE, who, NOBODY, now)
		TroubleDefs.Kind.BEAVERS:
			return create(Kind.SLAP, who, NOBODY, now) if beat == Trouble.Beat.SLIP else null
		TroubleDefs.Kind.TROLL:
			return create(Kind.NOTE, who, NOBODY, now) if beat == Trouble.Beat.SLIP else null
		TroubleDefs.Kind.NET:
			return create(Kind.NET, who, NOBODY, now) if beat == Trouble.Beat.SLIP else null
		TroubleDefs.Kind.HADDOCK:
			return _near(Kind.THEFT, event, faces, now) if beat == Trouble.Beat.HURT else null
		TroubleDefs.Kind.KRAKEN:
			return _near(Kind.HUG, event, faces, now) if beat == Trouble.Beat.HERE else null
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
