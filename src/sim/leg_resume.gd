class_name LegResume
extends RefCounted
## Goes on with a leg from the last picture a guest had of it, when that guest takes the helm.
## The river comes from the seed, the rest from the picture: the boat, the cargo, the water in it
## and the time that has passed. A picture knows nothing of the plans of the ducks or of what each
## rower did, so those begin again, and nobody is left in the water: all sit at their oars.

## The boat begins a little before the place where it was, in the lane: the new crew needs a
## moment before the next rock.
const STEP_BACK: float = 5.0
const SPEED: float = 1.0
## Not behind the start and not past the finish: that line is crossed once more.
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
	_give_hats(leg, picture)
	if picture.phase == LegSim.Phase.DOCK:
		return true
	leg.phase = LegSim.Phase.RIVER
	var docked: int = LegSim.DOCK_SECONDS * LegSim.TICKS_PER_SECOND - picture.dock_ticks_left
	leg.river_ticks = maxi(picture.tick - docked, 0)
	leg.loaded = maxi(picture.loaded, leg.cargo.aboard_count())
	leg.crew.seat_all(leg.cargo)
	_float(leg, picture)
	leg.bilge.level = clampf(picture.water, 0.0, 1.0)
	leg.ducklings = picture.ducklings & Ducklings.ALL
	if picture.contract == Contract.State.FAILED:
		leg.contract = ""
	leg.rhythm.meter = clampf(picture.sync_meter, 0.0, 1.0)
	return true


static func _float(leg: LegSim, picture: LegSnapshot) -> void:
	var river: River = leg.river
	var boat: BoatSim = leg.boat
	var y: float = clampf(
		picture.boat_position.y - STEP_BACK, River.DOCK_Y, river.finish_y() - LAST_METERS
	)
	boat.position = Vector2(river.lane_x_at(y), y)
	var ahead: Vector2 = Vector2(river.lane_x_at(y + 4.0), y + 4.0) - boat.position
	boat.heading = atan2(ahead.x, ahead.y)
	boat.velocity = boat.forward() * SPEED
	# A boat that was about to sink gets the chance to be bailed out.
	boat.hull = clampf(picture.hull, 1.0, leg.spec.hull_max)
	while leg.next_bridge < river.bridges.size() and river.bridges[leg.next_bridge] <= y:
		leg.next_bridge += 1


## A stolen hat stays where it is.
static func _give_hats(leg: LegSim, picture: LegSnapshot) -> void:
	var hat_at: PackedByteArray = leg.crew.pranks.hat_at
	for slot: int in mini(hat_at.size(), picture.player_hat.size()):
		if picture.player_hat[slot] < hat_at.size():
			hat_at[slot] = picture.player_hat[slot]
	leg.crew.pranks.hat_at = hat_at


## The crates as they were. What somebody carried lies on the deck, as long as there is room.
static func _load(leg: LegSim, picture: LegSnapshot) -> void:
	var types: PackedInt32Array = PackedInt32Array()
	for type: int in picture.crate_type:
		types.append(clampi(type, 0, CrateDefs.count() - 1))
	leg.cargo.setup(types)
	var carried: Array[CrateState] = []
	for crate: CrateState in leg.cargo.crates:
		var id: int = crate.id
		crate.zone = clampi(picture.crate_zone[id], 0, CrateState.Zone.LOST) as CrateState.Zone
		crate.level = clampi(picture.crate_level[id], 0, CargoSim.MAX_LEVEL)
		crate.position = picture.crate_position[id]
		crate.condition = clampf(picture.crate_condition[id], 0.0, 1.0)
		crate.stress = clampf(picture.crate_stress[id], 0.0, 1.0)
		if crate.zone == CrateState.Zone.WATER:
			crate.position += picture.boat_position
		elif crate.zone == CrateState.Zone.HELD:
			carried.append(crate)
	for crate: CrateState in carried:
		var spot: Vector2 = leg.cargo.free_spot(0.0)
		if spot.is_finite() and leg.cargo.place_on_deck(crate, spot):
			continue
		if picture.phase == LegSim.Phase.DOCK:
			crate.zone = CrateState.Zone.DOCK
			crate.position = CargoSim.dock_slot(crate.id)
		else:
			crate.zone = CrateState.Zone.WATER
			crate.position = picture.boat_position
