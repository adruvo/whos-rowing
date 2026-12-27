class_name KitRules
extends RefCounted
## What the kits of this voyage change on a leg (docs/stations.md, KitDefs). The steps that only
## bring parts are in BoatSpec; here are the ones that change a rule.

## What an event of the type KIT tells: something went into the hold, got wet there, the animals
## kicked, the boat is about to go under, it lives, and the river paid something back.
enum Beat { STOWED, RUINED, HOP, SINKING, SAVED, TREASURE, MORE }

## Tinker 2: hull points one stroke of a dry pump mends.
const TAR: float = 1.0
## Tinker 3: ticks to pump a boat that broke down to this much water, and the hull it has then.
const CHANCE_TICKS: int = 14 * LegSim.TICKS_PER_SECOND
const CHANCE_WATER: float = 0.45
const CHANCE_HULL: float = 0.3
## Fisher 2: the net takes crates this close to the bow. Fisher 3: so many pay twice on a leg.
const NET_REACH: float = 3.6
const TREASURES: int = 3
## Icebreaker 3: a bow this fast (m/s) goes through a rock, and what it keeps of its speed.
const RAM_SPEED: float = 2.4
const RAM_KEEPS: float = 0.72
## Coins for the stone of each broken rock, for so many on a leg.
const RUBBLE: int = 20
const RUBBLE_MOST: int = 4
## Tinker 2: coins for a boat that comes home with most of its hull.
const SHINE: int = 35
const SHINE_FROM: float = 0.9
## Circus 1: so many crates are animals.
## 3: what each kick gives the boat, at most, and the pause.
const ANIMALS: int = 2
const HOP: float = 0.8
const HOP_MOST: float = 2.4
const HOP_REST: int = 6 * LegSim.TICKS_PER_SECOND
## Smuggler 3: so much water spoils what is in the hold.
const HOLD_WET: float = 0.5

## One bit per crate that pays twice because the river gave it back.
var golden: int = 0
## Ticks left to save a boat that broke, -1 while it is whole.
var chance: int = -1
var is_chance_used: bool = false
## Ticks until the animals kick again.
var hop_in: int = 0
## Somebody who wants something has had the first of two crates.
var has_paid: bool = false

var _steps: PackedByteArray = PackedByteArray()
## One bit per crate that was in the river on the last tick.
var _wet: int = 0


func _init(steps: PackedByteArray = PackedByteArray()) -> void:
	_steps = steps.duplicate()
	_steps.resize(KitDefs.count())


func has(kit: KitDefs.Kit, step: int = 1) -> bool:
	return _steps[kit] >= step


## Racer 3: one person with both oars is as good as two.
func is_one_two() -> bool:
	return has(KitDefs.Kit.RACER, 3)


## The boat leaves the dock: the dearest crates go below.
func cast_off(leg: LegSim) -> void:
	var room: int = mini(_steps[KitDefs.Kit.SMUGGLER], 2)
	while room > 0 and leg.cargo.count_in(CrateState.Zone.DECK) > 1:
		room -= 1
		var best: CrateState = null
		for crate: CrateState in leg.cargo.crates:
			if crate.zone == CrateState.Zone.DECK:
				if best == null or CrateDefs.VALUES[crate.type] > CrateDefs.VALUES[best.type]:
					best = crate
		best.zone = CrateState.Zone.HOLD
		best.level = 0
		best.slide = Vector2.ZERO
		_tell(leg, Beat.STOWED, best.id)


## One tick on the river, after the boat and the crew.
func step(leg: LegSim) -> void:
	hop_in = maxi(hop_in - 1, 0)
	_net(leg)
	_watch_river(leg)
	_watch_hold(leg)
	if chance < 0:
		return
	chance -= 1
	if leg.bilge.level <= CHANCE_WATER:
		chance = -1
		leg.boat.hull = leg.spec.hull_max * CHANCE_HULL
		_tell(leg, Beat.SAVED)
	elif chance <= 0:
		chance = -1
		leg.boat.hull = 0.0


## The hull is gone. False when the boat gets its one chance, or still has it.
func sinks(leg: LegSim) -> bool:
	if chance > 0:
		leg.boat.hull = 1.0
		return false
	if is_chance_used or not has(KitDefs.Kit.TINKER, 3):
		return true
	is_chance_used = true
	chance = CHANCE_TICKS
	leg.boat.hull = 1.0
	leg.bilge.level = 1.0
	_tell(leg, Beat.SINKING)
	return false


## A stroke of the pump in a dry boat.
func tar(leg: LegSim) -> void:
	if has(KitDefs.Kit.TINKER, 2):
		leg.boat.hull = minf(leg.boat.hull + TAR, leg.spec.hull_max)


func treasures() -> int:
	var count: int = 0
	for id: int in 32:
		count += (golden >> id) & 1
	return count


## Somebody honked.
func honked(leg: LegSim) -> void:
	if not has(KitDefs.Kit.CIRCUS, 3) or hop_in > 0 or leg.phase != LegSim.Phase.RIVER:
		return
	var kicks: int = 0
	for crate: CrateState in leg.cargo.crates:
		if crate.zone == CrateState.Zone.DECK and ErrandDefs.is_animal(crate.type):
			kicks += 1
			# Whoever kicks slides back, and nobody likes to be shouted at.
			if not crate.guarded:
				crate.slide.y -= 0.7
	if kicks == 0 or leg.boat.is_airborne():
		return
	hop_in = HOP_REST
	leg.boat.velocity += leg.boat.forward() * minf(HOP * float(kicks), HOP_MOST)
	_tell(leg, Beat.HOP, kicks)


## Smuggler 2: they all know there is more where that came from. True for the first crate somebody
## is bought off with, it is not enough.
func wants_more(leg: LegSim, crate: CrateState) -> bool:
	if not has(KitDefs.Kit.SMUGGLER, 2) or leg.cargo.aboard_count() <= 1:
		return false
	has_paid = not has_paid
	if has_paid:
		Trouble.take(crate)
		_tell(leg, Beat.MORE, crate.id)
	return has_paid


## Coins the kits add to what the crates aboard pay.
func extra(leg: LegSim) -> int:
	var coins: int = RUBBLE * mini(leg.boat.broken.size(), RUBBLE_MOST)
	if has(KitDefs.Kit.TINKER, 2) and leg.boat.hull >= leg.spec.hull_max * SHINE_FROM:
		coins += SHINE
	for crate: CrateState in leg.cargo.crates:
		if not crate.is_aboard():
			continue
		var pay: int = CrateDefs.payout(crate.type, crate.condition)
		if golden & (1 << crate.id):
			coins += pay
		if has(KitDefs.Kit.SMUGGLER, 3) and crate.zone == CrateState.Zone.HOLD:
			coins += pay
	return coins


## What the circus brings to the dock instead of the last crates. weights: what this river has.
func bring(types: PackedInt32Array, rng: SimRng) -> void:
	if not has(KitDefs.Kit.CIRCUS):
		return
	var animals: PackedInt32Array = PackedInt32Array()
	for type: int in CrateDefs.count():
		if ErrandDefs.is_animal(type):
			animals.append(type)
	for index: int in mini(ANIMALS, types.size()):
		types[types.size() - 1 - index] = animals[rng.range_int(0, animals.size() - 1)]


## For the snapshot: the seconds of the chance in five bits, then whether it is gone and whether the
## animals would kick.
func packed() -> int:
	var left: int = ceili(float(maxi(chance, 0)) / float(LegSim.TICKS_PER_SECOND))
	var ready: bool = has(KitDefs.Kit.CIRCUS, 3) and hop_in == 0
	return mini(left, 31) | (int(is_chance_used) << 5) | (int(ready) << 6)


## Goes on from a picture of the leg.
func adopt(new_golden: int, bits: int) -> void:
	golden = new_golden
	is_chance_used = bits & 32 != 0
	chance = (bits & 31) * LegSim.TICKS_PER_SECOND if bits & 31 else -1
	hop_in = 0 if bits & 64 else HOP_REST


static func seconds_left(bits: int) -> int:
	return bits & 31


static func can_hop(bits: int) -> bool:
	return bits & 64 != 0


## Fisher 2: with somebody at the bow the net brings in what swims by.
func _net(leg: LegSim) -> void:
	if not has(KitDefs.Kit.FISHER, 2) or not leg.crew.someone_at_bow():
		return
	var bow: Vector2 = leg.boat.to_world(PolePush.BOW)
	var crate: CrateState = leg.cargo.nearest(CrateState.Zone.WATER, bow, NET_REACH)
	if crate == null:
		return
	var spot: Vector2 = leg.cargo.free_spot(CargoSim.EDGE_Y)
	if spot.is_finite() and leg.cargo.place_on_deck(crate, spot):
		leg.crew.fished += 1


## Whoever takes a crate out of the river: the first few pay twice.
func _watch_river(leg: LegSim) -> void:
	if not has(KitDefs.Kit.FISHER, 3):
		return
	for crate: CrateState in leg.cargo.crates:
		var bit: int = 1 << crate.id
		if crate.zone == CrateState.Zone.WATER:
			_wet |= bit
			continue
		var is_out: bool = _wet & bit != 0 and crate.is_aboard()
		_wet &= ~bit
		if is_out and golden & bit == 0 and treasures() < TREASURES:
			golden |= bit
			_tell(leg, Beat.TREASURE, crate.id)


func _watch_hold(leg: LegSim) -> void:
	if not has(KitDefs.Kit.SMUGGLER, 3) or leg.bilge.level < HOLD_WET:
		return
	for crate: CrateState in leg.cargo.crates:
		if crate.zone == CrateState.Zone.HOLD and crate.condition > CrateDefs.CONDITION_FLOOR:
			crate.condition = CrateDefs.CONDITION_FLOOR
			_tell(leg, Beat.RUINED, crate.id)


func _tell(leg: LegSim, beat: Beat, who: int = -1) -> void:
	leg.events.append(SimEvent.create(SimEvent.Type.KIT, who, float(beat), leg.boat.position))
