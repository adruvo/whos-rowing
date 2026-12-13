class_name SimEvent
extends RefCounted
## Something that happened on a tick and that the view turns into sound and juice.
## Events never change the rules; dropping one only loses feedback.

enum Type {
	STROKE,
	SYNC,
	CRAB,
	BUMP,
	CRATE_OVERBOARD,
	CRATE_LOST,
	CRATE_DROP,
	CRATE_CRACK,
	SPLASH,
	CLIMB,
	PULL,
	BONK,
	RESCUE,
	GRAB,
	PLACE,
	SIT,
	STAND,
	FALLS,
	LAND,
	CAST_OFF,
	FINISH,
	SUNK,
	HONK,
	DENY,
	## A duck got its stroke wrong: who is the seat, value the RowBot.Slip.
	SLIP,
}

var type: int = Type.STROKE
## Player slot, seat or crate id, depending on the type. -1 when it has none.
var who: int = -1
var value: float = 0.0
## World position (sim space).
var position: Vector2 = Vector2.ZERO


static func create(
	new_type: int, new_who: int, new_value: float, new_position: Vector2
) -> SimEvent:
	var event: SimEvent = SimEvent.new()
	event.type = new_type
	event.who = new_who
	event.value = new_value
	event.position = new_position
	return event
