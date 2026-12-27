class_name LegSnapshot
extends RefCounted
## Everything the view needs to draw one moment of a leg. The host captures one per tick
## from the LegSim, clients decode them from the network; both draw a blend of the last two.
##
## Positions of players and crates are relative to the boat: in boat axes while aboard or
## on the dock, as a world offset from the boat while in the water.

const MOST_RUBBLE: int = 12

var tick: int = 0
## Leg of the voyage this snapshot belongs to, set by the sender.
var leg: int = 0
var phase: int = LegSim.Phase.DOCK
var outcome: int = LegResult.Outcome.NONE
var dock_ticks_left: int = 0
var cast_off_ticks: int = -1
var boat_position: Vector2 = Vector2.ZERO
var boat_heading: float = 0.0
var boat_velocity: Vector2 = Vector2.ZERO
var boat_turn: float = 0.0
var hull: float = 100.0
var hull_max: float = 100.0
var air_ticks: int = 0
## The same between two ticks, for the eye: set by blend, never sent.
var air: float = 0.0
var anchored: bool = false
## Sideways rocking of a racing shell, -1..1 (BoatSim.roll).
var roll: float = 0.0
var sync_meter: float = 0.0
var streak: int = 0
var loaded: int = 0
## Water in the boat, 0..1.
var water: float = 0.0
## Lost ducklings that follow the boat, one bit each (Ducklings).
var ducklings: int = 0
## What the crew did together so far, see DeedSim.packed.
var deeds: int = 0
## What the kits remember (KitRules): one bit per crate that pays twice, and KitRules.packed.
var golden: int = 0
var kit_bits: int = 0
## Rocks that an iron bow went through, the last MOST_RUBBLE of them.
var rubble: PackedInt32Array = PackedInt32Array()
## Who makes trouble right now, two at most, and the oars the kraken broke (one bit per seat).
var troubles: Array[TroubleRecord] = []
var broken: int = 0
## The mark on every crate (Mail.packed), one bit per pier that has its parcel, and what they paid.
var marks: int = 0
var served: int = 0
var mail_pay: int = 0
## The gate of the mill and the signposts (ArmSim.packed), and what flies.
var arms: int = 0
var throws: Array[ThrowRecord] = []
## The boat leans on a bank or a rock and the next stroke pushes it off.
var leaning: bool = false
## Seat that sees in the fog, -1 in clear air.
var wisp_seat: int = -1
## Contract.State of the leg's contract.
var contract: int = Contract.State.NONE
var oar_phase: PackedByteArray = PackedByteArray()
var oar_progress: PackedFloat32Array = PackedFloat32Array()
var oar_direction: PackedInt32Array = PackedInt32Array()
## Player slot at each oar, -1 while a duck holds it.
var oar_owner: PackedInt32Array = PackedInt32Array()
## 1 for a duck that has the bucket instead of the oar.
var oar_bail: PackedByteArray = PackedByteArray()
var player_state: PackedByteArray = PackedByteArray()
var player_position: PackedVector2Array = PackedVector2Array()
var player_facing: PackedFloat32Array = PackedFloat32Array()
var player_held: PackedInt32Array = PackedInt32Array()
var player_stun: PackedByteArray = PackedByteArray()
## Per player who wears their hat: the own slot when nobody took it (Pranks).
var player_hat: PackedByteArray = PackedByteArray()
## What the hands of each player do at a station (Station.Job).
var player_job: PackedByteArray = PackedByteArray()
## 1 for a player who is throwing water out.
var player_scoop: PackedByteArray = PackedByteArray()
## How far the arms went back with a crate (CrewMember.charge).
var player_charge: PackedByteArray = PackedByteArray()
## Number of the last input the host used per player, for the guests' prediction.
var player_ack: PackedInt32Array = PackedInt32Array()
var crate_zone: PackedByteArray = PackedByteArray()
var crate_type: PackedByteArray = PackedByteArray()
var crate_level: PackedByteArray = PackedByteArray()
var crate_position: PackedVector2Array = PackedVector2Array()
var crate_condition: PackedFloat32Array = PackedFloat32Array()
## Boredom, pressure or cold, see CargoLife.
var crate_stress: PackedFloat32Array = PackedFloat32Array()
## Sequence number of the last entry of events. Events are numbered from 1 per leg.
var event_seq: int = 0
var events: Array[SimEvent] = []


func resize(oars: int, players: int, crates: int) -> void:
	oar_phase.resize(oars)
	oar_progress.resize(oars)
	oar_direction.resize(oars)
	oar_owner.resize(oars)
	oar_bail.resize(oars)
	player_state.resize(players)
	player_position.resize(players)
	player_facing.resize(players)
	player_held.resize(players)
	player_stun.resize(players)
	player_hat.resize(players)
	player_job.resize(players)
	player_scoop.resize(players)
	player_charge.resize(players)
	player_ack.resize(players)
	crate_zone.resize(crates)
	crate_type.resize(crates)
	crate_level.resize(crates)
	crate_position.resize(crates)
	crate_condition.resize(crates)
	crate_stress.resize(crates)


## Fills this snapshot from a sim. recent holds the events to attach, seq the number of
## the last one.
func capture(leg: LegSim, recent: Array[SimEvent], seq: int) -> void:
	resize(leg.oars.size(), leg.crew.members.size(), leg.cargo.crates.size())
	tick = leg.tick
	phase = leg.phase
	outcome = leg.outcome
	dock_ticks_left = leg.dock_ticks_left
	cast_off_ticks = leg.cast_off_ticks
	var boat: BoatSim = leg.boat
	boat_position = boat.position
	boat_heading = boat.heading
	boat_velocity = boat.velocity
	boat_turn = boat.turn_rate
	hull = boat.hull
	hull_max = leg.spec.hull_max
	air_ticks = boat.air_ticks
	anchored = boat.anchored
	roll = boat.roll
	sync_meter = leg.rhythm.meter
	streak = leg.rhythm.streak
	loaded = leg.loaded
	water = leg.bilge.level
	ducklings = leg.ducklings
	deeds = leg.deeds.packed()
	golden = leg.kits.golden
	kit_bits = leg.kits.packed()
	rubble = boat.broken.slice(-MOST_RUBBLE)
	troubles = leg.troubles.records()
	broken = leg.troubles.broken
	marks = leg.mail.packed()
	served = leg.mail.served
	mail_pay = leg.mail.earned
	arms = leg.arms.packed()
	throws = leg.throws.records()
	leaning = leg.phase == LegSim.Phase.RIVER and leg.bank.is_leaning()
	wisp_seat = leg.wisp_seat
	contract = leg.contract_state()
	for seat: int in leg.oars.size():
		var oar: OarSim = leg.oars[seat]
		oar_phase[seat] = oar.phase
		oar_progress[seat] = oar.progress()
		oar_direction[seat] = oar.direction
		oar_owner[seat] = -1 if leg.is_duck_at(seat) else leg.seat_owner[seat]
		oar_bail[seat] = 1 if leg.is_duck_bailing(seat) else 0
	for member: CrewMember in leg.crew.members:
		var slot: int = member.slot
		player_state[slot] = member.state
		player_facing[slot] = member.facing
		player_held[slot] = member.held
		player_stun[slot] = member.stun
		player_hat[slot] = leg.crew.pranks.hat_at[slot]
		player_job[slot] = member.job
		player_scoop[slot] = 1 if member.scoop > 0 else 0
		player_charge[slot] = member.charge
		if member.state == CrewMember.State.SWIMMING:
			player_position[slot] = member.position - boat.position
		else:
			player_position[slot] = member.position
	for crate: CrateState in leg.cargo.crates:
		var id: int = crate.id
		crate_zone[id] = crate.zone
		crate_type[id] = crate.type
		crate_level[id] = crate.level
		crate_condition[id] = crate.condition
		crate_stress[id] = crate.stress
		if CrateState.is_outside(crate.zone):
			crate_position[id] = crate.position - boat.position
		else:
			crate_position[id] = crate.position
	events = recent.duplicate()
	event_seq = seq


func copy_from(other: LegSnapshot) -> void:
	tick = other.tick
	leg = other.leg
	phase = other.phase
	outcome = other.outcome
	dock_ticks_left = other.dock_ticks_left
	cast_off_ticks = other.cast_off_ticks
	boat_position = other.boat_position
	boat_heading = other.boat_heading
	boat_velocity = other.boat_velocity
	boat_turn = other.boat_turn
	hull = other.hull
	hull_max = other.hull_max
	air_ticks = other.air_ticks
	air = float(other.air_ticks)
	anchored = other.anchored
	roll = other.roll
	sync_meter = other.sync_meter
	streak = other.streak
	loaded = other.loaded
	water = other.water
	ducklings = other.ducklings
	deeds = other.deeds
	golden = other.golden
	kit_bits = other.kit_bits
	rubble = other.rubble.duplicate()
	troubles = other.troubles
	broken = other.broken
	marks = other.marks
	served = other.served
	mail_pay = other.mail_pay
	arms = other.arms
	throws = other.throws
	leaning = other.leaning
	wisp_seat = other.wisp_seat
	contract = other.contract
	oar_phase = other.oar_phase.duplicate()
	oar_progress = other.oar_progress.duplicate()
	oar_direction = other.oar_direction.duplicate()
	oar_owner = other.oar_owner.duplicate()
	oar_bail = other.oar_bail.duplicate()
	player_state = other.player_state.duplicate()
	player_position = other.player_position.duplicate()
	player_facing = other.player_facing.duplicate()
	player_held = other.player_held.duplicate()
	player_stun = other.player_stun.duplicate()
	player_hat = other.player_hat.duplicate()
	player_job = other.player_job.duplicate()
	player_scoop = other.player_scoop.duplicate()
	player_charge = other.player_charge.duplicate()
	player_ack = other.player_ack.duplicate()
	crate_zone = other.crate_zone.duplicate()
	crate_type = other.crate_type.duplicate()
	crate_level = other.crate_level.duplicate()
	crate_position = other.crate_position.duplicate()
	crate_condition = other.crate_condition.duplicate()
	crate_stress = other.crate_stress.duplicate()
	event_seq = other.event_seq
	events = other.events


## Makes this snapshot the mix of two: 0 = from, 1 = to. Things that changed zone or
## state jump, everything else moves smoothly.
func blend(from: LegSnapshot, to: LegSnapshot, weight: float) -> void:
	copy_from(to)
	if from.player_state.size() != to.player_state.size():
		return
	if (
		from.crate_zone.size() != to.crate_zone.size()
		or from.oar_phase.size() != to.oar_phase.size()
	):
		return
	var t: float = clampf(weight, 0.0, 1.0)
	boat_position = from.boat_position.lerp(to.boat_position, t)
	boat_heading = lerp_angle(from.boat_heading, to.boat_heading, t)
	boat_velocity = from.boat_velocity.lerp(to.boat_velocity, t)
	if from.air_ticks > 0 or to.air_ticks > 0:
		var before: int = from.air_ticks if from.air_ticks > 0 else BoatSim.AIR_TICKS
		air = lerpf(float(before), float(to.air_ticks), t)
		air_ticks = ceili(air)
	water = lerpf(from.water, to.water, t)
	roll = lerpf(from.roll, to.roll, t)
	sync_meter = lerpf(from.sync_meter, to.sync_meter, t)
	for seat: int in oar_phase.size():
		if from.oar_phase[seat] == to.oar_phase[seat]:
			oar_progress[seat] = lerpf(from.oar_progress[seat], to.oar_progress[seat], t)
	for slot: int in player_state.size():
		if from.player_state[slot] == to.player_state[slot]:
			player_position[slot] = from.player_position[slot].lerp(to.player_position[slot], t)
			player_facing[slot] = lerp_angle(from.player_facing[slot], to.player_facing[slot], t)
		var newer: int = maxi(to.player_ack[slot] - from.player_ack[slot], 0)
		player_ack[slot] = to.player_ack[slot] - roundi(float(newer) * (1.0 - t))
	if from.troubles.size() == to.troubles.size():
		troubles = []
		for index: int in to.troubles.size():
			troubles.append(TroubleRecord.blend(from.troubles[index], to.troubles[index], t))
	throws = []
	for sent: ThrowRecord in to.throws:
		var flight: ThrowRecord = sent.copy()
		throws.append(flight)
		var before: ThrowRecord = from.throw_of(flight.crate)
		if before != null and before.ticks <= flight.ticks:
			flight.late = float(before.ticks - flight.ticks) * (1.0 - t)
	for id: int in crate_zone.size():
		if from.crate_zone[id] == to.crate_zone[id]:
			crate_position[id] = from.crate_position[id].lerp(to.crate_position[id], t)


func boat_forward() -> Vector2:
	return Vector2(sin(boat_heading), cos(boat_heading))


func boat_right() -> Vector2:
	return Vector2(cos(boat_heading), -sin(boat_heading))


func local_to_world(local: Vector2) -> Vector2:
	return boat_position + boat_right() * local.x + boat_forward() * local.y


func player_world(slot: int) -> Vector2:
	if player_state[slot] == CrewMember.State.SWIMMING:
		return boat_position + player_position[slot]
	return local_to_world(player_position[slot])


func crate_world(id: int) -> Vector2:
	if CrateState.is_outside(crate_zone[id]):
		return boat_position + crate_position[id]
	return local_to_world(crate_position[id])


## Whether the rower in this seat sees through the fog.
func sees(seat: int) -> bool:
	return wisp_seat < 0 or wisp_seat == seat


## Somebody sits on this bench who does not belong there.
func is_taken(seat: int) -> bool:
	for record: TroubleRecord in troubles:
		if Trouble.is_taken(record, seat):
			return true
	return false


## The flight of a crate, null when it is not in the air.
func throw_of(id: int) -> ThrowRecord:
	for one: ThrowRecord in throws:
		if one.crate == id:
			return one
	return null


func aboard_count() -> int:
	var below: int = crate_zone.count(CrateState.Zone.HOLD)
	return below + crate_zone.count(CrateState.Zone.DECK) + crate_zone.count(CrateState.Zone.HELD)
