class_name VoyageRiver
extends RefCounted
## The river of a leg with the rules of its voyage: a stage of the season, a step of the high water
## or the pair of a daily river. Every machine makes it from the same numbers.


static func make(
	river_index: int, leg_index: int, seed_value: int, stage: int, level: int, day: int
) -> River:
	var river: River = RiverGen.generate(river_index, leg_index, seed_value, stage)
	river.level = level
	river.day = day
	if day >= 0:
		river.troubles = duet(river, DailyDefs.pair_of(day))
	elif MixCode.is_mix(stage) and MixCode.pair_index(stage) >= 0:
		river.troubles = duet(river, DailyDefs.PAIRS[MixCode.pair_index(stage)])
	elif DifficultyDefs.is_paired(level) and StageDefs.rule(stage) != StageDefs.Rule.PAIRS:
		river.troubles = StageRules.pair_up(river.troubles)
	river.is_night = river.is_night or DifficultyDefs.is_night(level)
	return river


## The leg after this one.
static func after(river: River) -> River:
	return make(
		river.river_index,
		river.leg_index + 1,
		river.seed_value,
		river.stage,
		river.level,
		river.day
	)


## Only two of them on the whole river, the second one always on the heels of the first.
static func duet(river: River, pair: Vector2i) -> PackedVector4Array:
	var both: PackedVector4Array = PackedVector4Array()
	for place: Vector4 in river.troubles:
		if place.w > 0.5:
			continue
		if TroubleDefs.is_big(roundi(place.x)):
			both.append(place)
			continue
		if TroubleDefs.HAS_PLACE[pair.x] == 1:
			if river.is_forked(place.z, 8.0):
				continue
			TroubleDealer.clear(river, place.z)
		both.append(Vector4(float(pair.x), place.y, place.z, 0.0))
		both.append(Vector4(float(pair.y), place.y, place.z + StageRules.LATER, 1.0))
	return both
