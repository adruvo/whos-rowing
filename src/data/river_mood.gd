class_name RiverMood
extends RefCounted
## How a leg is going, turned into the levels of the music layers (MusicBook.crooked). Reads
## only numbers that a guest also has on screen.


## rowing: the boat is on the river and no panel is open. sync 0..1 is the rhythm meter,
## wild 0..1 how rough the water is (WorldView.wildness).
static func levels(rowing: bool, sync: float, wild: float) -> Dictionary[StringName, float]:
	if not rowing:
		return {&"bed": 0.8, &"tune": 0.45, &"bells": 0.0, &"drums": 0.0, &"rapids": 0.0}
	var rhythm: float = smoothstep(0.1, 0.7, sync)
	var rough: float = smoothstep(0.3, 0.85, wild)
	return {
		&"bed": 1.0,
		&"tune": 1.0 - 0.35 * rough,
		&"bells": smoothstep(0.35, 0.8, sync) * (1.0 - 0.5 * rough),
		&"drums": maxf(0.3 + 0.7 * rhythm, rough),
		&"rapids": rough,
	}
