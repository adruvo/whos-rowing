class_name TillerLead
extends RefCounted
## The hand on the tiller, ahead of the captain. It turns the picture of the boat by what the own
## inputs do to it that are not in the picture yet: the turn since the last input the picture knows.
## As those arrive the lead shrinks by exactly what the picture has caught up, so nothing jumps.

const MEMORY: int = 90
## More than this (rad) is never led: somebody else, a rock or the current has a say as well.
const MOST: float = 0.6

## BoatSpec.drag_turn of this boat.
var drag: float = 1.6

var _numbers: PackedInt32Array = PackedInt32Array()
var _angles: PackedFloat32Array = PackedFloat32Array()
var _rate: float = 0.0
var _angle: float = 0.0


func clear() -> void:
	_numbers.clear()
	_angles.clear()
	_rate = 0.0
	_angle = 0.0


## One input tick. helm: -1 to 1, 0 for no hand on it. way: how fast the boat goes through the water
## (m/s), a tiller needs that.
func step(number: int, helm: float, way: float) -> void:
	var bite: float = clampf(way / 2.0, BoatSim.TILLER_SLOW, 1.0)
	_rate += (helm * BoatSim.TILLER_TURN * bite - _rate * drag) * BoatSim.DT
	_angle += _rate * BoatSim.DT
	_numbers.append(number)
	_angles.append(_angle)
	if _numbers.size() > MEMORY:
		_numbers = _numbers.slice(1)
		_angles = _angles.slice(1)


## How far to turn a picture that knows the inputs up to acked. alpha: part of the next tick.
func lead(acked: float, alpha: float = 0.0) -> float:
	if _numbers.is_empty():
		return 0.0
	var place: float = acked - float(_numbers[0])
	var low: int = clampi(floori(place), 0, _numbers.size() - 1)
	var high: int = mini(low + 1, _numbers.size() - 1)
	var known: float = lerpf(_angles[low], _angles[high], clampf(place - float(low), 0.0, 1.0))
	return clampf(_angle + _rate * BoatSim.DT * alpha - known, -MOST, MOST)
