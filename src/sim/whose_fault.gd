class_name WhoseFault
extends RefCounted
## Everything of a voyage that asks whose fault it was (docs/whose-fault.md): the secret errands of
## the leg, what happened on it, the river court after it and the bucket on the next one. The
## captain's machine owns it, inside the VoyageSim.

## Seed of the errands. Not derived from the seed of the voyage, which every guest knows: the game
## sets it from the system's random source, and it is never sent nor saved.
var secret: int = 0
## The captain's switch. Off: no court from now on, no errands and no bucket from the next leg on.
var is_on: bool = true
## Per slot 1 for a bare head, there is no hat to steal. The game tells, the rules know no hats.
var bare: PackedByteArray = PackedByteArray()
## func(incident: Incident) -> bool: is there a good photograph of it? The game knows.
var has_picture: Callable = Callable()
var errands: ErrandSim = ErrandSim.new()
## The bundles of letters that are open (ErrandDefs.PACKS), a bit each.
var packs: int = Harbour.LETTERS
var diary: IncidentLog = IncidentLog.new()
var court: CourtSim
## Who wears the bucket on this leg: a slot, CourtSim.DUCK, or CourtSim.NOBODY.
var bucket: int = CourtSim.NOBODY
## Bits of who had it lately, see CourtSim.had_after.
var had: int = 0

## The captain who knew the errands of this leg is gone, and they with them.
var is_void: bool = false

var _rng: SimRng
var _is_running: bool = false
var _is_first: bool = false
var _used: PackedInt32Array = PackedInt32Array()
var _times: PackedInt32Array = PackedInt32Array()


## A leg begins. The first one of a voyage has no errands.
func begin_leg(leg: LegSim, leg_index: int, away: PackedByteArray) -> void:
	_is_running = is_on
	_is_first = leg_index < 1
	court = null
	is_void = false
	diary = IncidentLog.new()
	errands = ErrandSim.new(away.size())
	for slot: int in mini(bare.size(), leg.crew.pranks.bare.size()):
		leg.crew.pranks.bare[slot] = bare[slot]
	if not is_on:
		bucket = CourtSim.NOBODY
		return
	# The game gives the secret before any second leg: without one this leg began on another machine.
	is_void = leg_index > 0 and secret == 0
	if leg_index < 1 or is_void:
		return
	if _rng == null:
		_rng = SimRng.new(secret)
	_draw(leg, leg_index == 1, away)


## How many errands a crew of so many gets, from a number 0 to 1.
static func holders_for(people: int, luck: float) -> int:
	match people:
		0:
			return 0
		1:
			return 1 if luck < 0.75 else 0
		2:
			return 0 if luck < 0.2 else (1 if luck < 0.65 else 2)
	return 0 if luck < 0.15 else (1 if luck < 0.65 else 2)


func _draw(leg: LegSim, is_easy: bool, away: PackedByteArray) -> void:
	var here: Array[int] = []
	for slot: int in away.size():
		if away[slot] == 0:
			here.append(slot)
	_times.resize(maxi(_times.size(), away.size()))
	var kinds: Array[int] = []
	for turn: int in mini(holders_for(here.size(), _rng.next_float()), here.size()):
		# Whoever had fewer is likelier, never certain: a sure order would give the holder away.
		var least: int = 1000
		for slot: int in here:
			least = mini(least, _times[slot])
		var weights: PackedFloat32Array = PackedFloat32Array()
		for slot: int in here:
			weights.append(1.0 / float(1 + 3 * (_times[slot] - least)))
		var slot: int = here[_rng.weighted_index(weights)]
		here.erase(slot)
		var errand: int = _pick(leg, is_easy, away.count(0), kinds)
		if errand < 0:
			return
		kinds.append(ErrandDefs.kind(errand))
		_used.append(errand)
		_times[slot] += 1
		errands.give(slot, errand)


func _pick(leg: LegSim, is_easy: bool, people: int, kinds: Array[int]) -> int:
	var fresh: Array[int] = []
	var known: Array[int] = []
	for errand: int in ErrandDefs.count():
		if not ErrandSim.fits(errand, leg, people) or ErrandDefs.kind(errand) in kinds:
			continue
		if packs & (1 << ErrandDefs.PACKS[errand]) == 0:
			continue
		if is_easy and ErrandDefs.EASY[errand] == 0:
			continue
		if ErrandDefs.COSTLY.has(errand) and _rng.chance(0.5):
			continue
		if _used.has(errand):
			known.append(errand)
		else:
			fresh.append(errand)
	var from: Array[int] = fresh if not fresh.is_empty() else known
	return from[_rng.pick_index(from.size())] if not from.is_empty() else -1


## One tick of the leg is over.
func watch(leg: LegSim) -> void:
	if _is_running:
		errands.watch(leg)
		diary.read(leg)


func heard(slot: int, call: int, leg: LegSim) -> void:
	if _is_running:
		errands.heard(slot, call, leg)


## The leg is over: the court sits when there is a picture to show.
func end_leg(arrived: bool, away: PackedByteArray) -> void:
	var worn: int = bucket
	bucket = CourtSim.NOBODY
	court = null
	if not _is_running or not is_on:
		return
	var here: PackedInt32Array = PackedInt32Array()
	for slot: int in away.size():
		if away[slot] == 0:
			here.append(slot)
	if _is_first and here.size() < 2:
		# Somebody alone has enough to learn on the first leg.
		return
	var limit: int = CourtSim.PICTURES if here.size() > 1 else CourtSim.PICTURES_ALONE
	var pictures: Array[Incident] = diary.choose(limit, here, worn, has_picture)
	# Without a picture there is nothing to ask, but somebody may have been very quiet.
	if pictures.is_empty() and errands.done.count(1) == 0:
		return
	var duck_saw: bool = _rng == null or _rng.chance(0.5)
	court = CourtSim.new(pictures, errands, away, had, arrived, duck_saw)


## True when letters go out on this leg. The first one of a voyage has none.
func has_letters(leg_index: int) -> bool:
	return _is_running and leg_index > 0


func is_sitting() -> bool:
	return court != null and not court.is_over()


## Returns true when the crew has to hear of it.
func step_court(delta: float) -> bool:
	if not is_sitting():
		return false
	var before: CourtSim.Stage = court.stage
	var changed: bool = court.step(delta)
	if changed and before == CourtSim.Stage.POINT:
		had = court.had_after()
	if court.is_over():
		bucket = court.wears
	return changed


func set_away(slot: int, is_away: bool) -> void:
	if is_sitting():
		court.set_away(slot, is_away)


## A new player has a seat, without a letter on this leg.
func add_player(slot: int) -> void:
	errands.fit(slot + 1)
	if is_sitting():
		court.set_away(slot, false)


## For the voyage state and the save: nothing secret, only who wears the bucket.
func to_dict() -> Dictionary:
	return {"bucket": bucket, "had": had}


func from_dict(data: Dictionary) -> void:
	var worn: int = Loose.number(data, "bucket") if data.has("bucket") else CourtSim.NOBODY
	var is_someone: bool = worn >= 0 and worn < BoatSpec.MAX_SEATS
	bucket = worn if is_someone or worn == CourtSim.DUCK else CourtSim.NOBODY
	had = clampi(Loose.number(data, "had"), 0, (1 << BoatSpec.MAX_SEATS) - 1)
