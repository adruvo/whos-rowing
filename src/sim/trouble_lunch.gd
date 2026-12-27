class_name TroubleLunch
extends Trouble
## The kraken's lunch. Auntie lies across the mouth of the river and points at a crate: that one
## goes over the rail, and no other. The wrong one she spits out. Who lets her wait gets a bath and
## a broken oar.
##
## Record: place the middle of the arm across the river, goods the crate she wants, progress her
## patience, count the courses she had, and 8 more when she was angry once.

## By the number of the crew: how many courses she wants, and how much longer she waits for one.
const COURSES: PackedByteArray = [2, 2, 3, 4]
const PATIENCE: PackedFloat32Array = [1.9, 1.5, 1.1, 1.0]
## Let her wait twice and there is no lunch.
const MOST_ANGER: int = 2
const REACH: float = 3.0
const SPIT: Vector2 = Vector2(2.6, 1.5)
const BATH: float = 0.3
const NAP: int = 40
## The first order takes a while to understand.
const FIRST: float = 1.4

var _nap: int = NAP


static func courses(record: TroubleRecord) -> int:
	return record.count & 7


static func anger(record: TroubleRecord) -> int:
	return record.count >> 3


static func wanted(leg: LegSim) -> int:
	return COURSES[clampi(leg.crew.active_count(), 1, COURSES.size()) - 1]


func _arrive(leg: LegSim, y: float) -> void:
	now.place = Vector2(leg.river.center_at(y), y)
	# What she ate counts as arrived: she stays in the picture until the finish.
	linger = 60 * LegSim.TICKS_PER_SECOND


func _step(leg: LegSim) -> void:
	hold(leg.boat, now.place.y)
	if now.phase == TroubleRecord.Phase.COMING:
		if DeedSim.jam_gap(leg.boat, Vector3(0.0, 0.0, now.place.y)) < REACH:
			enter(TroubleRecord.Phase.HERE)
			tell(leg, Beat.HERE)
		return
	if _nap > 0:
		_nap -= 1
		if _nap == 0:
			_order(leg)
		return
	if now.goods < 0 or not leg.cargo.crates[now.goods].is_aboard():
		_order(leg)
		return
	var waits: float = StageDefs.for_crew(PATIENCE, leg.crew.active_count())
	now.progress = minf(now.progress + pace(waits * (FIRST if now.count == 0 else 1.0)), 1.0)
	if now.progress >= 1.0:
		_rage(leg)


func _order(leg: LegSim) -> void:
	var free: PackedInt32Array = PackedInt32Array()
	var dear: int = ContractDefs.extra_type(leg.contract)
	for crate: CrateState in leg.cargo.crates:
		if crate.zone != CrateState.Zone.DECK or leg.cargo.is_covered(crate):
			continue
		if crate.type != dear or ContractDefs.extra_count(leg.contract) == 0:
			free.append(crate.id)
	now.progress = 0.0
	if free.is_empty() or leg.cargo.aboard_count() <= 1:
		finish(leg, TroubleRecord.Phase.PLEASED)
		return
	now.goods = free[_rng.pick_index(free.size())]
	tell(leg, Beat.MOVES, now.goods)


func fed(leg: LegSim, crate: CrateState, slot: int) -> void:
	if now.phase != TroubleRecord.Phase.HERE:
		return
	var is_right: bool = crate.id == now.goods
	if is_right:
		take(crate)
	else:
		# Not what she ordered: she spits it out beside the boat.
		var side: float = signf(leg.boat.to_local(crate.position).x)
		leg.cargo.drop_in_water(crate, leg.boat.to_world(SPIT * Vector2(side, 1.0)))
	now.goods = TroubleRecord.NOBODY
	_nap = NAP
	if not is_right:
		now.progress = 0.0
		tell(leg, Beat.SLIP, slot)
		return
	now.count += 1
	now.progress = 0.0
	tell(leg, Beat.HIT, -1, slot)
	if courses(now) >= wanted(leg):
		finish(leg, TroubleRecord.Phase.PLEASED, slot)


func _rage(leg: LegSim) -> void:
	now.count += 8
	now.progress = 0.0
	now.goods = TroubleRecord.NOBODY
	_nap = NAP
	leg.bilge.add(BATH)
	for seat: int in leg.oars.size():
		if leg.troubles.broken & (1 << seat) == 0:
			leg.troubles.broken |= 1 << seat
			break
	tell(leg, Beat.HURT)
	if anger(now) >= MOST_ANGER:
		finish(leg, TroubleRecord.Phase.WON)
