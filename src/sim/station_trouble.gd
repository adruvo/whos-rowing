class_name StationTrouble
extends RefCounted
## What the places of the boat do about trouble on the river (docs/stations.md): the pole loosens a
## net, fends a tub off and pokes Auntie, the pump hoses beavers at the plug. A crate that somebody
## leans on is left out by Trouble.pick.

## What one push of the pole takes off a tight net, and off the hook of the tub.
const LOOSENS: float = 0.22
const FENDS: float = 0.4
## They are no points: a tub and an arm begin so much nearer (m).
const BULK: float = 1.2
const BOW: Vector2 = PolePush.BOW


## Where the pole can be planted on somebody, Vector2.INF for nowhere. On every machine.
static func pole_place(
	records: Array[TroubleRecord], boat: Vector2, heading: float, reach: float
) -> Vector2:
	var ahead: Vector2 = Vector2(sin(heading), cos(heading))
	var bow: Vector2 = boat + ahead * BOW.y
	for record: TroubleRecord in records:
		if not _is_within(record, bow, boat, heading, reach):
			continue
		if record.kind in [TroubleDefs.Kind.NET, TroubleDefs.Kind.REGATTA]:
			return bow + ahead * 0.9
		return record.world(boat, heading)
	return Vector2.INF


## One push. True when it met somebody.
static func push(leg: LegSim, slot: int, reach: float) -> bool:
	var boat: BoatSim = leg.boat
	var bow: Vector2 = boat.to_world(BOW)
	for trouble: Trouble in leg.troubles.active:
		var now: TroubleRecord = trouble.now
		if not _is_within(now, bow, boat.position, boat.heading, reach):
			continue
		match now.kind:
			TroubleDefs.Kind.NET:
				now.progress = maxf(now.progress - LOOSENS, 0.0)
				if now.progress <= TroubleNet.LOOSE:
					trouble.finish(leg, TroubleRecord.Phase.BEATEN, slot)
			TroubleDefs.Kind.HADDOCK:
				now.progress -= FENDS
				if now.progress <= 0.0:
					now.progress = 0.0
					now.goods = TroubleRecord.NOBODY
					trouble.finish(leg, TroubleRecord.Phase.BEATEN, slot)
			TroubleDefs.Kind.KRAKEN:
				now.progress = minf(now.progress + TroubleKraken.TICKLE, 1.0)
			_:
				trouble.poled(leg, slot)
		return true
	return false


## One stroke of the pump: whoever sits at the plug gets it in the face, as good as a honk.
static func hose(leg: LegSim, slot: int) -> void:
	var beavers: Trouble = leg.troubles.find(TroubleDefs.Kind.BEAVERS)
	if beavers != null and beavers.now.goods == TroubleRecord.NOBODY:
		beavers.honked(leg, slot)
	for trouble: Trouble in leg.troubles.active:
		if not trouble.now.is_over():
			trouble.hosed(leg, slot)


static func _is_within(
	record: TroubleRecord, bow: Vector2, boat: Vector2, heading: float, reach: float
) -> bool:
	if record.kind == TroubleDefs.Kind.REGATTA:
		return record.phase == TroubleRecord.Phase.BUSY
	if record.phase != TroubleRecord.Phase.HERE:
		return false
	match record.kind:
		TroubleDefs.Kind.BELL:
			return absf(record.place.y - bow.y) < reach + BULK
		TroubleDefs.Kind.NET:
			return true
		TroubleDefs.Kind.HADDOCK, TroubleDefs.Kind.KRAKEN:
			return record.world(boat, heading).distance_to(bow) < reach + BULK
	return false
