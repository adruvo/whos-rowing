class_name DeedSim
extends RefCounted
## The rules of what only the whole crew can do (Deeds). Reads the events of the tick, so it needs
## to know nothing about oars and buttons, and moves the boat only where one of them holds it.

## A jam: strokes in sync it takes, by the pairs of oars aboard, and how long it holds a crew that
## never finds one beat.
const HEAVES: int = 1
const HEAVES_PER_PAIR: int = 2
const JAM_REACH: float = 2.6
const JAM_TICKS: int = 15 * 30
## Somebody alone has nobody to agree with: no boat with one person stands for long.
const JAM_TICKS_LONE: int = 6 * 30
## The boat slows down in front of the jam over this distance and leaves it with this speed.
const JAM_SOFT: float = 4.0
const JAM_BURST: float = 2.6
## So far behind the boat (m) a place is no longer the next one.
const BEHIND: float = 8.5
## On the brink: whoever is behind this line (boat axes) holds the boat back.
const BOW_LINE: float = 0.5
const BRINK_TICKS: int = 14 * 30
const BRINK_LOOK: float = 60.0
## _active right after a picture was taken over: what was done so far still counts.
const ADOPTED: int = -2

## One bit per place in river.deeds: done together, or over without the crew.
var done: int = 0
var failed: int = 0
## Heaves so far.
var progress: int = 0
## Everything the crew did together on this leg.
var count: int = 0
## True while the boat hangs over the edge of a waterfall.
var hanging: bool = false

var _active: int = -1
var _ticks: int = 0


## After the boat has moved and before the crates feel it.
func step(leg: LegSim) -> void:
	var syncs: int = 0
	for event: SimEvent in leg.events:
		if event.type == SimEvent.Type.SYNC:
			syncs += 1
	hanging = false
	leg.boat.brink = INF
	var next: int = _next(leg)
	if next != _active:
		progress = progress if _active == ADOPTED else 0
		_active = next
		_ticks = 0
	if next >= 0:
		match Deeds.kind_of(leg.river.deeds[next]):
			Deeds.Kind.JAM:
				_jam(leg, next, syncs)
			Deeds.Kind.BRINK:
				_brink(leg, next)


## The state in twelve bits and a flag, for the snapshot.
func packed() -> int:
	return done | failed << 4 | mini(progress, 15) << 8 | int(hanging) << 12


## A guest who takes the helm goes on with what was on the last picture.
func adopt(bits: int) -> void:
	done = bits & 15
	failed = (bits >> 4) & 15
	count = Ducklings.count(done)
	progress = progress_of(bits)
	_active = ADOPTED


## The place is behind the crew: done, or rowed past. bits: packed().
static func is_over(bits: int, index: int) -> bool:
	return (bits | bits >> 4) & (1 << index) != 0


static func was_done(bits: int, index: int) -> bool:
	return bits & (1 << index) != 0


static func progress_of(bits: int) -> int:
	return (bits >> 8) & 15


static func is_hanging(bits: int) -> bool:
	return bits & (1 << 12) != 0


## The first place the boat has not left behind yet, -1 when there is none.
static func next_of(river: River, bits: int, y: float) -> int:
	for index: int in river.deeds.size():
		var behind: float = BEHIND
		if not is_over(bits, index) and river.deeds[index].z > y - behind:
			return index
	return -1


## Strokes in sync a jam takes with so many oars.
static func heaves(oars: int, lone: bool, first_leg: bool) -> int:
	var pairs: int = 1 if lone else maxi(oars / 2, 1)
	return HEAVES + HEAVES_PER_PAIR * pairs - (1 if first_leg else 0)


static func heaves_of(leg: LegSim) -> int:
	var river: River = leg.river
	return heaves(leg.oars.size(), leg.is_lone(), river.river_index + river.leg_index == 0)


## How far the bow is from a jam (m).
static func jam_gap(boat: BoatSim, jam: Vector3) -> float:
	var ahead: float = (
		absf(cos(boat.heading)) * BoatSpec.HALF_LENGTH
		+ absf(sin(boat.heading)) * BoatSpec.HALF_WIDTH
	)
	return jam.z - 0.5 - boat.position.y - ahead


## Everybody who is aboard stands or sits in front of the line. Nobody aboard: no.
static func is_bow_heavy(leg: LegSim) -> bool:
	var there: int = 0
	for member: CrewMember in leg.crew.members:
		if member.state == CrewMember.State.STANDING or member.state == CrewMember.State.SEATED:
			if member.position.y < BOW_LINE:
				return false
			there += 1
	return there > 0


func _next(leg: LegSim) -> int:
	return next_of(leg.river, done | failed << 4, leg.boat.position.y)


func _finish(leg: LegSim, index: int, together: bool) -> void:
	var kind: Deeds.Kind = Deeds.kind_of(leg.river.deeds[index])
	if together:
		done |= 1 << index
		_tell(leg, kind)
	else:
		failed |= 1 << index


func _tell(leg: LegSim, kind: Deeds.Kind) -> void:
	count += 1
	leg.events.append(SimEvent.create(SimEvent.Type.DEED, kind, float(count), leg.boat.position))


func _jam(leg: LegSim, index: int, syncs: int) -> void:
	var boat: BoatSim = leg.boat
	var gap: float = jam_gap(boat, leg.river.deeds[index])
	if gap > JAM_SOFT:
		return
	boat.velocity.y = minf(boat.velocity.y, maxf(gap, 0.0) * 1.4)
	boat.position.y += minf(gap, 0.0)
	if gap > JAM_REACH:
		return
	_ticks += 1
	if syncs > 0:
		progress += syncs
		var need: int = heaves_of(leg)
		leg.events.append(
			SimEvent.create(
				SimEvent.Type.HEAVE, mini(progress, need), float(need), leg.boat.position
			)
		)
		if progress >= need:
			_finish(leg, index, true)
			boat.velocity += leg.river.tangent_at(boat.position.y) * JAM_BURST
			return
	if _ticks > (JAM_TICKS_LONE if leg.is_lone() else JAM_TICKS):
		_finish(leg, index, false)


func _brink(leg: LegSim, index: int) -> void:
	var boat: BoatSim = leg.boat
	var edge: float = leg.river.deeds[index].z
	if boat.is_airborne() or edge - boat.position.y > BRINK_LOOK:
		return
	boat.brink = edge - 0.02
	if not boat.on_brink:
		return
	hanging = true
	_ticks += 1
	var heavy: bool = is_bow_heavy(leg)
	progress = progress + 1 if heavy else 0
	# The bow goes down slowly, that half a second is the joke.
	if progress < 14 and _ticks < BRINK_TICKS:
		return
	_finish(leg, index, heavy)
	hanging = false
	progress = 0
	boat.brink = INF
	boat.position.y = edge + 0.02
