class_name RhythmMeter
extends RefCounted
## Scores how well the crew rows together. Two strokes on opposite sides that start
## within WINDOW_TICKS of each other are "in sync": both get a power boost, and the share
## of strokes in sync earns style coins at the dock.

const WINDOW_TICKS: int = 5
const NEVER: int = -100000
const METER_GAIN: float = 0.22
const METER_DECAY: float = 0.0035

## 0..1, shown in the HUD.
var meter: float = 0.0
var streak: int = 0
var best_streak: int = 0
## Pairs of strokes in sync.
var synced_total: int = 0
var strokes_total: int = 0

var _last_start: PackedInt32Array = PackedInt32Array()
var _paired: PackedByteArray = PackedByteArray()
var _sides: PackedInt32Array = PackedInt32Array()


func _init(sides: PackedInt32Array = PackedInt32Array()) -> void:
	_sides = sides.duplicate()
	_last_start.resize(sides.size())
	_last_start.fill(NEVER)
	_paired.resize(sides.size())


## Call when a seat starts a stroke. Returns the seat it synced with, or -1.
func stroke_started(seat: int, tick: int) -> int:
	if seat < 0 or seat >= _sides.size():
		return -1
	strokes_total += 1
	_last_start[seat] = tick
	_paired[seat] = 0
	for other: int in _sides.size():
		if other == seat or _sides[other] == _sides[seat] or _paired[other] == 1:
			continue
		if tick - _last_start[other] <= WINDOW_TICKS:
			_paired[seat] = 1
			_paired[other] = 1
			streak += 1
			best_streak = maxi(best_streak, streak)
			synced_total += 1
			meter = minf(meter + METER_GAIN, 1.0)
			return other
	return -1


## Call when a seat's stroke ends. A stroke nobody matched breaks the streak.
func stroke_ended(seat: int) -> void:
	if seat < 0 or seat >= _sides.size():
		return
	if _paired[seat] == 0 and _sides.size() > 1:
		streak = 0
	_paired[seat] = 0


## Share of all strokes that were in sync, 0..1.
func share() -> float:
	return clampf(float(synced_total * 2) / maxf(float(strokes_total), 1.0), 0.0, 1.0)


## A seat was added to the boat in the middle of a leg.
func add_seat(side: int) -> void:
	_sides.append(side)
	_last_start.append(NEVER)
	_paired.append(0)


func step() -> void:
	meter = maxf(meter - METER_DECAY, 0.0)
