class_name PrankHint
extends RefCounted
## What the grab key would do to the friend in front of the own player, for the key hints. Asks the
## same functions as the simulation, so the line under the picture never promises anything else.

const KEYS: Dictionary[int, String] = {
	Pranks.Trick.HAT: "HINT_TAKE_HAT",
	Pranks.Trick.HAT_BACK: "HINT_HAT_BACK",
	Pranks.Trick.HEAD: "HINT_ON_HEAD",
	Pranks.Trick.TOSS: "HINT_THROW",
}


## What a rower can do to whoever sits beside them, "" for nothing.
static func from_bench(snapshot: LegSnapshot, slot: int) -> String:
	if slot >= snapshot.player_hat.size() or snapshot.player_held[slot] >= 0:
		return ""
	var friend: int = Pranks.beside(slot, snapshot.player_position, snapshot.player_state)
	var trick: Pranks.Trick = Pranks.trick_for(
		slot, friend, CrewMember.State.SEATED, false, false, snapshot.player_hat
	)
	return KEYS.get(trick, "")


## usual: the line when the hands reach no friend.
static func key(snapshot: LegSnapshot, slot: int, usual: String) -> String:
	if slot >= snapshot.player_position.size() or slot >= snapshot.player_hat.size():
		return usual
	var is_loaded: bool = snapshot.player_held[slot] >= 0
	var is_docked: bool = snapshot.phase == LegSim.Phase.DOCK
	var crates: PackedVector2Array = PackedVector2Array()
	if not is_loaded:
		for crate: int in snapshot.crate_zone.size():
			var zone: int = snapshot.crate_zone[crate]
			var is_near: bool = zone == CrateState.Zone.DOCK and is_docked
			if zone == CrateState.Zone.DECK or is_near:
				crates.append(snapshot.crate_position[crate])
	var facing: float = snapshot.player_facing[slot]
	var way: Vector2 = Vector2(sin(facing), cos(facing))
	var friend: int = Pranks.aim(slot, way, snapshot.player_position, snapshot.player_state, crates)
	if friend < 0:
		return usual
	var trick: Pranks.Trick = Pranks.trick_for(
		slot,
		friend,
		snapshot.player_state[friend],
		is_loaded,
		snapshot.player_held[friend] >= 0,
		snapshot.player_hat
	)
	if is_docked and trick in [Pranks.Trick.HEAD, Pranks.Trick.TOSS]:
		return usual
	return KEYS.get(trick, usual)
