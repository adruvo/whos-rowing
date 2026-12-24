class_name SoundCrowd
extends RefCounted
## Keeps four rowers, their ducks and the river from being one noise. Says how much quieter a sound
## has to be because of what was just played: the same sound at the same moment is one sound, a
## loud event is alone for a moment, and small sounds share the room.

## What to do with a sound that would only add noise.
const SKIP: float = -100.0
const SAME_MSEC: int = 60
const SAME_DB: float = -5.0
const LOUD_MSEC: int = 380
const LOUD_DB: float = -7.0
const ROOM_MSEC: int = 300
## So many small sounds in ROOM_MSEC are fine, every further one is so much quieter.
const ROOM: int = 5
const ROOM_DB: float = -2.5
const LOWEST_DB: float = -14.0
## What the crew must hear, and what makes room for it.
const LOUD: Array[StringName] = [
	&"splash_huge",
	&"splash_big",
	&"scream",
	&"hooray",
	&"fanfare",
	&"sad",
	&"honk",
	&"crack",
	&"thunk_big",
	&"shout",
]

## The own stroke: never made quieter, whatever else is going on.
const OWN: Array[StringName] = [&"bite"]

## Sound and time of what was played last, oldest first.
var _sounds: Array[StringName] = []
var _times: PackedInt64Array = PackedInt64Array()
var _loud_until: int = -1


## A sound wants to play now. Returns decibels to add, SKIP to leave it out.
func enter(sound: StringName, now: int) -> float:
	if OWN.has(sound):
		return 0.0
	while not _times.is_empty() and now - _times[0] > ROOM_MSEC:
		_times.remove_at(0)
		_sounds.remove_at(0)
	var same: int = 0
	for index: int in _times.size():
		if _sounds[index] == sound and now - _times[index] <= SAME_MSEC:
			same += 1
	if same > 1:
		return SKIP
	var quieter: float = SAME_DB * float(same)
	if LOUD.has(sound):
		_loud_until = now + LOUD_MSEC
	else:
		quieter += LOUD_DB if now < _loud_until else 0.0
		quieter += ROOM_DB * float(maxi(_times.size() - ROOM, 0))
	_sounds.append(sound)
	_times.append(now)
	return maxf(quieter, LOWEST_DB)
