class_name TroubleAdvice
extends RefCounted
## Which key would help one player against whoever makes trouble right now (TroubleCue shows it over
## the head). Only a picture and only for those who need it: at a first meeting, or when a good part
## of the time is gone and nobody has done anything.

const NOTHING: StringName = &""
const WASTED: float = 0.45
## Somebody has to be this near before a key for the hands makes sense (m).
const HANDS: float = 1.7
const BELL_NEAR: float = 16.0


static func key(picture: LegSnapshot, slot: int) -> StringName:
	if slot < 0 or slot >= picture.player_state.size() or picture.phase != LegSim.Phase.RIVER:
		return NOTHING
	for record: TroubleRecord in picture.troubles:
		var is_on: bool = record.phase == TroubleRecord.Phase.HERE
		if TroubleDefs.is_big(record.kind):
			is_on = is_on or record.phase == TroubleRecord.Phase.BUSY
		if not is_on or not _is_needed(record):
			continue
		var found: StringName = _for_kind(picture, record, slot)
		if found != NOTHING:
			return found
	return NOTHING


static func _is_needed(record: TroubleRecord) -> bool:
	# Every visitor is a new one.
	if record.kind == TroubleDefs.Kind.VISITOR:
		return true
	if record.mood == TroubleRecord.Mood.FIRST or TroubleDefs.is_big(record.kind):
		return true
	# The arm of the kraken wins downward, a net has its time in the brother that comes.
	match record.kind:
		TroubleDefs.Kind.KRAKEN:
			return record.progress < WASTED
		TroubleDefs.Kind.NET:
			return float(record.count) / 15.0 > WASTED
	return record.progress > WASTED


static func _for_kind(picture: LegSnapshot, now: TroubleRecord, slot: int) -> StringName:
	match now.kind:
		TroubleDefs.Kind.BEAVERS:
			var is_awake: bool = roundi(now.way) == TroubleBeavers.Ears.OPEN
			return _hands_or_voice(picture, slot, _beaver_near(picture, now, slot), is_awake)
		TroubleDefs.Kind.GOOSE:
			var to: Vector2 = picture.player_position[slot] - now.place
			var off: float = absf(wrapf(atan2(to.x, to.y) - now.way, -PI, PI))
			return _hands_or_voice(picture, slot, now.place, off < TroubleGoose.BEHIND)
		TroubleDefs.Kind.TROLL:
			var is_me: bool = now.who == slot or now.who == TroubleTroll.ALL
			return &"honk" if is_me else NOTHING
		TroubleDefs.Kind.HADDOCK:
			if now.goods >= 0 and doer(picture, picture.crate_position[now.goods]) == slot:
				return _hands(picture, slot, picture.crate_position[now.goods])
		TroubleDefs.Kind.NET:
			if doer(picture, TroubleNet.BOW) != slot:
				return &"action_secondary" if now.progress > TroubleNet.LOOSE else NOTHING
			if _is_seated(picture, slot):
				return &"interact"
			return &"grab" if now.progress <= TroubleNet.LOOSE else NOTHING
		TroubleDefs.Kind.KRAKEN:
			return &"action_primary" if _is_seated(picture, slot) else &"grab"
		_:
			return _for_big_one(picture, now, slot)
	return NOTHING


## The big ones of the season: a place of the boat, a chord, or a crate over the rail.
static func _for_big_one(picture: LegSnapshot, now: TroubleRecord, slot: int) -> StringName:
	match now.kind:
		TroubleDefs.Kind.WEDDING:
			if now.phase == TroubleRecord.Phase.BUSY:
				return &"honk" if now.who == TroubleWedding.ALL else NOTHING
			if now.count > 0:
				return _at_place(picture, slot, Station.Job.PUMP)
		TroubleDefs.Kind.REGATTA:
			if now.phase == TroubleRecord.Phase.BUSY:
				return _at_place(picture, slot, Station.Job.POLE)
		TroubleDefs.Kind.BELL:
			var is_near: bool = now.place.y - picture.boat_position.y < BELL_NEAR
			if now.phase == TroubleRecord.Phase.HERE and is_near:
				return _at_place(picture, slot, Station.Job.POLE)
		TroubleDefs.Kind.LUNCH:
			if now.goods < 0:
				return NOTHING
			if picture.player_held[slot] == now.goods:
				var out: float = absf(picture.player_position[slot].x)
				return &"grab" if out > 0.8 else InputHints.MOVE
			if doer(picture, picture.crate_position[now.goods]) == slot:
				return _hands(picture, slot, picture.crate_position[now.goods])
		TroubleDefs.Kind.CATFISH:
			var side: int = TroubleCatfish.pull_of(now)
			var is_mine: bool = picture.player_position[slot].x * float(side) > 0.0
			if side != 0 and _is_seated(picture, slot) and is_mine:
				return &"action_primary"
		TroubleDefs.Kind.VISITOR:
			return _for_visitor(picture, now, slot)
	return NOTHING


## Silence and lifted oars have no key: the shout says it.
static func _for_visitor(picture: LegSnapshot, now: TroubleRecord, slot: int) -> StringName:
	match VisitorDefs.want(now.count):
		VisitorDefs.Want.HONK, VisitorDefs.Want.ALL:
			return &"honk"
		VisitorDefs.Want.HANDS:
			var rail: Vector2 = Vector2(now.side() * 0.9, TroubleVisitor.BESIDE.y)
			return _hands(picture, slot, rail) if doer(picture, rail) == slot else NOTHING
		VisitorDefs.Want.CRATE:
			if picture.player_held[slot] >= 0:
				var out: float = absf(picture.player_position[slot].x)
				return &"grab" if out > 0.8 else InputHints.MOVE
	return NOTHING


static func _at_place(picture: LegSnapshot, slot: int, job: Station.Job) -> StringName:
	var spot: Vector2 = Station.spot_of(job)
	if doer(picture, spot) != slot:
		return NOTHING
	if _is_seated(picture, slot):
		return &"interact"
	if picture.player_job[slot] == job or picture.player_position[slot].distance_to(spot) < 0.6:
		return &"action_primary"
	return InputHints.MOVE


## The one for the hands gets up and takes hold, the others make noise while it is awake.
static func _hands_or_voice(
	picture: LegSnapshot, slot: int, spot: Vector2, is_awake: bool
) -> StringName:
	var hands: int = doer(picture, spot)
	if hands != slot:
		var is_there: bool = picture.player_position[hands].distance_to(spot) < HANDS * 1.4
		return &"honk" if is_awake and is_there else NOTHING
	var is_near: bool = picture.player_position[slot].distance_to(spot) < HANDS
	if is_awake and is_near and not _is_seated(picture, slot):
		return &"honk" if _people(picture) == 1 else NOTHING
	return _hands(picture, slot, spot)


static func _hands(picture: LegSnapshot, slot: int, spot: Vector2) -> StringName:
	if _is_seated(picture, slot):
		return &"interact"
	if picture.player_position[slot].distance_to(spot) < HANDS:
		return &"grab"
	return InputHints.MOVE


## Who is best placed to do something with the hands there: whoever is on their feet, then whoever
## sits nearest.
static func doer(picture: LegSnapshot, spot: Vector2) -> int:
	var best: int = 0
	var least: float = INF
	for slot: int in picture.player_state.size():
		var state: int = picture.player_state[slot]
		if state == CrewMember.State.AWAY or state == CrewMember.State.SWIMMING:
			continue
		var cost: float = picture.player_position[slot].distance_to(spot) + 0.01 * float(slot)
		cost += 0.0 if state == CrewMember.State.STANDING else 6.0
		if cost < least:
			least = cost
			best = slot
	return best


static func _beaver_near(picture: LegSnapshot, now: TroubleRecord, slot: int) -> Vector2:
	var best: Vector2 = now.place
	var least: float = INF
	for index: int in TroubleBeavers.SPOTS.size():
		var at: Vector2 = TroubleBeavers.spot(now, index)
		var away: float = at.distance_to(picture.player_position[slot])
		if now.count & (1 << index) and away < least:
			least = away
			best = at
	return best


static func _is_seated(picture: LegSnapshot, slot: int) -> bool:
	return picture.player_state[slot] == CrewMember.State.SEATED


static func _people(picture: LegSnapshot) -> int:
	return picture.player_state.size() - picture.player_state.count(CrewMember.State.AWAY)
