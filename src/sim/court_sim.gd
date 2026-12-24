class_name CourtSim
extends RefCounted
## The river court after a leg (docs/whose-fault.md): pictures and pointing, the verdict, the
## letters. Runs on the captain's machine; the others see to_state(), in which nothing is told
## before its time: only that somebody has pointed, not at whom, and no errand before the letters.

enum Stage { POINT, VERDICT, LETTERS, OVER }

## The duck on the bench of the accused. Not a player slot.
const DUCK: int = 7
const NOBODY: int = -1
const PICTURES: int = 3
const PICTURES_ALONE: int = 2
## Seconds: from one picture to the next, the time to point, how soon it may end when all have,
## and the two parts after it.
const PER_PICTURE: float = 1.3
const POINTING: float = 11.0
const POINTING_ALONE: float = 6.0
const LOOK: float = 1.2
const VERDICT: float = 3.5
const LETTERS: float = 4.0
## Two for an errand nobody noticed, two for pointing at two holders.
const MOST_TICKETS: int = 4

var stage: Stage = Stage.POINT
## Seconds left of this stage.
var left: float = POINTING
var pictures: Array[Incident] = []
## Per slot at whom, NOBODY for not yet.
var points: PackedInt32Array = PackedInt32Array()
var away: PackedByteArray = PackedByteArray()
var guilty: int = NOBODY
## Who gets the bucket: not always the guilty one.
var wears: int = NOBODY
var tickets: PackedInt32Array = PackedInt32Array()
## True when the duck had the last word.
var was_tie: bool = false

var _errands: ErrandSim
var _had: int = 0
var _skips: PackedByteArray = PackedByteArray()
var _spent: float = 0.0
var _is_paid: bool = true
var _duck_saw: bool = true


## had: one bit per slot for everybody who had the bucket lately. arrived: errands are paid only
## when the boat came in. duck_saw: alone, whether the duck noticed.
func _init(
	incidents: Array[Incident],
	errands: ErrandSim,
	new_away: PackedByteArray,
	had: int,
	arrived: bool = true,
	duck_saw: bool = true
) -> void:
	pictures = incidents
	_errands = errands
	away = new_away.duplicate()
	_had = had
	_is_paid = arrived
	_duck_saw = duck_saw
	points.resize(away.size())
	points.fill(NOBODY)
	tickets.resize(away.size())
	_skips.resize(away.size())
	left = POINTING_ALONE if is_alone() else POINTING


func is_alone() -> bool:
	return away.count(0) <= 1


func is_over() -> bool:
	return stage == Stage.OVER


## Whom one can point at: everybody who is here, and the duck.
func suspects() -> PackedInt32Array:
	var found: PackedInt32Array = PackedInt32Array()
	for slot: int in away.size():
		if away[slot] == 0:
			found.append(slot)
	found.append(DUCK)
	return found


## False when it is no answer: too late, nobody there, or nobody asks this slot.
func point(slot: int, at: int) -> bool:
	if stage != Stage.POINT or slot < 0 or slot >= points.size() or away[slot] == 1:
		return false
	if not suspects().has(at):
		return false
	points[slot] = at
	return true


## A player has seen enough of this part.
func skip(slot: int) -> void:
	if stage != Stage.POINT and slot >= 0 and slot < _skips.size():
		_skips[slot] = 1


## Somebody came late: they may point like everybody. Somebody left: nobody waits for them.
func set_away(slot: int, is_away: bool) -> void:
	while away.size() <= slot:
		away.append(1)
		points.append(NOBODY)
		tickets.append(0)
		_skips.append(0)
	away[slot] = 1 if is_away else 0
	if stage == Stage.POINT and is_away:
		points[slot] = NOBODY
		for other: int in points.size():
			if points[other] == slot:
				points[other] = NOBODY


## Returns true when the crew has to hear of it: another part has begun.
func step(delta: float) -> bool:
	if is_over():
		return false
	left -= delta
	_spent += delta
	if stage == Stage.POINT:
		var shown: float = PER_PICTURE * float(pictures.size()) + LOOK
		if _all_pointed() and _spent >= shown:
			left = minf(left, 0.0)
	elif _all_skip():
		left = 0.0
	if left > 0.0:
		return false
	_next()
	return true


func _next() -> void:
	_skips.fill(0)
	match stage:
		Stage.POINT:
			_judge()
			stage = Stage.VERDICT
			left = VERDICT
		Stage.VERDICT:
			stage = (
				Stage.OVER if _errands == null or _errands.holders().is_empty() else Stage.LETTERS
			)
			left = LETTERS
		Stage.LETTERS:
			stage = Stage.OVER


func _all_pointed() -> bool:
	for slot: int in points.size():
		if away[slot] == 0 and points[slot] == NOBODY:
			return false
	return true


func _all_skip() -> bool:
	for slot: int in _skips.size():
		if away[slot] == 0 and _skips[slot] == 0:
			return false
	return _skips.size() > 0


## How many arms point at each suspect. Alone the duck has an arm, too: the prosecutor.
func counts() -> Dictionary[int, int]:
	var found: Dictionary[int, int] = {}
	for suspect: int in suspects():
		found[suspect] = 0
	for at: int in points:
		if found.has(at):
			found[at] += 1
	if is_alone():
		for slot: int in away.size():
			if away[slot] == 0:
				found[slot] += 1
	return found


func _judge() -> void:
	var found: Dictionary[int, int] = counts()
	guilty = _most(found)
	wears = guilty
	if _has_had(guilty):
		var others: Dictionary[int, int] = {}
		for suspect: int in found:
			if found[suspect] > 0 and not _has_had(suspect):
				others[suspect] = found[suspect]
		wears = _most(others) if not others.is_empty() else DUCK
	_pay()


## The one with most arms. On a tie the duck points at whoever is in more pictures, and when that
## is no answer either, it takes the blame.
func _most(found: Dictionary[int, int]) -> int:
	var top: int = 0
	for suspect: int in found:
		top = maxi(top, found[suspect])
	var tied: Array[int] = []
	for suspect: int in found:
		if found[suspect] == top and top > 0:
			tied.append(suspect)
	if tied.size() == 1:
		return tied[0]
	was_tie = true
	var seen: int = -1
	var best: int = DUCK
	for suspect: int in tied:
		var times: int = _times_seen(suspect)
		if times > seen:
			seen = times
			best = suspect
		elif times == seen:
			best = DUCK
	return best


func _times_seen(slot: int) -> int:
	var times: int = 0
	for picture: Incident in pictures:
		times += 1 if picture.who == slot or picture.by == slot else 0
	return times


func _has_had(slot: int) -> bool:
	return slot != DUCK and slot >= 0 and _had & (1 << slot) != 0


## The bits after this court: when everybody here has had the bucket it goes around again, but
## not to the same one at once.
func had_after() -> int:
	if wears == DUCK or wears == NOBODY:
		return _had
	var had: int = _had | (1 << wears)
	for slot: int in away.size():
		if away[slot] == 0 and had & (1 << slot) == 0:
			return had
	return 1 << wears


func was_noticed(holder: int) -> bool:
	if is_alone():
		return _duck_saw
	for slot: int in points.size():
		if slot != holder and points[slot] == holder:
			return true
	return false


func _pay() -> void:
	tickets.fill(0)
	if _errands == null or not _is_paid:
		return
	for holder: int in _errands.holders():
		if not _errands.is_done(holder) or holder >= tickets.size() or away[holder] == 1:
			continue
		tickets[holder] += 1 if was_noticed(holder) else 2
		for slot: int in points.size():
			if slot != holder and points[slot] == holder:
				tickets[slot] += 1


## What everybody may know now. Numbers only.
func to_state() -> Dictionary:
	var shown: Array = []
	for picture: Incident in pictures:
		shown.append([int(picture.kind), picture.who, picture.by, picture.tick])
	var pointed: Array = []
	for at: int in points:
		pointed.append(0 if at == NOBODY else 1)
	var state: Dictionary = {
		"stage": int(stage),
		"left": left,
		"pictures": shown,
		"pointed": pointed,
		"away": Array(away),
	}
	if stage == Stage.POINT:
		return state
	state["points"] = Array(points)
	state["guilty"] = guilty
	state["wears"] = wears
	state["tie"] = was_tie
	if stage == Stage.LETTERS:
		var letters: Array = []
		for holder: int in _errands.holders():
			letters.append(
				[
					holder,
					_errands.errands[holder],
					1 if _errands.is_done(holder) else 0,
					1 if was_noticed(holder) else 0
				]
			)
		state["letters"] = letters
		state["tickets"] = Array(tickets)
		state["paid"] = _is_paid
	return state
