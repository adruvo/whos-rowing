class_name FixedTick
extends RefCounted
## Turns variable frame time into a whole number of fixed simulation ticks.
##
## Usage in a view: for i in ticker.advance(delta): sim.step(input). Render with alpha().

var tick_seconds: float = 1.0 / 60.0
var max_ticks_per_frame: int = 5
var tick_count: int = 0

var _accumulator: float = 0.0


func _init(ticks_per_second: int = 60, max_ticks: int = 5) -> void:
	tick_seconds = 1.0 / float(maxi(ticks_per_second, 1))
	max_ticks_per_frame = maxi(max_ticks, 1)


## Adds frame time and returns how many ticks to run now.
## Time above max_ticks_per_frame is dropped so a long stall cannot cause a spiral.
func advance(delta: float) -> int:
	_accumulator += maxf(delta, 0.0)
	if _accumulator < 0.0:
		return 0
	var ticks: int = floori(_accumulator / tick_seconds + 0.000001)
	if ticks > max_ticks_per_frame:
		ticks = max_ticks_per_frame
		_accumulator = 0.0
	else:
		_accumulator = maxf(_accumulator - float(ticks) * tick_seconds, 0.0)
	tick_count += ticks
	return ticks


## Starts the next tick now instead of waiting for its time, for an input that should not
## wait. The tick after it comes that much later, so the pace stays the same. Returns
## false when the last tick was already early.
func rush() -> bool:
	if _accumulator < 0.0:
		return false
	_accumulator -= tick_seconds
	tick_count += 1
	return true


## Fraction of the next tick already elapsed, for render interpolation.
func alpha() -> float:
	return clampf(_accumulator / tick_seconds, 0.0, 1.0)


func reset() -> void:
	_accumulator = 0.0
	tick_count = 0
