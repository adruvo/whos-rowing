class_name Trouble
extends RefCounted
## The rules of one trouble on the river, the base of all of them (docs/trouble.md). TroubleSim
## steps it once per tick after the boat has moved and tells it what the crew does. Its whole state
## is in the record; what else a kind keeps to itself may be forgotten when the helm changes hands.

## What happened, for the view, the court and the errands: the value of a TROUBLE event.
## HURT: it did something to who. SLIP: who got it wrong. HIT: a good move of who. HELP: a duck
## helps.
enum Beat { COMES, HERE, HURT, SLIP, HIT, MOVES, HELP, BEATEN, PLEASED, WON }

## oar(): the seat is nobody's business of this trouble.
const FREE: float = INF
## How long the end of it stays in the picture.
const LAST: int = 84
const BEATS: int = 16
const SLOTS: int = 8

var now: TroubleRecord = TroubleRecord.new()
## Ticks since the phase began.
var ticks: int = 0
## How much longer everything takes than the table says.
var ease: float = 1.0
## Who ended it, NOBODY for the ducks or for nobody.
var hero: int = TroubleRecord.NOBODY
## The end stays in the picture for so long.
var linger: int = LAST

## The diary has it.
var is_noted: bool = false

var _rng: SimRng


## at: (kind, twist, y, 0) of the river. mood: how it ended the last time.
func begin(leg: LegSim, at: Vector4, mood: int, rng: SimRng) -> void:
	_rng = rng
	now.kind = roundi(at.x)
	now.twist = roundi(at.y)
	now.mood = clampi(mood, 0, TroubleRecord.Mood.WON) as TroubleRecord.Mood
	fit(leg)
	_arrive(leg, at.z)
	tell(leg, Beat.COMES)


## Goes on from a picture of it.
func adopt(leg: LegSim, picture: TroubleRecord, rng: SimRng) -> void:
	_rng = rng
	now = picture.copy()
	fit(leg)


func fit(leg: LegSim) -> void:
	ease = TroubleDefs.FIRST_TIME if now.mood == TroubleRecord.Mood.FIRST else 1.0
	ease *= TroubleDefs.LONE if leg.is_lone() else 1.0


func step(leg: LegSim) -> void:
	ticks += 1
	if not now.is_over():
		_step(leg)


## True when the end of it has been seen.
func is_gone() -> bool:
	return now.is_over() and ticks > linger


## Somebody honked.
func honked(_leg: LegSim, _slot: int) -> void:
	pass


## Somebody on their feet with empty hands pressed grab. True when it meant this.
func grabbed(_leg: LegSim, _member: CrewMember) -> bool:
	return false


## A stroke began at a seat.
func stroked(_leg: LegSim, _seat: int, _is_forward: bool) -> void:
	pass


## A pair of strokes in sync.
func synced(_leg: LegSim, _seat: int) -> void:
	pass


## A crate went over the rail out of somebody's hands: the price of peace for everybody.
func fed(leg: LegSim, crate: CrateState, slot: int) -> void:
	take(crate)
	now.goods = crate.id
	finish(leg, TroubleRecord.Phase.PLEASED, slot)


## Somebody put a crate on the deck.
func placed(_leg: LegSim, _crate: CrateState, _slot: int) -> void:
	pass


## The boat landed after a waterfall.
func landed(_leg: LegSim) -> void:
	pass


## What a seat's oar does because of this: FREE when it is up to the rower, else the stroke,
## negative backward and 0 for a blade out of the water.
func oar(_seat: int) -> float:
	return FREE


## True when somebody's own strokes at the seat move no water.
func is_gripped(_seat: int) -> bool:
	return false


## Somebody or something sits on this bench who does not belong there. On every machine.
static func is_taken(record: TroubleRecord, seat: int) -> bool:
	return (
		record.kind == TroubleDefs.Kind.GOOSE
		and record.phase == TroubleRecord.Phase.HERE
		and record.who == seat
	)


## Makes an event of it. who: whom it happened to. by: who did it. at: INF for where it is.
func tell(leg: LegSim, beat: Beat, who: int = -1, by: int = -1, at: Vector2 = Vector2.INF) -> void:
	var place: Vector2 = at
	if not at.is_finite():
		place = now.world(leg.boat.position, leg.boat.heading)
	leg.events.append(
		SimEvent.create(SimEvent.Type.TROUBLE, pack_who(who, by), pack(now.kind, beat), place)
	)


static func pack(kind: int, beat: Beat) -> float:
	return float(kind * BEATS + beat)


static func kind_of(value: float) -> int:
	return TroubleDefs.clamp_kind(roundi(value) / BEATS)


static func beat_of(value: float) -> Beat:
	return clampi(posmod(roundi(value), BEATS), 0, Beat.WON) as Beat


static func pack_who(who: int, by: int) -> int:
	return (who + 1) + (by + 1) * SLOTS


## Whom it happened to, -1 for nobody.
static func who_of(packed: int) -> int:
	return maxi(packed, 0) % SLOTS - 1


## Who did it, -1 for nobody.
static func by_of(packed: int) -> int:
	return mini(maxi(packed, 0) / SLOTS, SLOTS - 1) - 1


func enter(phase: TroubleRecord.Phase) -> void:
	now.phase = phase
	ticks = 0


func finish(leg: LegSim, phase: TroubleRecord.Phase, slot: int = -1) -> void:
	enter(phase)
	hero = slot
	match phase:
		TroubleRecord.Phase.BEATEN:
			tell(leg, Beat.BEATEN, -1, slot)
		TroubleRecord.Phase.PLEASED:
			tell(leg, Beat.PLEASED, -1, slot)
		TroubleRecord.Phase.WON:
			tell(leg, Beat.WON, now.who)


## The pump hit it with a jet of water.
func hosed(_leg: LegSim, _slot: int) -> void:
	pass


## The pole was planted on it.
func poled(_leg: LegSim, _slot: int) -> void:
	pass


## A rope or an arm across the river holds the boat at y, softly over the last meters.
static func hold(boat: BoatSim, y: float, soft: float = 5.0) -> void:
	var gap: float = DeedSim.jam_gap(boat, Vector3(0.0, 0.0, y))
	if gap > soft:
		return
	boat.velocity.y = minf(boat.velocity.y, maxf(gap, 0.0) * 1.4)
	boat.position.y += minf(gap, 0.0)


## The share of the time of the table that passes in a tick.
func pace(times: float = 1.0) -> float:
	return BoatSim.DT / maxf(TroubleDefs.SECONDS[now.kind] * ease * times, 0.1)


## A crate changes hands: it is nobody's cargo any more.
static func take(crate: CrateState) -> void:
	crate.zone = CrateState.Zone.LOST
	crate.holder = -1
	crate.level = 0
	crate.slide = Vector2.ZERO


## The crates one can take from the deck, the ones on top first asked by a score. Null for none.
## What somebody leans on (Station.Job.CARGO) stays where it is.
## The last crate of a boat is nobody's.
static func pick(leg: LegSim, score: Callable) -> CrateState:
	var best: CrateState = null
	var most: float = -INF
	if leg.cargo.aboard_count() <= 1:
		return null
	for crate: CrateState in leg.cargo.crates:
		if crate.zone != CrateState.Zone.DECK or crate.guarded or leg.cargo.is_covered(crate):
			continue
		var worth: float = score.call(crate)
		if worth > most:
			most = worth
			best = crate
	return best


static func price(crate: CrateState) -> float:
	return float(CrateDefs.payout(crate.type, crate.condition))


static func lightness(crate: CrateState) -> float:
	return -CrateDefs.MASS[crate.type]


## People who can do something: not away.
static func people(leg: LegSim) -> PackedInt32Array:
	var here: PackedInt32Array = PackedInt32Array()
	for member: CrewMember in leg.crew.members:
		if member.state != CrewMember.State.AWAY:
			here.append(member.slot)
	return here


func _arrive(_leg: LegSim, _y: float) -> void:
	pass


func _step(_leg: LegSim) -> void:
	pass
