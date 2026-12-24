class_name TroubleTroll
extends Trouble
## Bartholomew, toll troll. His rope stops every boat. He wants a crate, or a song: he points at one
## of the crew and that one honks, nobody else, and the last note is for all. A crew that pulls
## together long enough breaks the rope, and pays for it with the hull.
##
## Record: who he points at (ALL for everybody, NOBODY between two notes), count the notes he has
## heard, progress his patience, way how far the rope is stretched, goods the crate he took.

const ALL: int = 4
## One note: he points for so long, then a short rest.
const NOTE: int = 46
const REST: int = 14
const NOTES: int = 4
## The rope holds the boat like a jam does (m).
const REACH: float = 3.0
const SOFT: float = 5.0
## Pairs of strokes in sync the rope takes: these and two per pair of oars. What it costs.
const HEAVES: int = 4
const HULL: float = 14.0
const CHAIN: int = 2

var _heaves: int = 0
var _sang: int = 0
var _turn: int = 0
var _is_heard: bool = false


## Notes this crew has to sing.
static func notes(record: TroubleRecord, is_lone: bool) -> int:
	var fewer: int = 1 if is_lone or record.mood == TroubleRecord.Mood.FIRST else 0
	return NOTES - fewer - (1 if record.mood == TroubleRecord.Mood.PLEASED else 0)


## The stone in the river he stands on.
static func stone(river: River, record: TroubleRecord, y: float) -> Vector2:
	# In a canyon he sits against the rock, or nobody gets past his belly.
	var half: float = river.half_width_at(y)
	return Vector2(river.center_at(y) + record.side() * maxf(half - 3.6, half * 0.58), y)


func _arrive(leg: LegSim, y: float) -> void:
	now.place = stone(leg.river, now, y)


func _step(leg: LegSim) -> void:
	var gap: float = DeedSim.jam_gap(leg.boat, Vector3(0.0, 0.0, now.place.y))
	_hold(leg.boat, gap)
	if now.phase == TroubleRecord.Phase.COMING:
		if gap < REACH:
			enter(TroubleRecord.Phase.HERE)
			tell(leg, Beat.HERE)
		return
	now.way = move_toward(now.way, 0.0, 0.004)
	now.progress = minf(now.progress + pace(), 1.0)
	if now.progress >= 1.0:
		var crate: CrateState = pick(leg, price)
		if crate != null:
			take(crate)
			now.goods = crate.id
		now.who = TroubleRecord.NOBODY
		finish(leg, TroubleRecord.Phase.WON)
		return
	_conduct(leg)


func honked(leg: LegSim, slot: int) -> void:
	if now.phase != TroubleRecord.Phase.HERE or now.who == TroubleRecord.NOBODY:
		return
	if now.who == ALL:
		_sang |= 1 << slot
		for member: int in people(leg):
			if _sang & (1 << member) == 0:
				return
		_note(leg, slot)
	elif now.who == slot:
		_note(leg, slot)
	elif not _is_heard:
		_is_heard = true
		now.count = maxi(now.count - 1, 0)
		tell(leg, Beat.SLIP, slot)


func synced(leg: LegSim, _seat: int) -> void:
	if now.phase != TroubleRecord.Phase.HERE:
		return
	_heaves += 1
	var need: int = HEAVES + DeedSim.HEAVES_PER_PAIR * maxi(leg.oars.size() / 2, 1)
	need += CHAIN if now.mood == TroubleRecord.Mood.BEATEN else 0
	now.way = float(_heaves) / float(need)
	if _heaves < need:
		return
	leg.boat.hull = maxf(leg.boat.hull - HULL * leg.spec.damage_scale, 1.0)
	leg.hull_lost += HULL * leg.spec.damage_scale
	leg.crew.stun_standing(Vector2(0.0, -1.5))
	leg.boat.velocity += leg.river.tangent_at(leg.boat.position.y) * DeedSim.JAM_BURST
	now.who = TroubleRecord.NOBODY
	finish(leg, TroubleRecord.Phase.BEATEN)


func fed(leg: LegSim, crate: CrateState, slot: int) -> void:
	if now.phase == TroubleRecord.Phase.HERE:
		now.who = TroubleRecord.NOBODY
		now.count = 0
		super(leg, crate, slot)


func _note(leg: LegSim, slot: int) -> void:
	now.count += 1
	now.who = TroubleRecord.NOBODY
	_turn = -REST
	tell(leg, Beat.HIT, -1, slot)
	if now.count >= notes(now, leg.is_lone()):
		finish(leg, TroubleRecord.Phase.PLEASED, slot)


func _hold(boat: BoatSim, gap: float) -> void:
	if gap > SOFT:
		return
	boat.velocity.y = minf(boat.velocity.y, maxf(gap, 0.0) * 1.4)
	boat.position.y += minf(gap, 0.0)


func _conduct(leg: LegSim) -> void:
	_turn += 1
	if _turn == 1:
		_is_heard = false
		_sang = 0
		now.who = _next_singer(leg)
		tell(leg, Beat.MOVES, now.who)
	elif _turn > NOTE:
		now.who = TroubleRecord.NOBODY
		_turn = -REST


## One of the crew, and all of them for the last note. In his other mood he begins with a chord.
func _next_singer(leg: LegSim) -> int:
	var crew: PackedInt32Array = people(leg)
	if crew.is_empty():
		return TroubleRecord.NOBODY
	var is_chord: bool = now.count == notes(now, false) - 1
	is_chord = is_chord or now.is_variant() and now.count == 0
	if crew.size() > 1 and is_chord:
		return ALL
	return crew[_rng.pick_index(crew.size())]
