class_name TroubleBeavers
extends Trouble
## Nibble & Sons, carpentry. They climb aboard and gnaw at a crate, or at the plug of the hull. A
## honk freezes them with their paws on their ears, then somebody can throw them out one by one.
##
## Record: count one bit per beaver aboard, goods the crate (NOBODY for the plug), progress how far
## through it they are, way 0 awake, 1 frozen, 2 deaf with ear muffs on.

enum Ears { OPEN, SHUT, MUFFED }

const SWIM_SPEED: float = 5.0
const FROZEN: int = 66
## They get used to it: every honk freezes them for so much less, and after some of them somebody
## puts ear muffs on all of them.
const FROZEN_LESS: int = 10
const HONKS: int = 4
const REACH: float = 1.35
const SLAP: int = 12
## Where they sit around the crate, in boat axes.
const SPOTS: PackedVector2Array = [Vector2(-0.74, 0.1), Vector2(0.74, -0.1), Vector2(0.0, 0.8)]
const PLUG: Vector2 = Vector2(0.0, -1.85)
## Water that comes in around the plug per second, and all at once when it is out.
const LEAK: float = 0.03
const FLOOD: float = 0.34
const CRACKED: float = 0.5

var _frozen: int = 0
var _honks: int = 0
var _has_cracked: bool = false


## Where beaver number index sits, in boat axes.
static func spot(record: TroubleRecord, index: int) -> Vector2:
	var at: Vector2 = record.place + SPOTS[index % SPOTS.size()]
	return Vector2(
		clampf(at.x, -BoatSpec.HALF_WIDTH + 0.2, BoatSpec.HALF_WIDTH - 0.2),
		clampf(at.y, -BoatSpec.HALF_LENGTH + 0.4, BoatSpec.HALF_LENGTH - 0.4)
	)


func _arrive(leg: LegSim, _y: float) -> void:
	var boat: BoatSim = leg.boat
	var y: float = boat.position.y + 11.0
	var half: float = leg.river.half_width_at(y)
	now.place = Vector2(leg.river.center_at(y) + now.side() * (half - 0.8), y)
	var many: int = 2
	if TroubleDefs.stage(leg.river.river_index, leg.river.leg_index) == 0 or leg.is_lone():
		many = 1
	elif people(leg).size() > 2 and leg.river.river_index > 0:
		many = 3
	now.count = (1 << many) - 1
	if now.mood == TroubleRecord.Mood.BEATEN:
		now.way = float(Ears.MUFFED)


func _step(leg: LegSim) -> void:
	if now.phase == TroubleRecord.Phase.COMING:
		_swim(leg)
		return
	if _frozen > 0:
		_frozen -= 1
		if _frozen == 0:
			now.way = float(Ears.OPEN if _honks < HONKS else Ears.MUFFED)
		return
	var crate: CrateState = _crate(leg)
	if now.goods != TroubleRecord.NOBODY and crate == null:
		_look_for_wood(leg)
		return
	if crate != null:
		now.place = crate.position
		if crate.guarded:
			# Somebody leans on it with both arms: no way to get at it.
			return
	else:
		leg.bilge.add(LEAK * BoatSim.DT)
	now.progress = minf(now.progress + pace(), 1.0)
	if crate != null and now.progress >= CRACKED and not _has_cracked:
		_has_cracked = true
		crate.condition = maxf(crate.condition - CrateDefs.CRACK_STEP, CrateDefs.CONDITION_FLOOR)
		tell(leg, Beat.HURT)
	if now.progress >= 1.0:
		if crate != null:
			take(crate)
		else:
			leg.bilge.add(FLOOD)
		finish(leg, TroubleRecord.Phase.WON)


func honked(leg: LegSim, slot: int) -> void:
	if now.phase != TroubleRecord.Phase.HERE or roundi(now.way) != Ears.OPEN:
		return
	_honks += 1
	_frozen = maxi(FROZEN - FROZEN_LESS * (_honks - 1), 20)
	if RiverDefs.is_frosty(leg.river.river_index):
		_frozen = roundi(float(_frozen) * TroubleDefs.COLD)
	now.way = float(Ears.SHUT)
	tell(leg, Beat.HIT, -1, slot)


func grabbed(leg: LegSim, member: CrewMember) -> bool:
	if now.phase != TroubleRecord.Phase.HERE:
		return false
	var nearest: int = -1
	var least: float = REACH
	for index: int in SPOTS.size():
		var away: float = spot(now, index).distance_to(member.position)
		if now.count & (1 << index) and away < least:
			least = away
			nearest = index
	if nearest < 0:
		return false
	var at: Vector2 = leg.boat.to_world(spot(now, nearest))
	if roundi(now.way) == Ears.OPEN:
		member.stun = SLAP
		member.slide = (member.position - spot(now, nearest)).normalized() * 1.2
		tell(leg, Beat.SLIP, member.slot, -1, at)
		return true
	now.count &= ~(1 << nearest)
	tell(leg, Beat.HIT, nearest, member.slot, at)
	if now.count == 0:
		finish(leg, TroubleRecord.Phase.BEATEN, member.slot)
	return true


## A waterfall throws everybody out who holds on with teeth only.
func landed(leg: LegSim) -> void:
	if now.phase == TroubleRecord.Phase.HERE:
		now.count = 0
		finish(leg, TroubleRecord.Phase.BEATEN)


func _swim(leg: LegSim) -> void:
	var rail: Vector2 = leg.boat.to_world(Vector2(now.side() * BoatSpec.HALF_WIDTH, -0.4))
	var speed: float = SWIM_SPEED + leg.boat.velocity.length()
	now.place = now.place.move_toward(rail, speed * BoatSim.DT)
	if now.place.distance_to(rail) > 0.4 or leg.boat.is_airborne():
		return
	now.is_aboard = true
	enter(TroubleRecord.Phase.HERE)
	if now.is_variant() and leg.river.river_index + leg.river.leg_index > 0:
		now.place = PLUG
	else:
		_look_for_wood(leg)
	tell(leg, Beat.HERE)


func _crate(leg: LegSim) -> CrateState:
	if now.goods < 0 or now.goods >= leg.cargo.crates.size():
		return null
	var crate: CrateState = leg.cargo.crates[now.goods]
	return crate if crate.zone == CrateState.Zone.DECK else null


## The crate is gone, or in somebody's arms: the next one, and half of the work begins again.
func _look_for_wood(leg: LegSim) -> void:
	var here: Vector2 = now.place
	var crate: CrateState = pick(
		leg, func(one: CrateState) -> float: return -one.position.distance_to(here)
	)
	now.progress *= 0.5
	_has_cracked = false
	if crate == null:
		now.goods = TroubleRecord.NOBODY
		now.place = PLUG
		return
	now.goods = crate.id
	now.place = crate.position
