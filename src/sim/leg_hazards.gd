class_name LegHazards
extends RefCounted
## The rules of a leg that came with the newer rivers and boats: floe doors the crew waits
## for, the racing shell that rocks and tips, the ducks' buckets. Kept apart from LegSim, which
## steps them in its fixed order.

## Racing shell: a stroke in sync takes this share of the rocking away; tipped over, the
## hull comes back to this much roll, a splash of water comes in and loose crates slide.
const ROLL_SYNC: float = 0.25
const TIP_SETTLE: float = 0.35
const TIP_WATER: float = 0.06
const TIP_SHOVE: float = 1.6
## Floe doors: how far ahead the crew looks, and how close a door must be to row on through.
const FLOE_LOOK: float = 22.0
## The pole reaches a door that is shut from here (m).
const DOOR_NEAR: float = 4.4
const FLOE_COMMIT: float = 3.0
## A waiting crew that starts to row reaches about this speed (m/s): a slow boat is judged
## as it will go, or it would wait for a door that is never open long enough.
const FLOE_CRUISE: float = 2.6
const FLOE_CAREFUL: float = 2.3
const FLOE_SAMPLES: int = 6
## Contracts: the last stretch that counts for stern first, the part of the river the
## lookout stands through.
const STERN_STRETCH: float = 15.0
const LOOKOUT_FROM: float = 0.75
## Share of the tiller a duck uses when no person holds it.
const DUCK_TILLER: float = 0.6
## This close to an edge (m) it only holds the boat straight.
const DUCK_BRINK: float = 14.0
## A tiller wants water that streams past it: the boat must go this fast through it (m/s).
const DUCK_WAY: float = 0.5


## True when the next floe door will be shut by the time the boat gets there at its speed:
## the crew should hold the boat now. A door closer than FLOE_COMMIT is rowed through.
static func floe_wait(leg: LegSim) -> bool:
	var river: River = leg.river
	if river.floe_gates.is_empty() or leg.phase != LegSim.Phase.RIVER:
		return false
	# The ice gives way to somebody alone (BoatSim.FLOE_YIELD): rowing on is quicker than waiting.
	if leg.is_lone():
		return false
	var bow: float = leg.boat.position.y + BoatSpec.HALF_LENGTH
	if river.shut >= 0 and river.shut_gap < River.FLOE_PASS:
		# It opens for nobody but the pole: go near enough for that, and no nearer.
		var door: float = river.floe_gates[river.shut].x - bow
		if door > -BoatSpec.HALF_LENGTH and door < FLOE_LOOK:
			return door < DOOR_NEAR
	var gate: int = river.next_floe_gate(bow + FLOE_COMMIT)
	if gate >= river.floe_gates.size():
		return false
	var distance: float = river.floe_gates[gate].x - bow
	if distance > FLOE_LOOK:
		return false
	# The bow reaches the floes at the hopeful speed, the stern leaves them at a careful one.
	var ticks: float = float(LegSim.TICKS_PER_SECOND)
	var reach: float = maxf(distance - River.FLOE_RADIUS, 0.0)
	var enter: float = reach / maxf(leg.boat.velocity.y, FLOE_CRUISE) * ticks
	var clear: float = BoatSpec.HALF_LENGTH * 2.0 + River.FLOE_RADIUS + distance
	var leave: float = clear / maxf(leg.boat.velocity.y, FLOE_CAREFUL) * ticks
	for part: int in FLOE_SAMPLES + 1:
		var at: float = lerpf(enter, leave, float(part) / float(FLOE_SAMPLES))
		if not river.floe_open(gate, river.clock + at):
			return true
	return false


## A stroke started at a seat. On the racing shell an answered stroke steadies the hull, one
## that nobody answers rocks it toward its own side.
static func rock(leg: LegSim, seat: int, answered: bool) -> void:
	if leg.spec.roll_kick <= 0.0:
		return
	if answered:
		leg.boat.roll *= ROLL_SYNC
	else:
		var depth: float = leg.oars[seat].depth
		leg.boat.roll += float(BoatSpec.seat_side(seat)) * leg.spec.roll_kick * depth


## After the boat moved: the pump, the floes it touched and a shell that rocked over.
static func after_boat(leg: LegSim) -> void:
	var boat: BoatSim = leg.boat
	if boat.floe_hit and not leg.on_floe:
		leg.floe_hits += 1
		leg.events.append(SimEvent.create(SimEvent.Type.FLOE, -1, boat.bump, boat.bump_point))
	leg.on_floe = boat.floe_hit
	if boat.rammed >= 0:
		leg.events.append(
			SimEvent.create(SimEvent.Type.ROCK_BREAK, -1, float(boat.rammed), boat.position)
		)
	leg.bank.step(boat)
	if boat.bump >= Ducklings.SCARE:
		_scare_a_duckling(leg)
	_meet_ducklings(leg)
	if absf(boat.roll) >= 1.0:
		tip(leg)
	leg.deeds.step(leg)


## A stroke of a boat that leans on a bank or a rock pushes it off.
static func push_off(leg: LegSim, seat: int) -> void:
	if leg.boat.is_airborne() or not leg.bank.stroke(leg.boat, leg.river):
		return
	var who: int = seat + SimEvent.DUCK if leg.is_duck_at(seat) else leg.seat_owner[seat]
	var way: float = signf(leg.boat.velocity.x)
	leg.events.append(SimEvent.create(SimEvent.Type.SHOVE, who, way, leg.boat.position))


static func _meet_ducklings(leg: LegSim) -> void:
	var joined: int = Ducklings.near(leg.river, leg.boat, leg.ducklings | leg.scared)
	for index: int in leg.river.ducklings.size():
		if joined & (1 << index) == 0:
			continue
		leg.ducklings |= 1 << index
		var follow: float = float(Ducklings.count(leg.ducklings))
		leg.events.append(
			SimEvent.create(SimEvent.Type.DUCKLING, index, follow, leg.river.ducklings[index])
		)


## A hard knock: the last one of the row has had enough and swims home alone.
static func _scare_a_duckling(leg: LegSim) -> void:
	for index: int in range(leg.river.ducklings.size() - 1, -1, -1):
		if leg.ducklings & (1 << index) == 0:
			continue
		leg.ducklings &= ~(1 << index)
		leg.scared |= 1 << index
		var left: float = float(Ducklings.count(leg.ducklings))
		leg.events.append(
			SimEvent.create(SimEvent.Type.DUCKLING_LOST, index, left, leg.boat.position)
		)
		return


## The ducks who have the bucket.
static func duck_buckets(leg: LegSim) -> void:
	for seat: int in leg.bots.size():
		if not leg.is_duck_bailing(seat):
			continue
		leg.duck_scoop[seat] += 1
		if leg.bilge.level <= 0.0:
			leg.bots[seat].stop_order()
		elif leg.duck_scoop[seat] >= Bilge.DUCK_SCOOP_TICKS:
			leg.duck_scoop[seat] = 0
			leg.bilge.scoop()
			var at: Vector2 = leg.boat.to_world(BoatSpec.seat_position(seat))
			var who: int = seat + SimEvent.DUCK
			leg.events.append(SimEvent.create(SimEvent.Type.BAIL, who, leg.bilge.level, at))


## The racing shell rocked over: whoever stands goes into the river, the top of every stack
## too, the rest slides to the low side.
static func tip(leg: LegSim) -> void:
	var boat: BoatSim = leg.boat
	var cargo: CargoSim = leg.cargo
	var side: float = signf(boat.roll)
	leg.tips += 1
	leg.crew.tip_standing(boat, cargo, side)
	for crate: CrateState in cargo.crates:
		if crate.zone != CrateState.Zone.DECK:
			continue
		if crate.level > 0 and cargo.aboard_count() > 1:
			var out: Vector2 = Vector2(side * (BoatSpec.HALF_WIDTH + 0.6), crate.position.y)
			cargo.drop_in_water(crate, boat.to_world(out))
		else:
			crate.slide.x += side * TIP_SHOVE
	leg.bilge.add(TIP_WATER)
	boat.roll = side * TIP_SETTLE
	leg.events.append(SimEvent.create(SimEvent.Type.TIP, -1, side, boat.position))


## The tiller: whoever holds it steers. For somebody alone a duck keeps one foot on it and steers
## toward the lane, as well as the ducks see.
static func helm(leg: LegSim, inputs: Array[PlayerInput]) -> float:
	var held: float = StationSim.helm(leg, inputs)
	if held != 0.0 or leg.crew.someone_at_stern() or not leg.is_lone():
		return held
	var through: Vector2 = leg.boat.velocity - leg.river.water_velocity(leg.boat.position)
	if not leg.sees_any_duck() or through.dot(leg.boat.forward()) < DUCK_WAY:
		return 0.0
	for edge: float in leg.river.falls:
		var far: float = edge - leg.boat.position.y
		if far > 0.0 and far < DUCK_BRINK:
			var askew: float = leg.boat.drift_angle(leg.river) * 2.0 + leg.boat.turn_rate
			return clampf(-askew, -1.0, 1.0) * DUCK_TILLER
	return clampf(leg.steer_hint(), -1.0, 1.0) * DUCK_TILLER


## Whether the player in a slot sees through the fog from the bow.
static func perched(leg: LegSim, slot: int) -> bool:
	if slot < 0 or slot >= leg.crew.members.size():
		return false
	var member: CrewMember = leg.crew.members[slot]
	return member.state == CrewMember.State.STANDING and CrewMotion.is_at_bow(member.position)


## What the lookout and stern first contracts need to know about the end of the river.
static func watch_contracts(leg: LegSim) -> void:
	if leg.progress() >= LOOKOUT_FROM and not leg.crew.someone_standing():
		leg.lookout_kept = false
	if leg.boat.position.y >= leg.river.finish_y() - STERN_STRETCH:
		var backward: bool = absf(leg.boat.drift_angle(leg.river)) > PI * 0.5
		leg.stern_seen = leg.stern_seen or backward


## The crew needs to know about the ladder and the boathook.
static func fit_crew(leg: LegSim) -> void:
	leg.crew.has_ladder = leg.spec.has_ladder
	leg.crew.has_hook = leg.spec.has_hook
