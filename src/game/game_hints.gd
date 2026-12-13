class_name GameHints
extends RefCounted
## Picks the input hints and the dock banner for the local player's situation. This is
## the whole tutorial: short lines that follow what the player can do right now.

## Water level from which bailing is worth a hint.
const WET: float = 0.15
## The fog line stands where the stumps come from, so it leaves soon. The wisp stays.
const FOG_BANNER_SECONDS: float = 3.5


static func apply(
	hud: Hud, snapshot: LegSnapshot, slot: int, names: PackedStringArray = PackedStringArray()
) -> void:
	if slot >= snapshot.player_state.size():
		return
	var state: int = snapshot.player_state[slot]
	var holding: bool = snapshot.player_held[slot] >= 0
	var docked: bool = snapshot.phase == LegSim.Phase.DOCK
	if docked:
		_dock_banner(hud, snapshot)
	else:
		hud.set_banner(_fog_banner(hud, snapshot, slot, names), FOG_BANNER_SECONDS)
	var wet: bool = snapshot.water > WET and not docked
	var id: String = "%d/%s/%s/%s" % [state, holding, docked, wet]
	if id == hud.hint_id():
		return
	var actions: Array[StringName] = []
	var labels: Array[String] = []
	match state:
		CrewMember.State.SEATED:
			if docked:
				actions = [&"interact"]
				labels = ["HINT_STAND"]
			else:
				actions = [&"action_primary", &"action_secondary", &"interact", &"call_wheel"]
				labels = ["HINT_ROW", "HINT_BACK_PADDLE", "HINT_STAND", "HINT_CALLS"]
		CrewMember.State.STANDING, CrewMember.State.CLIMBING:
			actions = [&"move_up", &"grab", &"interact"]
			labels = ["HINT_WALK", "HINT_DROP" if holding else "HINT_GRAB", "HINT_SIT"]
			if wet and not holding:
				actions.push_front(&"action_primary")
				labels.push_front("HINT_BAIL")
		CrewMember.State.SWIMMING:
			actions = [&"move_up", &"grab"]
			labels = ["HINT_SWIM", "HINT_GRAB"]
	hud.set_hints(id, actions, labels)


## In fog everybody has to know who can see.
static func _fog_banner(
	hud: Hud, snapshot: LegSnapshot, slot: int, names: PackedStringArray
) -> String:
	var seat: int = snapshot.wisp_seat
	if seat < 0 or snapshot.phase != LegSim.Phase.RIVER:
		return ""
	if seat == slot:
		return hud.tr("HINT_FOG_YOU")
	if seat >= snapshot.player_state.size():
		return hud.tr("HINT_FOG_DUCK")
	var who: String = names[seat] if seat < names.size() else ""
	return hud.tr("HINT_FOG_OTHER").format({"name": who})


static func _dock_banner(hud: Hud, snapshot: LegSnapshot) -> void:
	var seconds: int = ceili(float(snapshot.dock_ticks_left) / float(LegSim.TICKS_PER_SECOND))
	if snapshot.cast_off_ticks >= 0:
		hud.set_banner(hud.tr("DOCK_CAST_OFF"))
	elif snapshot.aboard_count() == 0:
		hud.set_banner(hud.tr("DOCK_LOAD").format({"seconds": seconds}))
	else:
		hud.set_banner(hud.tr("DOCK_SIT").format({"seconds": seconds}))
