class_name ThrowSim
extends RefCounted
## Crates in the air and who catches them. LegSim steps it once per tick after the crew.

## Event value of a CATCH: what became of the crate.
enum End { MISS, FRIEND, HEAD, DECK, RIGHT, WRONG, TUB }

const MOST: int = 3
## A crate for the boat comes down on one of the middle places of the deck.
const DECK_SPREAD: float = 0.7
## Who of an event when somebody on a pier did it.
const PIER: int = ThrowRecord.PIER
## The number of the miller among those who are not in the boat.
const CHUTE: int = 7
const TUB_REACH: float = 2.6

var flying: Array[ThrowRecord] = []


## The place in the world where a crate from these hands would come down.
static func aim(leg: LegSim, member: CrewMember, distance: float) -> Vector2:
	var boat: BoatSim = leg.boat
	var from: Vector2 = boat.to_world(member.position)
	var way: Vector2 = (
		boat.right() * member.facing_vector().x + boat.forward() * member.facing_vector().y
	)
	var at: Vector2 = ThrowAim.goal(from, way, distance, boat.velocity)
	var near: PackedVector2Array = ThrowAim.catchers(leg.river, from, leg.troubles.records())
	return ThrowAim.helped(at, near, leg.spec.has_jugglers)


## Somebody let go of the button.
func from_hands(leg: LegSim, member: CrewMember, charge: int) -> void:
	if member.held < 0 or flying.size() >= MOST:
		return
	var crate: CrateState = leg.cargo.crates[member.held]
	var distance: float = ThrowAim.reach(charge)
	var made: ThrowRecord = ThrowRecord.new()
	made.goal = member.position + member.facing_vector() * distance
	made.is_aboard = not CrewMotion.is_off_deck(made.goal)
	if not made.is_aboard:
		made.goal = aim(leg, member, distance)
	member.held = -1
	_launch(leg, crate, made, member.slot, leg.boat.to_world(member.position), distance)


## Somebody on a pier throws something to the boat, or after it.
func from_pier(leg: LegSim, crate: CrateState, pier: int, at: Vector2, rng: SimRng) -> void:
	var made: ThrowRecord = ThrowRecord.new()
	var distance: float = at.distance_to(leg.boat.position)
	made.is_aboard = distance < Mail.REACH
	made.goal = Vector2(rng.range_float(-DECK_SPREAD, DECK_SPREAD), rng.range_float(-1.0, 1.0))
	if not made.is_aboard:
		made.goal = at + (leg.boat.position - at).normalized() * ThrowAim.FAR
	_launch(leg, crate, made, PIER + pier, at, distance)


## The sack of the miller.
func from_chute(leg: LegSim, crate: CrateState) -> void:
	var made: ThrowRecord = ThrowRecord.new()
	made.is_aboard = true
	made.goal = Vector2(0.0, -0.4)
	_launch(leg, crate, made, PIER + CHUTE, crate.position, 5.0)


func _launch(
	leg: LegSim, crate: CrateState, made: ThrowRecord, by: int, from: Vector2, distance: float
) -> void:
	made.crate = crate.id
	made.by = by
	made.from = from
	made.total = ThrowAim.ticks_for(minf(distance, Mail.REACH))
	crate.zone = CrateState.Zone.AIR
	crate.holder = -1
	crate.level = 0
	crate.slide = Vector2.ZERO
	crate.position = from
	flying.append(made)
	leg.events.append(SimEvent.create(SimEvent.Type.THROW, by, float(crate.id), from))


func step(leg: LegSim) -> void:
	for thrower: Vector2i in leg.crew.throwers:
		from_hands(leg, leg.crew.members[thrower.x], thrower.y)
	for index: int in range(flying.size() - 1, -1, -1):
		var one: ThrowRecord = flying[index]
		var crate: CrateState = leg.cargo.crates[one.crate]
		one.ticks += 1
		var goal: Vector2 = one.world_goal(leg.boat.position, leg.boat.heading)
		crate.position = one.from.lerp(goal, one.share())
		if one.ticks >= one.total:
			flying.remove_at(index)
			_land(leg, one, crate, goal)


func _land(leg: LegSim, one: ThrowRecord, crate: CrateState, at: Vector2) -> void:
	var end: End = End.MISS
	var who: int = one.by
	var local: Vector2 = leg.boat.to_local(at)
	var pier: int = -1 if one.by >= PIER else Mail.pier_near(leg.river, at, ThrowAim.CATCH)
	if pier >= 0:
		end = End.RIGHT if leg.mail.caught(leg.river, crate, pier) else End.WRONG
		who = PIER + pier
	elif one.is_aboard or not CrewMotion.is_off_deck(local):
		var friend: CrewMember = _catcher(leg, local, one.by)
		if friend != null:
			end = End.FRIEND if friend.state == CrewMember.State.STANDING else End.HEAD
			who = friend.slot
			crate.zone = CrateState.Zone.HELD
			crate.holder = friend.slot
			friend.held = crate.id
			if end == End.HEAD:
				leg.crew.pranks.crown(friend.slot)
		elif leg.cargo.place_on_deck(crate, local) or _put_somewhere(leg.cargo, crate, local):
			end = End.DECK
	if end == End.MISS:
		leg.cargo.drop_in_water(crate, at)
		if one.by < PIER and leg.troubles.hit(leg, crate, one.by):
			end = End.TUB
	if one.by < PIER and pier < 0 and leg.mail.next_pier(leg.river, at.y - 6.0) >= 0:
		leg.mail.tries += 1 if end == End.MISS else 0
	leg.events.append(
		SimEvent.create(SimEvent.Type.CATCH, one.by, float(end * SimEvent.DUCK + who), at)
	)


static func _put_somewhere(cargo: CargoSim, crate: CrateState, local: Vector2) -> bool:
	var spot: Vector2 = cargo.free_spot(local.y)
	return spot.is_finite() and cargo.place_on_deck(crate, spot)


## Whoever stands or sits where it comes down, with nothing in the hands.
static func _catcher(leg: LegSim, local: Vector2, by: int) -> CrewMember:
	var best: CrewMember = null
	var least: float = ThrowAim.FRIEND_CATCH
	if leg.spec.has_jugglers:
		least *= ThrowAim.JUGGLED_CATCH
	for member: CrewMember in leg.crew.members:
		if member.slot == by or member.held >= 0 or member.state > CrewMember.State.STANDING:
			continue
		var away: float = member.position.distance_to(local)
		if member.state == CrewMember.State.SEATED:
			away += 0.7
		if away < least:
			least = away
			best = member
	return best


static func end_of(value: float) -> End:
	return clampi(roundi(value) / SimEvent.DUCK, 0, End.size() - 1) as End


static func who_in(value: float) -> int:
	return maxi(roundi(value), 0) % SimEvent.DUCK


func records() -> Array[ThrowRecord]:
	var list: Array[ThrowRecord] = []
	for one: ThrowRecord in flying:
		list.append(one.copy())
	return list


## Goes on from a picture: the rest of the flight starts where the crate is.
func adopt(leg: LegSim, list: Array[ThrowRecord]) -> void:
	flying.clear()
	for one: ThrowRecord in list:
		if one.crate >= leg.cargo.crates.size() or flying.size() >= MOST:
			continue
		var crate: CrateState = leg.cargo.crates[one.crate]
		if crate.zone != CrateState.Zone.AIR:
			continue
		var made: ThrowRecord = one.copy()
		made.from = crate.position
		made.total = maxi(one.total - one.ticks, 1)
		made.ticks = 0
		flying.append(made)
