class_name SimRng
extends RefCounted
## Deterministic random source for simulation code.
##
## Sim code must take a SimRng and never call the global randi() / randf(), so a run can be
## replayed from its seed (daily runs, tests, bug reports).

var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _seed: int = 0


func _init(seed_value: int = 0) -> void:
	reseed(seed_value)


## Stable seed from text, for example a daily run id or a seed the player typed.
static func seed_from_string(text: String) -> int:
	return text.hash()


## Same seed for every player on the same calendar day (UTC date passed by the caller).
static func daily_seed(year: int, month: int, day: int) -> int:
	return seed_from_string("daily-%04d-%02d-%02d" % [year, month, day])


func reseed(seed_value: int) -> void:
	_seed = seed_value
	_rng.seed = seed_value


func get_seed() -> int:
	return _seed


## Internal state, save it to continue the exact sequence later.
func get_state() -> int:
	return _rng.state


func set_state(state: int) -> void:
	_rng.state = state


func next_int() -> int:
	return _rng.randi()


## Inclusive range.
func range_int(from: int, to: int) -> int:
	return _rng.randi_range(from, to)


## Value in [0, 1).
func next_float() -> float:
	return _rng.randf()


func range_float(from: float, to: float) -> float:
	return _rng.randf_range(from, to)


func chance(probability: float) -> bool:
	return _rng.randf() < probability


## Random index into a collection of the given size, -1 when it is empty.
func pick_index(size: int) -> int:
	if size <= 0:
		return -1
	return _rng.randi_range(0, size - 1)


## Index chosen by weight, -1 when there is no positive weight.
func weighted_index(weights: PackedFloat32Array) -> int:
	var total: float = 0.0
	for weight: float in weights:
		total += maxf(weight, 0.0)
	if total <= 0.0:
		return -1
	var roll: float = _rng.randf() * total
	var last_positive: int = -1
	for index: int in weights.size():
		var weight: float = maxf(weights[index], 0.0)
		if weight <= 0.0:
			continue
		last_positive = index
		if roll < weight:
			return index
		roll -= weight
	return last_positive


## In place Fisher-Yates shuffle that only uses this generator.
func shuffle(items: Array) -> void:
	for index: int in range(items.size() - 1, 0, -1):
		var other: int = _rng.randi_range(0, index)
		var held: Variant = items[index]
		items[index] = items[other]
		items[other] = held
