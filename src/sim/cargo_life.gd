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
## Live fish: water in the boat at this level keeps them fresh, else they gasp.
const FISH_WET: float = 0.08
const FISH_SECONDS: float = 26.0
const FISH_STEP: float = 0.25
## Flour: water above this level soaks in, in the river it is soaked at once.
const FLOUR_DAMP: float = 0.16
const FLOUR_SOAK: float = 1.6
const FLOUR_RIVER: float = 0.6
const FLOUR_DRY: float = 0.04
## The parrot: seconds alone before it shouts the last call again.
const PARROT_SECONDS: float = 15.0
## Hens: turn rate (rad/s) above which they get upset, and how fast.
const HEN_SPIN: float = 0.55
const HEN_GAIN: float = 0.85
const HEN_CALM: float = 0.25
const HEN_FLAP: float = 2.7
## Honey: crates this close to it hardly slide.
const HONEY_REACH: float = 1.05
const HONEY_GRIP: float = 3.0


## One tick for all crates aboard. carers: where people stand on the deck, in boat axes.
## last_call: the crew's last call (CallDefs.Call, -1 for none). Returns the call a parrot
## shouted on this tick, -1 when none did.
static func step(
	cargo: CargoSim,
	boat: BoatSim,
	bilge: Bilge,
	carers: PackedVector2Array,
	rng: SimRng,
	last_call: int = -1
) -> int:
	var shouted: int = -1
	for crate: CrateState in cargo.crates:
		match CrateDefs.nature(crate.type):
			CrateDefs.Nature.WET:
				_fish(cargo, crate, boat, bilge)
			CrateDefs.Nature.DRY:
				_flour(cargo, crate, boat, bilge)
			CrateDefs.Nature.MIMIC:
				var call: int = _parrot(cargo, crate, boat, carers, rng, last_call)
				shouted = call if call >= 0 else shouted
			CrateDefs.Nature.FLUTTERS:
				_hens(cargo, crate, boat, carers, rng)
			CrateDefs.Nature.HOPS:
				_goat(cargo, crate, boat, carers, rng)
			CrateDefs.Nature.FIZZY:
				_soda(cargo, crate, boat)
			CrateDefs.Nature.MELTS:
				_ice(cargo, crate, bilge)
			CrateDefs.Nature.COLD:
				_egg(cargo, crate, boat, carers)
	return shouted


## A knock reached a crate on the deck (CargoSim calls this for every one).
static func knocked(crate: CrateState, felt: float) -> void:
	if CrateDefs.nature(crate.type) == CrateDefs.Nature.FIZZY and felt > FIZZ_FROM:
		if crate.condition > CrateDefs.CONDITION_FLOOR:
			crate.stress = minf(crate.stress + (felt - FIZZ_FROM) * FIZZ_GAIN, 1.0)


## Somebody picked a crate up: gas out, goat flattered, egg warmer.
static func handled(crate: CrateState) -> bool:
	var relieved: bool = crate.stress > 0.3
	var kind: CrateDefs.Nature = CrateDefs.nature(crate.type)
	if kind == CrateDefs.Nature.COLD or kind == CrateDefs.Nature.WET:
		return false
	if kind == CrateDefs.Nature.DRY:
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


## Fish want a wet boat: dry, they gasp and lose freshness. In the river they are happy.
static func _fish(cargo: CargoSim, crate: CrateState, boat: BoatSim, bilge: Bilge) -> void:
	if crate.zone == CrateState.Zone.DOCK or crate.zone == CrateState.Zone.LOST:
		return
	if crate.zone == CrateState.Zone.WATER or bilge.level >= FISH_WET:
		crate.stress = maxf(crate.stress - 0.5 * BoatSim.DT, 0.0)
		return
	crate.stress += BoatSim.DT / FISH_SECONDS
	if crate.stress < 1.0 or crate.condition <= CrateDefs.CONDITION_FLOOR:
		crate.stress = minf(crate.stress, 1.0)
		return
	crate.stress = 0.4
	crate.condition = maxf(crate.condition - FISH_STEP, CrateDefs.CONDITION_FLOOR)
	cargo.emit(SimEvent.Type.CRATE_GASP, crate, boat.to_world(crate.position))


## Flour soaks up the water in the boat, and the river even faster. A dry boat dries it.
static func _flour(cargo: CargoSim, crate: CrateState, boat: BoatSim, bilge: Bilge) -> void:
	if crate.zone == CrateState.Zone.DOCK or crate.zone == CrateState.Zone.LOST:
		return
	if crate.condition <= CrateDefs.CONDITION_FLOOR:
		crate.stress = 0.0
		return
	var wet: float = maxf(bilge.level - FLOUR_DAMP, 0.0) * FLOUR_SOAK
	if crate.zone == CrateState.Zone.WATER:
		wet = FLOUR_RIVER
	elif crate.zone == CrateState.Zone.HELD:
		wet = 0.0
	if wet <= 0.0:
		crate.stress = maxf(crate.stress - FLOUR_DRY * BoatSim.DT, 0.0)
		return
	crate.stress += wet * BoatSim.DT
	if crate.stress < 1.0:
		return
	crate.stress = 0.0
	crate.condition = maxf(crate.condition - CrateDefs.CRACK_STEP, CrateDefs.CONDITION_FLOOR)
	var at: Vector2 = crate.position
	if crate.zone != CrateState.Zone.WATER:
		at = boat.to_world(at)
	cargo.emit(SimEvent.Type.CRATE_SOGGY, crate, at)


## Left alone, the parrot shouts the crew's last call again, at the worst moment. The ducks
## cannot tell it from a person. Somebody next to it keeps it quiet.
static func _parrot(
	cargo: CargoSim,
	crate: CrateState,
	boat: BoatSim,
	carers: PackedVector2Array,
	rng: SimRng,
	last_call: int
) -> int:
	if not crate.is_aboard():
		crate.stress = 0.0
		return -1
	if is_cared_for(crate, carers):
		crate.stress = maxf(crate.stress - GOAT_CALM * BoatSim.DT, 0.0)
		return -1
	crate.stress += BoatSim.DT / PARROT_SECONDS
	if crate.stress < 1.0:
		return -1
	crate.stress = 0.0
	var call: int = last_call
	if not CallDefs.is_order(call) or call == CallDefs.Call.BAIL:
		call = CallDefs.Call.LEFT if rng.chance(0.5) else CallDefs.Call.RIGHT
	var at: Vector2 = boat.to_world(crate.position)
	cargo.events.append(SimEvent.create(SimEvent.Type.PARROT, crate.id, float(call), at))
	return call


## A spinning boat upsets the hens, and upset hens flap toward the rail.
static func _hens(
	cargo: CargoSim, crate: CrateState, boat: BoatSim, carers: PackedVector2Array, rng: SimRng
) -> void:
	if crate.zone != CrateState.Zone.DECK:
		crate.stress = 0.0
		return
	var spin: float = absf(boat.turn_rate)
	if spin > HEN_SPIN:
		crate.stress += (spin - HEN_SPIN) * HEN_GAIN * BoatSim.DT
	else:
		crate.stress = maxf(crate.stress - HEN_CALM * BoatSim.DT, 0.0)
	if is_cared_for(crate, carers):
		crate.stress = maxf(crate.stress - GOAT_CALM * BoatSim.DT, 0.0)
	if crate.stress < 1.0:
		return
	crate.stress = 0.3
	var out: Vector2 = crate.position
	if out.length() < 0.2:
		out = Vector2.RIGHT.rotated(rng.range_float(0.0, TAU))
	var way: Vector2 = (out.normalized() + Vector2(rng.range_float(-0.4, 0.4), 0.0)).normalized()
	crate.slide += Vector2(way.x, way.y * 0.5) * HEN_FLAP
	cargo.emit(SimEvent.Type.CRATE_FLAP, crate, boat.to_world(crate.position))


## Grip multiplier of a crate on the deck: next to honey it hardly moves.
static func stickiness(cargo: CargoSim, crate: CrateState) -> float:
	var honey: int = CrateDefs.index_of("honey")
	if crate.type == honey:
		return 1.0
	for other: CrateState in cargo.crates:
		if other.type == honey and other.zone == CrateState.Zone.DECK:
			if other.position.distance_to(crate.position) < HONEY_REACH:
				return HONEY_GRIP
	return 1.0
