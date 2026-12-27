class_name CrateState
extends RefCounted
## One cargo crate. position is in boat axes (x right, y forward) on the dock and on the
## deck, and in world space everywhere else.

## AIR: thrown (ThrowSim). MOORED: on a buoy or a chute in an arm, until somebody has it.
## HOLD: below the deck, where the smugglers put it (KitRules).
enum Zone { DOCK, DECK, HELD, WATER, LOST, AIR, MOORED, HOLD }

var id: int = 0
var type: int = 0
var zone: Zone = Zone.DOCK
var position: Vector2 = Vector2.ZERO
## Sliding speed relative to the deck, in boat axes.
var slide: Vector2 = Vector2.ZERO
## 0 stands on the deck, 1 on another crate, 2 on top of that.
var level: int = 0
## 1 = perfect. Fragile crates lose condition when knocked.
var condition: float = 1.0
## Boredom, pressure or cold of a special crate, 0..1 (see CargoLife).
var stress: float = 0.0
## Player slot that carries the crate, -1 when nobody does.
var holder: int = -1
## Somebody leans on it (Station.Job.CARGO): no knock moves it.
var guarded: bool = false
## Where it waited: RiverFork.Arm, 0 for the cargo from the dock.
var arm: int = 0


## Its position is a place in the world, not on the boat or the dock.
static func is_outside(in_zone: int) -> bool:
	return in_zone == Zone.WATER or in_zone == Zone.AIR or in_zone == Zone.MOORED


func is_aboard() -> bool:
	return zone == Zone.DECK or zone == Zone.HELD or zone == Zone.HOLD
