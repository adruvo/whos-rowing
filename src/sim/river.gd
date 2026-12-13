class_name River
extends RefCounted
## One generated river leg: sampled centerline, width and current, plus obstacles.
## Sim space is 2D: x is across the river, y is the distance downstream in meters.

const STEP: float = 2.0
const DOCK_Y: float = 12.0
const FINISH_MARGIN: float = 22.0
const FALL_DROP: float = 5.0

var length: float = 0.0
var river_index: int = 0
var leg_index: int = 0
var center: PackedFloat32Array = PackedFloat32Array()
var half_width: PackedFloat32Array = PackedFloat32Array()
var current: PackedFloat32Array = PackedFloat32Array()
## Offset from the centerline of a lane that is free of rocks. Bots steer along it.
var lane: PackedFloat32Array = PackedFloat32Array()
## RiverDefs.Seg per sample.
var kinds: PackedByteArray = PackedByteArray()
## Rocks as (x, y, radius), sorted by y.
var rocks: PackedVector3Array = PackedVector3Array()
var bridges: PackedFloat32Array = PackedFloat32Array()
var falls: PackedFloat32Array = PackedFloat32Array()
## Fog banks as (start, end), in order. Rocks inside are stumps only the wisp shows.
var fogs: PackedVector2Array = PackedVector2Array()


func finish_y() -> float:
	return length - FINISH_MARGIN


func center_at(y: float) -> float:
	return _sample(center, y)


func half_width_at(y: float) -> float:
	return _sample(half_width, y)


func current_at(y: float) -> float:
	return _sample(current, y)


func lane_x_at(y: float) -> float:
	return _sample(center, y) + _sample(lane, y)


func kind_at(y: float) -> int:
	if kinds.is_empty():
		return RiverDefs.Seg.CALM
	return kinds[clampi(roundi(y / STEP), 0, kinds.size() - 1)]


## Index of the fog bank at y, -1 in clear air.
func fog_at(y: float) -> int:
	for index: int in fogs.size():
		if y >= fogs[index].x and y <= fogs[index].y:
			return index
	return -1


## Unit vector along the river at y.
func tangent_at(y: float) -> Vector2:
	var slope: float = (center_at(y + STEP) - center_at(y - STEP)) / (2.0 * STEP)
	return Vector2(slope, 1.0).normalized()


## Velocity of the water at a point.
func water_velocity(point: Vector2) -> Vector2:
	return tangent_at(point.y) * current_at(point.y)


## Height of the water surface: every waterfall passed lowers it.
func height_at(y: float) -> float:
	var height: float = 0.0
	for fall_y: float in falls:
		if y > fall_y:
			height -= FALL_DROP
	return height


## Index of the first rock with y >= from_y (rocks are sorted by y).
func first_rock_at(from_y: float) -> int:
	var low: int = 0
	var high: int = rocks.size()
	while low < high:
		var middle: int = (low + high) >> 1
		if rocks[middle].y < from_y:
			low = middle + 1
		else:
			high = middle
	return low


func _sample(values: PackedFloat32Array, y: float) -> float:
	var last: int = values.size() - 1
	if last < 0:
		return 0.0
	var position: float = clampf(y / STEP, 0.0, float(last))
	var index: int = mini(int(position), last - 1) if last > 0 else 0
	if last == 0:
		return values[0]
	return lerpf(values[index], values[index + 1], position - float(index))
