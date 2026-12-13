class_name CargoLife
extends RefCounted
## What special crates do on their own on every tick of the river. Stress is the one
## number behind all of them: boredom of a goat, pressure of the soda, cold of an egg.
## Somebody who stands next to a crate looks after it; soup keeps its neighbours warm.

const CARE_REACH: float = 1.25
const WARM_REACH: float = 1.0
const GOAT_SECONDS: float = 13.0
const GOAT_HOP: float = 1.75
const GOAT_CALM: float = 0.9
## Pressure of the soda per m/s of a knock above FIZZ_FROM.
const FIZZ_GAIN: float = 0.3
const FIZZ_FROM: float = 0.28
const BLAST_PUSH: float = 2.6
const BLAST_REACH: float = 1.5
const BLAST_SHOVE: float = 1.5
const MELT_PER_SECOND: float = 1.0 / 260.0
const MELT_FLOOR: float = 0.1
## Melting ice ends up in the boat.
const MELT_WATER: float = 0.22
const SWIM_MELT: float = 4.0
const EGG_SECONDS: float = 34.0
const EGG_WARM: float = 0.4
const EGG_STEP: float = 0.25


## One tick for all crates aboard. carers: where people stand on the deck, in boat axes.
static func step(
	cargo: CargoSim, boat: BoatSim, bilge: Bilge, carers: PackedVector2Array, rng: SimRng
) -> void:
	for crate: CrateState in cargo.crates:
		match CrateDefs.nature(crate.type):
			CrateDefs.Nature.HOPS:
				_goat(cargo, crate, boat, carers, rng)
			CrateDefs.Nature.FIZZY:
				_soda(cargo, crate, boat)
			CrateDefs.Nature.MELTS:
				_ice(cargo, crate, bilge)
			CrateDefs.Nature.COLD:
				_egg(cargo, crate, boat, carers)


## A knock reached a crate on the deck (CargoSim calls this for every one).
static func knocked(crate: CrateState, felt: float) -> void:
	if CrateDefs.nature(crate.type) == CrateDefs.Nature.FIZZY and felt > FIZZ_FROM:
		if crate.condition > CrateDefs.CONDITION_FLOOR:
			crate.stress = minf(crate.stress + (felt - FIZZ_FROM) * FIZZ_GAIN, 1.0)


## Somebody picked a crate up: gas out, goat flattered, egg warmer.
static func handled(crate: CrateState) -> bool:
	var relieved: bool = crate.stress > 0.3
	if CrateDefs.nature(crate.type) == CrateDefs.Nature.COLD:
		return false
	crate.stress = 0.0
	return relieved


static func is_cared_for(crate: CrateState, carers: PackedVector2Array) -> bool:
	if crate.zone == CrateState.Zone.HELD:
		return true
	for at: Vector2 in carers:
		if at.distance_to(crate.position) < CARE_REACH:
			return true
	return false


static func _goat(
	cargo: CargoSim, crate: CrateState, boat: BoatSim, carers: PackedVector2Array, rng: SimRng
) -> void:
	if crate.zone != CrateState.Zone.DECK:
		crate.stress = 0.0
		return
	if is_cared_for(crate, carers):
		crate.stress = maxf(crate.stress - GOAT_CALM * BoatSim.DT, 0.0)
		return
	crate.stress += BoatSim.DT / GOAT_SECONDS
	if crate.stress < 1.0:
		return
	crate.stress = 0.0
	var way: Vector2 = Vector2.RIGHT.rotated(rng.range_float(0.0, TAU))
	crate.slide += Vector2(way.x, way.y * 0.6) * GOAT_HOP
	cargo.emit(SimEvent.Type.CRATE_HOP, crate, boat.to_world(crate.position))


static func _soda(cargo: CargoSim, crate: CrateState, boat: BoatSim) -> void:
	if crate.zone != CrateState.Zone.DECK or crate.stress < 1.0:
		return
	crate.stress = 0.0
	crate.condition = CrateDefs.CONDITION_FLOOR
	boat.velocity += boat.forward() * BLAST_PUSH
	for other: CrateState in cargo.crates:
		if other == crate or other.zone != CrateState.Zone.DECK:
			continue
		var apart: Vector2 = other.position - crate.position
		if apart.length() < BLAST_REACH:
			other.slide += apart.normalized() * BLAST_SHOVE
	cargo.emit(SimEvent.Type.CRATE_BLAST, crate, boat.to_world(crate.position))


static func _ice(cargo: CargoSim, crate: CrateState, bilge: Bilge) -> void:
	var in_water: bool = crate.zone == CrateState.Zone.WATER
	if not in_water and not crate.is_aboard():
		return
	var pace: float = MELT_PER_SECOND * (SWIM_MELT if in_water else 1.0)
	if not in_water and _is_warm(cargo, crate):
		pace *= 2.0
	var before: float = crate.condition
	crate.condition = maxf(before - pace * BoatSim.DT, MELT_FLOOR)
	if not in_water:
		bilge.add((before - crate.condition) * MELT_WATER)


static func _egg(
	cargo: CargoSim, crate: CrateState, boat: BoatSim, carers: PackedVector2Array
) -> void:
	if crate.zone == CrateState.Zone.DOCK or crate.zone == CrateState.Zone.LOST:
		return
	if is_cared_for(crate, carers) or _is_warm(cargo, crate):
		crate.stress = maxf(crate.stress - EGG_WARM * BoatSim.DT, 0.0)
		return
	crate.stress += BoatSim.DT / EGG_SECONDS
	if crate.stress < 1.0 or crate.condition <= CrateDefs.CONDITION_FLOOR:
		crate.stress = minf(crate.stress, 1.0)
		return
	crate.stress = 0.4
	crate.condition = maxf(crate.condition - EGG_STEP, CrateDefs.CONDITION_FLOOR)
	var at: Vector2 = crate.position
	if crate.zone != CrateState.Zone.WATER:
		at = boat.to_world(at)
	cargo.emit(SimEvent.Type.CRATE_COLD, crate, at)


## Open soup is hot: it keeps an egg warm and melts ice.
static func _is_warm(cargo: CargoSim, crate: CrateState) -> bool:
	if crate.zone != CrateState.Zone.DECK:
		return false
	var soup: int = CrateDefs.index_of("soup")
	for other: CrateState in cargo.crates:
		if other.type == soup and other.zone == CrateState.Zone.DECK:
			if other.position.distance_to(crate.position) < WARM_REACH:
				return true
	return false
