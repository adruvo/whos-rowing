class_name ForkHint
extends RefCounted
## The one line about an island or a pier: what the picture on the sign means, what the crew has to
## do in this arm, whose crate goes to the next pier. Part of GameHints.

const PIER_AHEAD: float = 32.0
## Reading a sign takes longer than other lines (s).
const SECONDS: float = 9.0


## "" for nothing.
static func line(hud: Hud, river: River, snapshot: LegSnapshot) -> String:
	if river == null or snapshot.phase != LegSim.Phase.RIVER:
		return ""
	var at: Vector2 = snapshot.boat_position
	var here: int = snapshot.player_state.size()
	here -= snapshot.player_state.count(CrewMember.State.AWAY)
	var fork: RiverFork = river.fork_ahead(at.y, RiverFork.READ)
	if fork != null:
		return hud.tr("HINT_FORK").format(
			{
				"left": hud.tr(RiverFork.picture_key(fork.left)),
				"right": hud.tr(RiverFork.picture_key(fork.right))
			}
		)
	fork = river.fork_at(at.y)
	match river.arm_at(at):
		RiverFork.Arm.MILL:
			var is_shut: bool = not ArmSim.is_awake_in(snapshot.arms)
			if at.y > fork.gate_y() + 1.0:
				return ""
			if is_shut:
				return hud.tr("HINT_MILL" if here > 1 else "HINT_MILL_SOLO")
			return hud.tr("HINT_MILL_OPEN")
		RiverFork.Arm.CAVE:
			if ForkView.holder_of(snapshot) < 0 and at.y < fork.end - RiverFork.DARK_TO:
				return hud.tr("HINT_CAVE")
		RiverFork.Arm.CREEK:
			if snapshot.crate_zone.count(CrateState.Zone.MOORED) > 0 and at.y < fork.end - 20.0:
				return hud.tr("HINT_CREEK")
	return _pier_line(hud, river, snapshot)


static func _pier_line(hud: Hud, river: River, snapshot: LegSnapshot) -> String:
	var y: float = snapshot.boat_position.y
	for index: int in river.piers.size():
		var pier: Vector4 = river.piers[index]
		if pier.y < y - 3.0 or pier.y > y + PIER_AHEAD or snapshot.served & (1 << index) != 0:
			continue
		var spot: Vector2 = Vector2(pier.x, pier.y)
		if river.is_forked(pier.y) and river.side_at(spot) != river.side_at(snapshot.boat_position):
			continue
		var mark: int = Mail.mark_of(river, index)
		for id: int in snapshot.crate_zone.size():
			var zone: int = snapshot.crate_zone[id]
			var is_ours: bool = zone == CrateState.Zone.DECK or zone == CrateState.Zone.HELD
			if is_ours and Mail.mark_in(snapshot.marks, id) == mark:
				return hud.tr("HINT_PIER").format({"mark": hud.tr(MarkKit.key_of(mark))})
	return ""
