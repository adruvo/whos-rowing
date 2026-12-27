class_name RiverFork
extends RefCounted
## One island of a river and the two arms around it (docs/forks.md). The banks of the river stay
## what they are, the island is what the arms leave of its width. Which arm somebody is in follows
## from where they are, so nothing about it is ever sent.

## New ones go to the end.
enum Arm { NONE, SHORT_CUT, VILLAGE, MILL, CAVE, CREEK }

const IDS: PackedStringArray = ["none", "short_cut", "village", "mill", "cave", "creek"]
## Half of the width (m) and the speed of the water (m/s) of each arm.
const HALF: PackedFloat32Array = [6.0, 5.8, 7.4, 6.2, 5.9, 6.6]
const CURRENT: PackedFloat32Array = [1.5, 4.1, 1.3, 1.6, 1.9, 1.6]
## The water takes on the speed of its arm over so many meters.
const BLEND: float = 12.0
## An island is at least this wide where it begins (m).
const TIP: float = 0.9
## So far (m) before the tip the lane begins to bend into an arm, and after the end it is back.
const LEAD: float = 42.0
const BACK: float = 38.0
## The lane of an arm is back in the middle of the river after so many meters.
const OUT: float = 20.0
## The sign is read from here on (m before the tip).
const READ: float = 58.0
## The bar of sand at the tip.
const TIP_RADIUS: float = 1.5
## The dark part of a cave, from its two ends (m).
const DARK_FROM: float = 16.0
const DARK_TO: float = 12.0
## How far down the arm the gate of the mill, and the pier of the village (share of it).
const GATE_AT: float = 0.58
const PIER_AT: float = 0.5

## The tip of the island and its other end (m down the river).
var start: float = 0.0
var end: float = 0.0
## The arms on the left (-x) and on the right.
var left: Arm = Arm.NONE
var right: Arm = Arm.NONE
## How the lane sways inside an arm: phase of a wave.
var sway: float = 0.0


func arm(side: int) -> Arm:
	return left if side < 0 else right


## The side an arm is on, 0 when this island does not have it.
func side_of(kind: Arm) -> int:
	if left == kind:
		return -1
	return 1 if right == kind else 0


func holds(y: float) -> bool:
	return y >= start and y <= end


## The island between two banks at a place: its left and right edge. x > y for none.
func island(bank_left: float, bank_right: float) -> Vector2:
	return Vector2(bank_left + HALF[left] * 2.0, bank_right - HALF[right] * 2.0)


## The middle of the lane of an arm.
func lane(side: int, bank_left: float, bank_right: float, y: float) -> float:
	var kind: Arm = arm(side)
	var middle: float = bank_left + HALF[kind] if side < 0 else bank_right - HALF[kind]
	if kind == Arm.VILLAGE or kind == Arm.MILL:
		return middle
	return middle + sin(y * TAU / 46.0 + sway) * (HALF[kind] - 4.4)


## The speed of the water in an arm where the river before it has this speed.
func current(side: int, y: float, river_speed: float) -> float:
	var inside: float = minf(y - start, end - y)
	return lerpf(river_speed, CURRENT[arm(side)], smoothstep(0.0, BLEND, inside))


func gate_y() -> float:
	return lerpf(start, end, GATE_AT)


func pier_y() -> float:
	return lerpf(start, end, PIER_AT)


func is_dark(y: float) -> bool:
	return y > start + DARK_FROM and y < end - DARK_TO


static func picture_key(kind: int) -> String:
	return "ARM_" + IDS[clampi(kind, 0, IDS.size() - 1)].to_upper()
