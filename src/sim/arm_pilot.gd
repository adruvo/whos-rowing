class_name ArmPilot
extends RefCounted
## What an AutoPilot does about islands and piers: one of the crew says which arm pays best, one
## throws the parcel, one stands at the bow in the cave, everybody honks for the miller.

## COINS: the arm that is worth the most to this crew. LEFT, RIGHT: always that one. NOBODY: no
## word is said, to see what the signpost does with them.
enum Taste { COINS, LEFT, RIGHT, NOBODY }

## Ticks between two chances of the crew to honk together, and between the first and the next one.
const CHOIR: int = 78
const LATE: int = 7
const LEAD: float = 26.0
const PAUSE: int = 9
## How far (m) from the pier the arms go back, and by how much people miss: share and radians.
const FROM: float = 9.0
const ERROR: float = 0.3
const ERROR_WAY: float = 0.3
const BOW: Vector2 = Vector2(0.4, 2.7)
const RAIL: float = 0.8
## What the crew thinks an arm brings (coins), see worth().
const HIT: float = 0.65
const CATCH_CREEK: float = 0.5
const CATCH_CAVE: float = 0.56
const NEXT_PARCEL: float = 11.0

var taste: Taste = Taste.COINS
## False: nobody ever throws a parcel.
var throws: bool = true
var slot: int = 0

var _input: PlayerInput
var _rng: SimRng
var _heading: float = 0.0
var _pause: int = 0
var _told: int = -1
var _miss: Vector2 = Vector2.ZERO


func _init(new_slot: int, new_input: PlayerInput, seed_value: int) -> void:
	slot = new_slot
	_input = new_input
	_rng = SimRng.new(seed_value * 31 + new_slot)


## True when this one is busy and does not row now.
func act(leg: LegSim, me: CrewMember) -> bool:
	_pause = maxi(_pause - 1, 0)
	_heading = leg.boat.heading
	if leg.phase != LegSim.Phase.RIVER:
		_told = -1
		return false
	var people: PackedInt32Array = Trouble.people(leg)
	if people.is_empty() or me.state > CrewMember.State.STANDING:
		return false
	if people[0] == slot:
		_choose(leg)
	var last: int = people[people.size() - 1]
	var hand: int = people[maxi(people.size() - 2, 0)]
	var fork: RiverFork = leg.river.fork_at(leg.boat.position.y)
	# For a moment behind an island the river still knows the side, but there is no arm any more.
	if leg.river.side != 0 and fork != null:
		var kind: RiverFork.Arm = fork.arm(leg.river.side)
		if kind == RiverFork.Arm.MILL:
			_wake(leg, fork, people)
		elif kind == RiverFork.Arm.CAVE and people.size() > 1 and last == slot:
			if leg.boat.position.y < fork.end - RiverFork.DARK_TO:
				# The lantern hangs on the pole: whoever lights the way also pushes the stones off.
				if _stand(me, BOW, 0.4):
					var reach: float = StationSim.pole_reach(leg.spec)
					var at: Vector2 = leg.boat.position
					var stone: Vector2 = PolePush.target(leg.river, at, _heading, reach)
					_input.row = 1.0 if stone != Vector2.INF else 0.0
				return true
		var reaches: bool = kind == RiverFork.Arm.CAVE or kind == RiverFork.Arm.CREEK
		if reaches and hand == slot and me.held < 0 and _fish(leg, me):
			return true
	return throws and last == slot and _serve(leg, me)


## Says left or right as soon as the sign can be read.
func _choose(leg: LegSim) -> void:
	if taste == Taste.NOBODY or leg.river.side != 0:
		return
	var fork: RiverFork = leg.river.fork_ahead(leg.boat.position.y, RiverFork.READ - 4.0)
	if fork == null or _told == roundi(fork.start):
		return
	_told = roundi(fork.start)
	var is_left: bool = taste == Taste.LEFT
	if taste == Taste.COINS:
		is_left = worth(leg, fork, -1) > worth(leg, fork, 1)
	leg.hear(slot, CallDefs.Call.LEFT if is_left else CallDefs.Call.RIGHT)


## What a crew can expect from an arm (coins), as somebody would guess it from the boat: what is
## there for them, less what it can cost them.
static func worth(leg: LegSim, fork: RiverFork, side: int) -> float:
	var hull: float = leg.boat.hull / leg.spec.hull_max
	var cargo: float = 0.0
	var fragile: int = 0
	for crate: CrateState in leg.cargo.crates:
		if crate.is_aboard():
			cargo += float(CrateDefs.payout(crate.type, crate.condition))
			fragile += 1 if CrateDefs.is_fragile(crate.type) else 0
	var fear: float = cargo * lerpf(0.12, 0.01, hull) + 2.0 * float(fragile)
	match fork.arm(side):
		RiverFork.Arm.SHORT_CUT:
			# With people in the middle the crates stay where they are.
			var hands: float = 0.8 if leg.crew.active_count() > 2 else 1.0
			return 35.0 - fear * hands
		RiverFork.Arm.VILLAGE:
			for index: int in leg.river.piers.size():
				var pier: Vector4 = leg.river.piers[index]
				if fork.holds(pier.y) and leg.river.side_at(Vector2(pier.x, pier.y)) == side:
					var id: int = leg.mail.crate_for(leg.river, index, leg.cargo)
					if id < 0:
						return -6.0
					# The crate would have paid at the yard as well; another one comes for it.
					var crate: CrateState = leg.cargo.crates[id]
					var more: int = (
						Mail.worth(crate, true) - CrateDefs.payout(crate.type, crate.condition)
					)
					return HIT * float(more) + NEXT_PARCEL
			return -6.0
		RiverFork.Arm.MILL:
			return (
				float(CrateDefs.VALUES[CrateDefs.index_of("flour")]) * 0.8
				- 18.0
				+ float(ArmSim.MILLER_TIP)
			)
	var found: float = 0.0
	for find: Vector4 in leg.river.finds:
		if fork.holds(find.y) and leg.river.side_at(Vector2(find.x, find.y)) == side:
			found += float(CrateDefs.VALUES[roundi(find.z)])
	if fork.arm(side) == RiverFork.Arm.CAVE:
		return found * CATCH_CAVE - fear
	# Two of the crew at the rail take the second buoy too, and keep the brothers off the own crates.
	var risk: float = 0.1 if leg.crew.active_count() > 2 else 0.14
	return found * CATCH_CREEK - cargo * risk


## Everybody counts to three and honks.
func _wake(leg: LegSim, fork: RiverFork, people: PackedInt32Array) -> void:
	var gap: float = fork.gate_y() - leg.boat.position.y - BoatSpec.HALF_LENGTH
	if leg.arms.awake > 0 or gap < -1.0 or gap > ArmSim.EARSHOT * 0.6:
		return
	if leg.tick % CHOIR == people.find(slot) * LATE:
		_input.press_honk()


## Somebody at the rail with long arms, when something floats by.
func _fish(leg: LegSim, me: CrewMember) -> bool:
	var best: Vector2 = Vector2.INF
	for crate: CrateState in leg.cargo.crates:
		if crate.zone != CrateState.Zone.MOORED or crate.arm == RiverFork.Arm.MILL:
			continue
		var at: Vector2 = leg.boat.to_local(crate.position)
		if at.y > -3.6 and at.y < 13.0 and absf(at.x) < 6.0 and at.y < best.y:
			best = at
	if not best.is_finite():
		return false
	var spot: Vector2 = Vector2(signf(best.x) * RAIL, clampf(best.y, -1.6, 1.8))
	if not _stand(me, spot, 0.3):
		return true
	if not CrewMotion.looks_out(me):
		_input.move = _keys(Vector2(signf(best.x) * 0.2, 0.0))
	elif me.position.distance_to(best) < CrewSim.WATER_REACH * 0.95:
		_grab()
	return true


## The parcel for the next pier.
func _serve(leg: LegSim, me: CrewMember) -> bool:
	var next: int = leg.mail.next_pier(leg.river, leg.boat.position.y - 5.0)
	if next < 0 or leg.river.piers[next].y - leg.boat.position.y > LEAD:
		return false
	var id: int = leg.mail.crate_for(leg.river, next, leg.cargo)
	if id < 0 or (leg.cargo.crates[id].holder != slot and me.held != id and _is_held(leg, id)):
		return false
	var crate: CrateState = leg.cargo.crates[id]
	if me.held >= 0 and me.held != id:
		_grab()
	elif me.held < 0 and leg.cargo.is_covered(crate):
		_clear(leg, me, crate)
	elif me.held < 0:
		_miss = Vector2(_rng.range_float(-ERROR, ERROR), _rng.range_float(-ERROR_WAY, ERROR_WAY))
		if _stand(me, crate.position, 0.8):
			_grab()
	else:
		var at: Vector2 = Vector2(leg.river.piers[next].x, leg.river.piers[next].y)
		var side: float = signf(leg.boat.to_local(at).x)
		if me.charge > 0 or _stand(me, Vector2(side * 0.6, me.position.y), 0.3):
			_aim(leg, me, at)
	return true


static func _is_held(leg: LegSim, id: int) -> bool:
	return leg.cargo.crates[id].zone == CrateState.Zone.HELD


## What stands on it goes somewhere else first.
func _clear(leg: LegSim, me: CrewMember, crate: CrateState) -> void:
	if _stand(me, crate.position, 0.8):
		if leg.cargo.nearest(CrateState.Zone.DECK, me.position, CrewSim.GRAB_REACH) != null:
			_grab()


## The arms go back until it is far enough, with an eye on how the boat runs.
func _aim(leg: LegSim, me: CrewMember, at: Vector2) -> void:
	var from: Vector2 = leg.boat.to_world(me.position)
	var way: Vector2 = at - from
	for round_number: int in 3:
		var seconds: float = float(ThrowAim.ticks_for(way.length())) * BoatSim.DT
		way = at - from - leg.boat.velocity * seconds
	var wanted: float = way.length() * (1.0 + _miss.x)
	var turned: Vector2 = leg.boat.direction_to_local(way).rotated(_miss.y)
	_input.move = _keys(turned.normalized())
	if me.charge == 0 and wanted > FROM:
		return
	if ThrowAim.reach(me.charge) < wanted and me.charge < ThrowAim.FULL:
		_input.row = 1.0


## Off the seat and to a spot. True when this one stands there.
func _stand(me: CrewMember, spot: Vector2, near: float) -> bool:
	if me.state == CrewMember.State.SEATED:
		if _pause == 0:
			_input.press_interact()
			_pause = PAUSE
		return false
	var way: Vector2 = spot - me.position
	if way.length() <= near:
		return true
	_input.move = _keys(way.normalized() if way.length() > 0.4 else way * 2.0)
	return false


func _keys(way: Vector2) -> Vector2:
	var world: Vector2 = way.rotated(-_heading)
	return Vector2(world.x, -world.y)


func _grab() -> void:
	if _pause == 0:
		_input.press_grab()
		_pause = PAUSE
