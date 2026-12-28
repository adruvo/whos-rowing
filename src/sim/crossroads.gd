class_name Crossroads
extends RefCounted
## Where the open river divides (docs/open-river.md): everybody points at one of the two ways, and
## all see who points where. When all have, there are a few seconds to change your mind or somebody
## else's. Most arms win. On a tie whoever wears the bucket has the last word, and without a bucket
## the duck, who likes trouble.

const NOBODY: int = -1
## The way with the big one on it.
const WILD: int = 1
## Seconds from the last arm to the oars, alone and with others, and what a change of mind gives.
const ALONE: float = 0.7
const LAST_WORD: float = 4.0
const CHANGED: float = 2.5
## Seconds for those who do not answer, once half of the crew has.
const PATIENCE: float = 20.0

## Per slot at which way, NOBODY for not yet.
var points: PackedInt32Array = PackedInt32Array()
## Seconds left, -1 while nobody hurries.
var left: float = -1.0

var _is_all: bool = false


func _init(players: int) -> void:
	points.resize(players)
	points.fill(NOBODY)


## False when it is no answer.
func point(slot: int, way: int, away: PackedByteArray) -> bool:
	while points.size() < away.size():
		points.append(NOBODY)
	if slot < 0 or slot >= points.size() or away[slot] == 1 or way < 0 or way >= Mixer.WAYS:
		return false
	var is_change: bool = points[slot] != NOBODY and points[slot] != way
	points[slot] = way
	if is_change and _is_all:
		left = maxf(left, CHANGED)
	return true


func forget(slot: int) -> void:
	if slot >= 0 and slot < points.size():
		points[slot] = NOBODY


## Returns true when the crew has to hear of it: the time runs from now on, or stands again.
func step(delta: float, away: PackedByteArray) -> bool:
	var here: int = away.count(0)
	var pointed: int = 0
	for slot: int in mini(points.size(), away.size()):
		pointed += 1 if away[slot] == 0 and points[slot] != NOBODY else 0
	var is_all: bool = here > 0 and pointed >= here
	if is_all and not _is_all:
		_is_all = true
		left = ALONE if here == 1 else LAST_WORD
		return true
	if not is_all and _is_all:
		_is_all = false
		left = PATIENCE
		return true
	if not is_all and pointed * 2 < here or pointed == 0:
		left = -1.0
		return false
	if left < 0.0:
		left = PATIENCE
		return true
	left = maxf(left - delta, 0.0)
	return false


func is_over() -> bool:
	return left == 0.0


## How many arms point at each way.
static func counts(at: PackedInt32Array) -> PackedInt32Array:
	var found: PackedInt32Array = PackedInt32Array()
	for way: int in Mixer.WAYS:
		found.append(at.count(way))
	return found


static func is_tie(at: PackedInt32Array) -> bool:
	var found: PackedInt32Array = counts(at)
	return found[0] == found[1]


## bucket: who wears it, a slot, or somebody without an arm.
static func winner(at: PackedInt32Array, bucket: int) -> int:
	if not is_tie(at):
		var found: PackedInt32Array = counts(at)
		return 0 if found[0] > found[1] else 1
	if bucket >= 0 and bucket < at.size() and at[bucket] != NOBODY:
		return at[bucket]
	return WILD
