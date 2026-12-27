class_name CrewMember
extends RefCounted
## One player character. position is in boat axes while aboard or on the dock and in
## world space while swimming.

## AWAY: the player lost the connection. A duck rows until they are back.
enum State { SEATED, STANDING, SWIMMING, CLIMBING, AWAY }

var slot: int = 0
var seat: int = 0
var state: State = State.STANDING
var position: Vector2 = Vector2.ZERO
var slide: Vector2 = Vector2.ZERO
## Direction the character looks at, as an angle in boat axes (0 = toward the bow).
var facing: float = 0.0
## Id of the carried crate, -1 for empty hands.
var held: int = -1
## Ticks left lying on the deck after a knock.
var stun: int = 0
var timer: int = 0
## What the hands do at one of the four places (Station.Job), and for how many ticks.
var job: int = 0
var scoop: int = 0
## Ticks the arms have gone back with a crate, 0 = not throwing (ThrowAim).
var charge: int = 0
## How many times this player fell into the water on this leg.
var swims: int = 0
var last_interact: int = 0
var last_grab: int = 0
var last_honk: int = 0


func facing_vector() -> Vector2:
	return Vector2(sin(facing), cos(facing))


func is_aboard() -> bool:
	return state != State.SWIMMING and state != State.AWAY
