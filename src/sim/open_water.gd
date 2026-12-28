class_name OpenWater
extends RefCounted
## What a voyage does differently on the open river (OpenRun): its legs come from the crossroads,
## a lost one costs a lifebuoy, and the yard has the two ways on where the contracts hang.

const OFFER: String = "way"


static func voyage(
	players: int,
	new_seed: int,
	week: int,
	met: PackedInt32Array,
	hull: int = 0,
	kits: PackedStringArray = PackedStringArray(),
	gifts: int = Harbour.LETTERS
) -> VoyageSim:
	var fresh: VoyageSim = VoyageSim.new(0, players, new_seed, 0, false)
	fresh.boat_type = clampi(hull, 0, HullDefs.count() - 1)
	fresh.gifts = gifts
	fresh.open = OpenRun.start(new_seed, week, met)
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
	voyage_now.demo_capped = false
	voyage_now.leg_total = RiverDefs.LEGS_PER_RIVER
	voyage_now.leg_index = MixCode.leg(code)
	voyage_now.difficulty = Mixer.level(run.number)


## The two ways on hang in the yard. One of them is always taken.
static func post(voyage_now: VoyageSim) -> void:
	var names: PackedStringArray = PackedStringArray()
	for index: int in voyage_now.open.ways.size():
		names.append(OFFER + str(index))
	voyage_now.offers = names
	voyage_now.contract = names[voyage_now.open.way]


## The leg is over. False when it was the last boat.
static func finish(voyage_now: VoyageSim) -> bool:
	var leg: LegSim = voyage_now.leg
	var is_won: bool = voyage_now.last_result.is_success() and StageRules.is_big_beaten(leg)
	var goes_on: bool = voyage_now.open.finish(is_won)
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


## The next step of the kit that has fewer. With both full the hull is mended.
static func _give_step(voyage_now: VoyageSim) -> void:
	var best: String = ""
	for id: String in KitDefs.packed(voyage_now.upgrades):
		if voyage_now.level(id) >= KitDefs.STEPS:
			continue
		if best.is_empty() or voyage_now.level(id) < voyage_now.level(best):
			best = id
	if best.is_empty():
		voyage_now.hull = voyage_now.hull_max()
		return
	voyage_now.upgrades[best] = voyage_now.level(best) + 1
