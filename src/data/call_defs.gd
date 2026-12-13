class_name CallDefs
extends RefCounted
## Quick calls: short things a rower can say without a microphone. The crew sees a bubble
## and hears the caller's own whistle; the rubber ducks obey the first five.

enum Call { LEFT, RIGHT, ROW, STOP, BAIL, LOOK, NICE, OOPS }

const IDS: PackedStringArray = ["left", "right", "row", "stop", "bail", "look", "nice", "oops"]
## Place on the wheel, as a direction on screen (x right, y down).
const PLACES: PackedVector2Array = [
	Vector2(-1.0, 0.0),
	Vector2(1.0, 0.0),
	Vector2(0.0, -1.0),
	Vector2(0.0, 1.0),
	Vector2(-0.7071, 0.7071),
	Vector2(0.7071, -0.7071),
	Vector2(-0.7071, -0.7071),
	Vector2(0.7071, 0.7071),
]
## Notes of the caller's whistle in half tones, so calls can be told apart by ear.
const WHISTLES: Array[StringName] = [
	&"call_left",
	&"call_right",
	&"call_row",
	&"call_stop",
	&"call_bail",
	&"call_look",
	&"call_nice",
	&"call_oops",
]
## A crew member can call this often.
const COOLDOWN_MSEC: int = 450


static func count() -> int:
	return IDS.size()


static func is_valid(call: int) -> bool:
	return call >= 0 and call < IDS.size()


static func name_key(call: int) -> String:
	return "CALL_" + IDS[clampi(call, 0, IDS.size() - 1)].to_upper()


## True for calls that the ducks act on.
static func is_order(call: int) -> bool:
	return call >= Call.LEFT and call <= Call.BAIL


## The call whose place on the wheel is nearest to a direction, -1 inside the dead zone.
static func at_direction(direction: Vector2, dead_zone: float = 0.35) -> int:
	if direction.length() < dead_zone:
		return -1
	var best: int = 0
	var best_dot: float = -2.0
	for call: int in PLACES.size():
		var dot: float = PLACES[call].dot(direction.normalized())
		if dot > best_dot:
			best_dot = dot
			best = call
	return best
