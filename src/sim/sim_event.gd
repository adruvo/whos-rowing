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
	## A goat jumped, soda went off, an egg caught cold, a crate was looked after in time.
	CRATE_HOP,
	CRATE_BLAST,
	CRATE_COLD,
	CRATE_CALM,
	## A bucket of water went over the rail: who is the player slot, or the seat of a duck
	## plus DUCK.
	BAIL,
	## A duck calls out what it sees: who is the seat, value the CallDefs.Call.
	QUACK,
	## The wisp of a fog bank landed on a seat, or left with the fog (who = -1).
	WISP,
	## A dropped player's oar was taken over by a duck, or the player is back (value 1).
	RELIEF,
	## Fish gasp in a dry boat, flour got soaked, hens flapped (who is the crate).
	CRATE_GASP,
	CRATE_SOGGY,
	CRATE_FLAP,
	## The parrot shouted a call again: who is the crate, value the CallDefs.Call.
	PARROT,
	## The racing shell rocked over: value -1 or 1 for the side it went down on.
	TIP,
	## The boat touched a floe.
	FLOE,
	## An oar pushed the boat off a bank or a rock: who is the player slot, or the seat of a duck
	## plus DUCK, value the way it goes (-1 or 1).
	SHOVE,
	## A lost duckling follows the boat now: who is its number, value how many follow.
	DUCKLING,
	## A duck threw a crate aboard at the dock: who is the seat, value the crate.
	DUCK_LOAD,
	## The last duckling of the row had enough of the knocks. Who: its number.
	DUCKLING_LOST,
	## Somebody at the oar hoisted a crate aboard at the dock: who is the seat, value the crate.
	HOIST,
	## Something only the whole crew can do was done together: who is the Deeds.Kind, value how many
	## it were on this leg.
	DEED,
	## A stroke in sync against a jam: who is how many so far, value how many it takes.
	HEAVE,
	## A hand on a friend: who had it done to them, value the trick and who did it (Pranks.pack).
	PRANK,
	## Somebody makes trouble or is through with it: who is Trouble.pack_who, value Trouble.pack.
	TROUBLE,
	## A crate was thrown: who is the player slot or ThrowRecord.PIER + the pier, value the crate.
	THROW,
	## A thrown crate came down: who threw it, value ThrowSim.End * DUCK + who has it now.
	CATCH,
	## The boat is in an arm of an island: who is the RiverFork.Arm, value the side.
	ARM,
	## The bow hit the signpost of an island: who is its number.
	SIGNPOST,
	## The miller woke up, value 1 when the crew did it.
	MILLER,
	## The pole at the bow: who is the player slot, value 1 when it stood on something (the position)
	## and pushed the boat, 0 for a poke into nothing.
	POLE,
	## A knock that would have moved a crate, and somebody leaned on it. Who is the crate.
	CRATE_HELD,
	## The bow went through a rock: value is its number in River.rocks.
	ROCK_BREAK,
	## A kit did something (KitRules.Beat in value). Who is a crate or a count.
	KIT,
}

## Added to who when a duck did it.
const DUCK: int = 16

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
