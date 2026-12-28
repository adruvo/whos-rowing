class_name OpenWater
extends RefCounted
## What a voyage does differently on the open river (OpenRun): its legs come from the crossroads,
## a lost one costs a lifebuoy, and after the yard the crew points at one of two ways on.

const OFFER: String = "way"


static func voyage(
	players: int,
	new_seed: int,
	week: int,
	met: PackedInt32Array,
	hull: int = 0,
	kits: PackedStringArray = PackedStringArray(),
	gifts: int = Harbour.LETTERS,
	waited: int = 0
) -> VoyageSim:
	var fresh: VoyageSim = VoyageSim.new(0, players, new_seed, 0, false)
	fresh.boat_type = clampi(hull, 0, HullDefs.count() - 1)
	fresh.gifts = gifts
	fresh.open = OpenRun.start(new_seed, week, met, waited)
	fresh.upgrades = KitDefs.pack(kits, 2 if gifts & Harbour.STEP else 1)
	fresh.start_leg()
	return fresh


## The voyage stands before the stretch the crew has picked.
static func enter(voyage_now: VoyageSim) -> void:
	var run: OpenRun = voyage_now.open
	var code: int = run.code()
	voyage_now.river_index = MixCode.river(code)
	voyage_now.seed_value = run.water()
	voyage_now.stage = code
	voyage_now.crossroads = null
	voyage_now.demo_capped = false
	voyage_now.leg_total = RiverDefs.LEGS_PER_RIVER
	voyage_now.leg_index = MixCode.leg(code)
	voyage_now.difficulty = Mixer.level(run.number)


## The crew stands before the two ways on.
static func post(voyage_now: VoyageSim) -> void:
	var names: PackedStringArray = PackedStringArray()
	for index: int in voyage_now.open.ways.size():
		names.append(OFFER + str(index))
	voyage_now.offers = names
	voyage_now.contract = ""
	voyage_now.crossroads = Crossroads.new(voyage_now.player_count)


## The leg is over. False when it was the last boat.
static func finish(voyage_now: VoyageSim) -> bool:
	var leg: LegSim = voyage_now.leg
	var is_won: bool = voyage_now.last_result.is_success() and StageRules.is_big_beaten(leg)
	var goes_on: bool = voyage_now.open.finish(is_won, TroubleVisitor.was_met(leg))
	if not is_won:
		voyage_now.hull = maxf(voyage_now.hull, voyage_now.hull_max() * OpenRun.RAISED)
		return goes_on
	match voyage_now.open.prize():
		MixCode.Prize.COINS:
			voyage_now.coins += OpenRun.COINS
			voyage_now.earned += OpenRun.COINS
		MixCode.Prize.HULL:
			voyage_now.hull = voyage_now.hull_max()
		MixCode.Prize.KIT:
			_give_step(voyage_now)
	return goes_on


## The kit that grows when a stretch pays a step: the one that has fewer, "" with both full.
static func next_kit(upgrades: Dictionary) -> String:
	var best: String = ""
	for id: String in KitDefs.packed(upgrades):
		var level: int = Loose.number(upgrades, id)
		if level >= KitDefs.STEPS:
			continue
		if best.is_empty() or level < Loose.number(upgrades, best):
			best = id
	return best


## With both kits full the hull is mended.
static func _give_step(voyage_now: VoyageSim) -> void:
	var best: String = next_kit(voyage_now.upgrades)
	if best.is_empty():
		voyage_now.hull = voyage_now.hull_max()
		return
	voyage_now.open.kit = best
	voyage_now.upgrades[best] = voyage_now.level(best) + 1
