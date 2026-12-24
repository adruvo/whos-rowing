class_name RiverMood
extends RefCounted
## How a leg is going, turned into the levels of the music layers (RiverTune.LAYERS). Reads
## only numbers that a guest also has on screen.

enum Place { RIVER, DOCK, PANEL }

## Who plays the melody on which leg: the first player, the second one. So the same tune is not
## heard the same way twice in a voyage.
const FIRST: PackedFloat32Array = [1.0, 0.0, 0.85, 0.5]
const SECOND: PackedFloat32Array = [0.0, 1.0, 0.6, 0.9]


## rowing: the boat is on the river. panel: the pay slip, the yard or the end is open.
static func place_of(rowing: bool, panel: bool) -> Place:
	if panel:
		return Place.PANEL
	return Place.RIVER if rowing else Place.DOCK


## sync 0..1 is the rhythm meter, wild 0..1 how rough the water is (WorldView.wildness).
static func levels(
	place: Place, leg: int, sync: float, wild: float
) -> Dictionary[StringName, float]:
	if place != Place.RIVER:
		return {
			&"bed": 0.45 if place == Place.DOCK else 0.0,
			&"tune": 0.0,
			&"second": 0.0,
			&"bells": 0.0,
			&"drums": 0.0,
			&"rapids": 0.0,
			&"quiet": 1.0,
		}
	var rhythm: float = smoothstep(0.1, 0.7, sync)
	var rough: float = smoothstep(0.3, 0.85, wild)
	var singing: float = 1.0 - 0.35 * rough
	return {
		&"bed": 1.0,
		&"tune": FIRST[posmod(leg, FIRST.size())] * singing,
		&"second": SECOND[posmod(leg, SECOND.size())] * singing,
		&"bells": smoothstep(0.35, 0.8, sync) * (1.0 - 0.5 * rough),
		&"drums": maxf(0.3 + 0.7 * rhythm, rough),
		&"rapids": rough,
		&"quiet": 0.0,
	}
