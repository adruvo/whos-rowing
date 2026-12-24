class_name LegHazards
extends RefCounted
## The rules of a leg that came with the newer rivers and boats: floe doors the crew waits
## for, the racing shell that rocks and tips, the pump. Kept apart from LegSim, which steps
## them in its fixed order.

## Racing shell: a stroke in sync takes this share of the rocking away; tipped over, the
## hull comes back to this much roll, a splash of water comes in and loose crates slide.
const ROLL_SYNC: float = 0.25
const TIP_SETTLE: float = 0.35
const TIP_WATER: float = 0.06
const TIP_SHOVE: float = 1.6
## Floe doors: how far ahead the crew looks, and how close a door must be to row on through.
const FLOE_LOOK: float = 22.0
const FLOE_COMMIT: float = 3.0
## A waiting crew that starts to row reaches about this speed (m/s): a slow boat is judged
## as it will go, or it would wait for a door that is never open long enough.
const FLOE_CRUISE: float = 2.6
const FLOE_CAREFUL: float = 2.3
const FLOE_SAMPLES: int = 6
## Pump: share of a full boat it throws out per second.
const PUMP_PER_SECOND: float = 0.035
## What the pump takes of a leak, and then nothing else.
const PUMP_OF_LEAK: float = 0.5
## Contracts: the last stretch that counts for stern first, the part of the river the
## lookout stands through.
const STERN_STRETCH: float = 15.0
const LOOKOUT_FROM: float = 0.75
## Share of the tiller a duck uses when no person holds it.
const DUCK_TILLER: float = 0.6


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
	if leg.spec.has_pump:
		var leak: float = DifficultyDefs.leak(leg.difficulty)
		# Busy with the leak, and still somebody has to bail: no part takes a rule away.
		var pumped: float = PUMP_PER_SECOND if leak <= 0.0 else leak * PUMP_OF_LEAK
		leg.bilge.level = maxf(leg.bilge.level - pumped * BoatSim.DT, 0.0)
	if boat.floe_hit and not leg.on_floe:
		leg.floe_hits += 1
		leg.events.append(SimEvent.create(SimEvent.Type.FLOE, -1, boat.bump, boat.bump_point))
	leg.on_floe = boat.floe_hit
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


## The tiller: whoever holds it steers. With nobody at it a duck takes it with one foot and
## steers toward the lane, as well as the ducks see, so a lone rower has help too.
static func helm(leg: LegSim, inputs: Array[PlayerInput]) -> float:
	if not leg.spec.has_tiller:
		return 0.0
	var held: float = leg.crew.helm(inputs)
	if held != 0.0 or leg.crew.someone_at_stern():
		return held
	if not leg.sees_any_duck():
		return 0.0
	return clampf(leg.steer_hint(), -1.0, 1.0) * DUCK_TILLER


## Whether the ducks know the way: a duck rides in the lookout perch and sees through fog.
static func ducks_see(leg: LegSim, seen: bool) -> bool:
	return seen or leg.spec.has_perch


## Whether the player in a slot sees through the fog from the lookout perch.
static func perched(leg: LegSim, slot: int) -> bool:
	if not leg.spec.has_perch or slot < 0 or slot >= leg.crew.members.size():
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
