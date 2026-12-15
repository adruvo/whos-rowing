class_name Contract
extends RefCounted
## Tells how a contract stands from the state of a leg. Nothing is stored here: the answer
## follows from the leg's counters, so it is always right, on a resumed leg too.

## OPEN can still go both ways, FAILED cannot be saved any more.
enum State { NONE, OPEN, FAILED, DONE }

## Share of the par time that counts as express.
const EXPRESS_PAR: float = 0.97
const RHYTHM_SHARE: float = 0.6
const ZOO_GOATS: int = 2
const ICE_BLOCKS: int = 2
const ICE_CONDITION: float = 0.5
const ANVILS: int = 3
const FISHED: int = 2
const STREAK: int = 8
## Part of the par time the scenic route must at least take.
const SCENIC_PAR: float = 1.33
const FISH: int = 2
const FISH_FRESH: float = 0.5
const FLOUR: int = 3
const FLOUR_DRY: float = 0.75
const HENS: int = 3
const WET_FEET: float = 0.3


static func state(id: String, leg: LegSim) -> State:
	if ContractDefs.index_of(id) < 0:
		return State.NONE
	if leg.phase == LegSim.Phase.DONE and leg.outcome != LegResult.Outcome.DELIVERED:
		return State.FAILED
	var at_end: bool = leg.phase == LegSim.Phase.DONE
	if _is_lost(id, leg):
		return State.FAILED
	if not at_end:
		return State.OPEN
	return State.DONE if _is_met(id, leg) else State.FAILED


## Coins the contract pays for a finished leg.
static func pay(id: String, leg: LegSim) -> int:
	return ContractDefs.reward(id) if state(id, leg) == State.DONE else 0


## The goal is out of reach, whatever the crew does now.
static func _is_lost(id: String, leg: LegSim) -> bool:
	var cargo: CargoSim = leg.cargo
	match id:
		"fragile":
			return leg.cracks > 0
		"express":
			return float(leg.river_ticks) > float(leg.par_ticks()) * EXPRESS_PAR
		"dry":
			return leg.crew.total_swims() > 0
		"full_load":
			var gone: int = cargo.count_in(CrateState.Zone.LOST)
			var left: int = cargo.count_in(CrateState.Zone.DOCK)
			return gone > 0 or (leg.phase != LegSim.Phase.DOCK and left > 0)
		"zoo":
			return _still_around(cargo, "goat", leg) < ZOO_GOATS
		"icebox":
			return _still_around(cargo, "ice", leg) < ICE_BLOCKS
		"anvils":
			return _still_around(cargo, "anvils", leg) < ANVILS
		"quiet":
			return leg.calls > 0 or leg.honks > 0
		"no_scratch":
			return leg.hull_lost > 0.0
		"fish_market":
			return _still_around(cargo, "fish", leg, FISH_FRESH) < FISH
		"bakery":
			return _still_around(cargo, "flour", leg, FLOUR_DRY) < FLOUR
		"henhouse":
			return _still_around(cargo, "hens", leg) < HENS
		"forward_only":
			return leg.back_strokes > 0
		"clean_blades":
			return leg.crabs > 0
		"lookout":
			return not leg.lookout_kept
		"floe_free":
			return leg.floe_hits > 0
	return false


static func _is_met(id: String, leg: LegSim) -> bool:
	var cargo: CargoSim = leg.cargo
	match id:
		"full_load":
			return cargo.aboard_count() == cargo.crates.size()
		"rhythm":
			return leg.rhythm.share() >= RHYTHM_SHARE
		"zoo":
			return _aboard(cargo, "goat", 0.0) >= ZOO_GOATS
		"icebox":
			return _aboard(cargo, "ice", ICE_CONDITION) >= ICE_BLOCKS
		"anvils":
			return _aboard(cargo, "anvils", 0.0) >= ANVILS
		"stern_first":
			# Backwards anywhere on the last stretch counts: the current turns a boat back
			# around, holding it there to the line was more than most crews could do.
			return leg.stern_seen or absf(leg.boat.drift_angle(leg.river)) > PI * 0.5
		"fish_market":
			return _aboard(cargo, "fish", FISH_FRESH) >= FISH
		"bakery":
			return _aboard(cargo, "flour", FLOUR_DRY) >= FLOUR
		"henhouse":
			return _aboard(cargo, "hens", 0.0) >= HENS
		"wet_feet":
			return leg.bilge.level >= WET_FEET
		"pirouette":
			return absf(leg.spun) >= TAU
		"polar_dip":
			for member: CrewMember in leg.crew.members:
				if member.swims == 0 and member.state != CrewMember.State.AWAY:
					return false
			return true
		"fish_out":
			return leg.crew.fished >= FISHED
		"long_streak":
			return leg.rhythm.best_streak >= STREAK
		"scenic":
			return float(leg.river_ticks) >= float(leg.par_ticks()) * SCENIC_PAR
		"tower":
			for crate: CrateState in cargo.crates:
				if crate.zone == CrateState.Zone.DECK and crate.level >= 2:
					return true
			return false
	return true


static func _aboard(cargo: CargoSim, id: String, condition: float) -> int:
	var type: int = CrateDefs.index_of(id)
	var total: int = 0
	for crate: CrateState in cargo.crates:
		if crate.type == type and crate.is_aboard() and crate.condition >= condition:
			total += 1
	return total


## Crates of a type that can still arrive: not lost, not left on the dock and, with a
## condition, not worse than that already.
static func _still_around(cargo: CargoSim, id: String, leg: LegSim, condition: float = 0.0) -> int:
	var type: int = CrateDefs.index_of(id)
	var total: int = 0
	for crate: CrateState in cargo.crates:
		if crate.type != type or crate.zone == CrateState.Zone.LOST:
			continue
		if crate.condition < condition:
			continue
		if crate.zone == CrateState.Zone.DOCK and leg.phase != LegSim.Phase.DOCK:
			continue
		total += 1
	return total
