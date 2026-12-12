class_name SimFixtures
extends RefCounted
## Hand made rivers and input helpers for the sim tests.


## A straight river along y with constant width and current and no obstacles.
static func straight(length: float = 400.0, half_width: float = 11.0, flow: float = 0.0) -> River:
	var river: River = River.new()
	river.length = length
	var samples: int = int(length / River.STEP) + 1
	river.center.resize(samples)
	river.lane.resize(samples)
	river.half_width.resize(samples)
	river.half_width.fill(half_width)
	river.current.resize(samples)
	river.current.fill(flow)
	river.kinds.resize(samples)
	return river


static func inputs(count: int) -> Array[PlayerInput]:
	var list: Array[PlayerInput] = []
	for slot: int in count:
		list.append(PlayerInput.new())
	return list


## A leg on a straight river with the crew seated and the given crates on the deck.
static func leg_on_river(
	river: River, players: int = 1, types: PackedInt32Array = [0, 3], seed_value: int = 1
) -> LegSim:
	var spec: BoatSpec = BoatSpec.from_upgrades({}, players)
	var leg: LegSim = LegSim.new(river, spec, players, types, SimRng.new(seed_value))
	for index: int in types.size():
		leg.cargo.place_on_deck(leg.cargo.crates[index], CargoSim.deck_slot(index))
	leg.crew.seat_all(leg.cargo)
	return leg


## Steps a leg with the same inputs until it is on the river.
static func cast_off(leg: LegSim, held: Array[PlayerInput]) -> void:
	for tick: int in LegSim.CAST_OFF_TICKS + 5:
		if leg.phase != LegSim.Phase.DOCK:
			return
		leg.step(held)
