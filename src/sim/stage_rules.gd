class_name StageRules
extends RefCounted
## What the rule of a stage (StageDefs) changes on a leg: who waits on the river, what the cargo
## does, how much has arrived and whether the big one was beaten.

## Piers a leg can have (LegSnapshot.served is a byte).
const PIERS: int = 8
## The big ones that go on for a whole leg begin so far from the dock (m).
const FROM: float = 24.0
## The rope or the arm across the river, from the finish (m).
const GATE: float = 26.0
## Nobody else is there so far before a gate.
const ROOM: float = 86.0
## The second of a pair comes so much later (m), while the first one is at work.
const LATER: float = 5.0
## So many come on a leg of the first two stages.
const EASY_GUESTS: int = 2
## Ice for the king melts so much faster than elsewhere, by the number of the crew.
const MELT_MORE: PackedFloat32Array = [1.4, 1.7, 2.0, 2.0]
## What a call or a horn does to a cargo that sleeps: to the nerves of an animal, and to all.
const FRIGHT: float = 0.4
const SCRATCH: float = 0.04
## Share of the crates that has to arrive on the highest water.
const HIGHEST: float = 0.75
## Big ones that have a leg to themselves.
const ALONE: PackedByteArray = [
	TroubleDefs.Kind.WEDDING, TroubleDefs.Kind.REGATTA, TroubleDefs.Kind.CUSTOMS
]
## Big ones that are over at the line when nothing worse has happened.
const ENDS_AT_THE_LINE: PackedByteArray = [
	TroubleDefs.Kind.REGATTA, TroubleDefs.Kind.BELL, TroubleDefs.Kind.CUSTOMS
]
## Crates the water never takes from somebody alone on the map.
const TIED_ALONE: int = 3
## What Auntie leaves on the plate for a course.
const COURSE_PAY: int = 40


## The leg of a big one that goes on from the dock to the yard.
static func deal(river: River, big: int) -> PackedVector4Array:
	if big == TroubleDefs.Kind.WEDDING:
		TroubleDealer.clear(river, gate_y(river))
	var side: float = float(posmod(river.seed_value, 4))
	return PackedVector4Array([Vector4(float(big), side, FROM, 0.0)])


## The others, and Auntie at the end of them.
static func make_room(river: River, found: PackedVector4Array) -> PackedVector4Array:
	var gate: float = gate_y(river)
	var kept: PackedVector4Array = PackedVector4Array()
	for place: Vector4 in found:
		if place.z < gate - ROOM and roundi(place.x) != TroubleDefs.Kind.KRAKEN:
			kept.append(place)
	TroubleDealer.clear(river, gate)
	kept.append(Vector4(float(TroubleDefs.Kind.LUNCH), 0.0, gate, 0.0))
	return kept


## Whoever comes, comes with a friend who climbs aboard: the goose, or a beaver after a goose.
static func pair_up(found: PackedVector4Array) -> PackedVector4Array:
	var both: PackedVector4Array = PackedVector4Array()
	for place: Vector4 in found:
		if place.w > 0.5:
			continue
		if TroubleDefs.is_big(roundi(place.x)):
			both.append(place)
			continue
		var is_goose: bool = roundi(place.x) == TroubleDefs.Kind.GOOSE
		var friend: int = TroubleDefs.Kind.BEAVERS if is_goose else TroubleDefs.Kind.GOOSE
		both.append(place)
		both.append(Vector4(float(friend), place.y, place.z + LATER, 1.0))
	return both


## Where the rope of the wedding hangs and where Auntie lies: open water shortly before the end.
static func gate_y(river: River) -> float:
	var y: float = river.finish_y() - GATE
	while y > river.finish_y() * 0.6 and river.is_forked(y, 8.0):
		y -= 4.0
	return y


## True for a leg that ends with something across the river.
static func has_gate(stage: int, river_leg: int) -> bool:
	var big: int = StageDefs.big_kind(stage, river_leg)
	return big == TroubleDefs.Kind.WEDDING or big == TroubleDefs.Kind.LUNCH


## The first stages are for a new crew: fewer who want something of it, or none of the guests.
static func thin_out(stage: int, river_leg: int, found: PackedVector4Array) -> PackedVector4Array:
	if not StageDefs.is_easy(stage) or StageDefs.is_big(stage):
		return found
	var is_opening: bool = stage == 0 and river_leg == StageDefs.first_leg(stage)
	return found.slice(0, 1 if is_opening else EASY_GUESTS)


## How gentle a leg is to its cargo. Alone nobody can hold the crates: with a client no knock takes
## more than half of them then.
static func forgive(cargo: CargoSim, river: River, players: int) -> void:
	var is_lost_alone: bool = players == 1 and StageDefs.has_rule(river.stage)
	cargo.is_merciful = river.leg_index == 0 or is_lost_alone
	cargo.tied = TIED_ALONE if is_lost_alone else 1
	cargo.spills = StageDefs.EASY_SPILLS if StageDefs.is_easy(river.stage) else CargoSim.ANY


## Crates that have to arrive, 0 when nobody counts them: on a stage, and on the highest water.
static func needed(stage: int, level: int, crates: int, players: int = StageDefs.CREW) -> int:
	if DifficultyDefs.is_counted(level) and not MixCode.is_mix(stage):
		return ceili(float(crates) * HIGHEST - 0.001)
	return StageDefs.needed(stage, crates, players)


## Once per tick on the river.
static func step(leg: LegSim) -> void:
	match StageDefs.rule(leg.river.stage):
		StageDefs.Rule.MELTS:
			var faster: float = StageDefs.for_crew(MELT_MORE, leg.crew.active_count())
			for crate: CrateState in leg.cargo.crates:
				if CrateDefs.NATURES[crate.type] == CrateDefs.Nature.MELTS and crate.is_aboard():
					var more: float = CargoLife.MELT_PER_SECOND * (faster - 1.0) * BoatSim.DT
					crate.condition = maxf(crate.condition - more, CargoLife.MELT_FLOOR)
		StageDefs.Rule.HUSH:
			if _is_loud(leg):
				_wake(leg)


static func _is_loud(leg: LegSim) -> bool:
	if leg.last_call_tick == leg.tick and leg.calls > 0:
		return true
	for event: SimEvent in leg.events:
		if event.type == SimEvent.Type.HONK:
			return true
	return false


static func _wake(leg: LegSim) -> void:
	for crate: CrateState in leg.cargo.crates:
		if not crate.is_aboard():
			continue
		crate.condition = maxf(crate.condition - SCRATCH, 0.1)
		if ErrandDefs.is_animal(crate.type):
			crate.stress = minf(crate.stress + FRIGHT, 1.0)


## What counts as arrived: what is aboard, and what Auntie had for lunch.
static func arrived(leg: LegSim) -> int:
	var aboard: int = leg.cargo.aboard_count() + _courses(leg)
	if StageDefs.rule(leg.river.stage) != StageDefs.Rule.POST:
		return aboard
	return post_count(aboard, leg.mail.served, leg.cargo.from_dock())


## With the post, a parcel in the hands of its pier has arrived, whoever dropped the next one.
static func post_count(aboard: int, served: int, loaded: int) -> int:
	for pier: int in PIERS:
		aboard += 1 if served & (1 << pier) != 0 else 0
	return mini(aboard, loaded)


static func lunch_pay(leg: LegSim) -> int:
	return _courses(leg) * COURSE_PAY


static func _courses(leg: LegSim) -> int:
	for trouble: Trouble in leg.troubles.active:
		if trouble.now.kind == TroubleDefs.Kind.LUNCH:
			return TroubleLunch.courses(trouble.now)
	return 0


## True when no big one was on this leg, or the crew got the better of it.
static func is_big_beaten(leg: LegSim) -> bool:
	var big: int = StageDefs.big_kind(leg.river.stage, leg.river.leg_index)
	if big == TroubleDefs.Kind.NONE:
		return true
	for entry: int in leg.troubles.diary:
		if entry / 16 == big:
			return entry % 16 != TroubleRecord.Phase.WON
	# A race and a bell are over at the line. A song or a lunch nobody finished is not.
	return big in ENDS_AT_THE_LINE


## The seals this leg earned besides the arrival (StageDefs.WISH, FOLLY).
static func seals(leg: LegSim) -> int:
	var stage: int = leg.river.stage
	if not StageDefs.is_stage(stage):
		return 0
	var found: int = 0
	if Contract.state(StageDefs.wish(stage), leg) == Contract.State.DONE:
		found |= StageDefs.WISH
	if Folly.state(StageDefs.folly(stage), leg) == Contract.State.DONE:
		found |= StageDefs.FOLLY
	return found
