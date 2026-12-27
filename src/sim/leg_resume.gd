class_name LegResume
extends RefCounted
## Goes on with a leg from a picture of it: when a guest takes the helm, and before that on every
## guest's own machine while nobody has it (Caretaker). The river comes from the seed, the rest from
## the picture: the boat, the crew, the cargo, the water in it and the time that has passed. A
## picture knows nothing of the plans of the ducks or of what each rower did, so those begin again.

## Not past the finish: that line is crossed once more.
const LAST_METERS: float = 3.0


## Returns false when the picture does not belong to this leg.
static func apply(leg: LegSim, picture: LegSnapshot) -> bool:
	if picture == null or picture.tick <= 0 or picture.crate_type.is_empty():
		return false
	leg.tick = picture.tick
	leg.river.clock = float(picture.tick)
	leg.dock_ticks_left = clampi(
		picture.dock_ticks_left, 1, LegSim.DOCK_SECONDS * LegSim.TICKS_PER_SECOND
	)
	_load(leg, picture)
	_seat(leg, picture)
	_put_down(leg, picture)
	_give_hats(leg, picture)
	if picture.phase == LegSim.Phase.DOCK:
		return true
	leg.phase = LegSim.Phase.RIVER
	var docked: int = LegSim.DOCK_SECONDS * LegSim.TICKS_PER_SECOND - picture.dock_ticks_left
	leg.river_ticks = maxi(picture.tick - docked, 0)
	leg.loaded = maxi(picture.loaded, leg.cargo.aboard_count())
	_float(leg, picture)
	leg.bilge.level = clampf(picture.water, 0.0, 1.0)
	leg.deeds.adopt(picture.deeds)
	leg.boat.broken = picture.rubble.duplicate()
	leg.kits.adopt(picture.golden, picture.kit_bits)
	leg.troubles.adopt(leg, picture.troubles, picture.broken)
	leg.mail.adopt(picture.marks, picture.served, picture.mail_pay)
	leg.arms.adopt(leg, picture.arms)
	leg.throws.adopt(leg, picture.throws)
	_fetch(leg)
	leg.ducklings = picture.ducklings & Ducklings.ALL
	if picture.contract == Contract.State.FAILED:
		leg.contract = ""
	leg.rhythm.meter = clampf(picture.sync_meter, 0.0, 1.0)
	leg.rhythm.streak = picture.streak
	return true


static func _float(leg: LegSim, picture: LegSnapshot) -> void:
	var river: River = leg.river
	var boat: BoatSim = leg.boat
	var at: Vector2 = picture.boat_position
	at.y = clampf(at.y, River.DOCK_Y, river.finish_y() - LAST_METERS)
	var edges: Vector2 = river.edges_at(at)
	at.x = clampf(at.x, edges.x, edges.y)
	river.notice(at)
	boat.put_at(river, at)
	boat.heading = picture.boat_heading
	boat.velocity = picture.boat_velocity.limit_length(BoatSim.MAX_SPEED)
	boat.turn_rate = clampf(picture.boat_turn, -4.0, 4.0)
	boat.air_ticks = clampi(picture.air_ticks, 0, BoatSim.AIR_TICKS)
	boat.roll = clampf(picture.roll, -0.9, 0.9)
	# A boat that was about to sink gets the chance to be bailed out.
	boat.hull = clampf(picture.hull, 1.0, leg.spec.hull_max)
	leg.next_bridge = 0
	while leg.next_bridge < river.bridges.size() and river.bridges[leg.next_bridge] <= at.y:
		leg.next_bridge += 1


## Everybody where they were: at the oar, on their feet or in the water, and the oars too.
static func _seat(leg: LegSim, picture: LegSnapshot) -> void:
	for member: CrewMember in leg.crew.members:
		var slot: int = member.slot
		if slot >= picture.player_state.size():
			continue
		member.position = picture.player_position[slot]
		member.facing = picture.player_facing[slot]
		member.stun = picture.player_stun[slot]
		member.charge = picture.player_charge[slot]
		member.state = CrewMember.State.STANDING
		match picture.player_state[slot]:
			CrewMember.State.SEATED, CrewMember.State.AWAY:
				member.state = CrewMember.State.SEATED
				member.position = BoatSpec.seat_position(member.seat)
				member.facing = 0.0
			CrewMember.State.SWIMMING:
				member.state = CrewMember.State.SWIMMING
				member.position += picture.boat_position
		var held: int = picture.player_held[slot]
		if held >= 0 and held < leg.cargo.crates.size():
			if leg.cargo.crates[held].zone == CrateState.Zone.HELD:
				member.held = held
				leg.cargo.crates[held].holder = slot
	for seat: int in mini(leg.oars.size(), picture.oar_phase.size()):
		leg.oars[seat].restore(
			picture.oar_phase[seat] as OarSim.Phase,
			picture.oar_progress[seat],
			picture.oar_direction[seat],
			false
		)


## A stolen hat stays where it is.
static func _give_hats(leg: LegSim, picture: LegSnapshot) -> void:
	var hat_at: PackedByteArray = leg.crew.pranks.hat_at
	for slot: int in mini(hat_at.size(), picture.player_hat.size()):
		if picture.player_hat[slot] < hat_at.size():
			hat_at[slot] = picture.player_hat[slot]
	leg.crew.pranks.hat_at = hat_at


static func _load(leg: LegSim, picture: LegSnapshot) -> void:
	var types: PackedInt32Array = PackedInt32Array()
	for type: int in picture.crate_type:
		types.append(clampi(type, 0, CrateDefs.count() - 1))
	leg.cargo.setup(types)
	leg.mail.marks.resize(types.size())
	var finds: PackedVector4Array = leg.river.finds
	var first: int = types.size() - finds.size()
	for crate: CrateState in leg.cargo.crates:
		var id: int = crate.id
		crate.zone = clampi(picture.crate_zone[id], 0, CrateState.Zone.HOLD) as CrateState.Zone
		crate.level = clampi(picture.crate_level[id], 0, CargoSim.MAX_LEVEL)
		crate.position = picture.crate_position[id]
		crate.condition = clampf(picture.crate_condition[id], 0.0, 1.0)
		crate.stress = clampf(picture.crate_stress[id], 0.0, 1.0)
		if CrateState.is_outside(crate.zone):
			crate.position += picture.boat_position
		if first >= 0 and id >= first:
			# Too far away for the numbers of a packet: the river knows better where it hangs.
			crate.arm = roundi(finds[id - first].w)
			if crate.zone == CrateState.Zone.MOORED:
				crate.position = Vector2(finds[id - first].x, finds[id - first].y)


## What somebody on a pier had in the hands lies on the deck.
static func _fetch(leg: LegSim) -> void:
	for crate: CrateState in leg.cargo.crates:
		if crate.zone != CrateState.Zone.AIR:
			continue
		var is_flying: bool = false
		for one: ThrowRecord in leg.throws.flying:
			is_flying = is_flying or one.crate == crate.id
		var spot: Vector2 = leg.cargo.free_spot(0.0)
		if not is_flying and not (spot.is_finite() and leg.cargo.place_on_deck(crate, spot)):
			crate.zone = CrateState.Zone.WATER


## What was in hands that are gone.
static func _put_down(leg: LegSim, picture: LegSnapshot) -> void:
	for crate: CrateState in leg.cargo.crates:
		if crate.zone != CrateState.Zone.HELD or crate.holder >= 0:
			continue
		var spot: Vector2 = leg.cargo.free_spot(0.0)
		if spot.is_finite() and leg.cargo.place_on_deck(crate, spot):
			continue
		if picture.phase == LegSim.Phase.DOCK:
			crate.zone = CrateState.Zone.DOCK
			crate.position = CargoSim.dock_slot(crate.id)
		else:
			crate.zone = CrateState.Zone.WATER
			crate.position = picture.boat_position
