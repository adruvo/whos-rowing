class_name Bilge
extends RefCounted
## Water inside the boat. Hard hits, waterfalls and melting ice let it in, somebody with
## a bucket throws it out. A wet boat is heavy and slippery, a full one goes under.

const PER_DAMAGE: float = 0.011
const PER_LANDING: float = 0.085
## Kilograms of a full boat.
const FULL_MASS: float = 260.0
const FULL_GRIP: float = 0.55
## One bucket, and how many ticks it takes a person and a duck.
const BUCKET: float = 0.075
const SCOOP_TICKS: int = 15
const DUCK_SCOOP_TICKS: int = 24
## A little runs out by itself.
const SEEP: float = 0.0012
## Hull points per second that a full boat loses.
const DROWN: float = 2.4

## 0 = dry, 1 = full to the rail.
var level: float = 0.0


func add(amount: float) -> void:
	level = clampf(level + amount, 0.0, 1.0)


## Throws one bucket of water out. Returns false when there is nothing left to scoop.
func scoop() -> bool:
	if level <= 0.0:
		return false
	level = maxf(level - BUCKET, 0.0)
	return true


func step() -> void:
	level = maxf(level - SEEP * BoatSim.DT, 0.0)


func mass() -> float:
	return level * FULL_MASS


## Multiplier of the deck's friction.
func grip() -> float:
	return lerpf(1.0, FULL_GRIP, level)


## Hull points lost on this tick.
func damage() -> float:
	return DROWN * BoatSim.DT if level >= 0.995 else 0.0
