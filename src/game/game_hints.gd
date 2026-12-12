class_name GameHints
extends RefCounted
## Picks the input hints and the dock banner for the local player's situation. This is
## the whole tutorial: short lines that follow what the player can do right now.


static func apply(hud: Hud, snapshot: LegSnapshot, slot: int) -> void:
	if slot >= snapshot.player_state.size():
		return
	var state: int = snapshot.player_state[slot]
	var holding: bool = snapshot.player_held[slot] >= 0
	var docked: bool = snapshot.phase == LegSim.Phase.DOCK
	if docked:
		_dock_banner(hud, snapshot)
	elif not hud.banner_text().is_empty():
		hud.set_banner("")
	var id: String = "%d/%s/%s" % [state, holding, docked]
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
				actions = [&"action_primary", &"action_secondary", &"interact", &"honk"]
				labels = ["HINT_ROW", "HINT_BACK_PADDLE", "HINT_STAND", "HINT_HONK"]
		CrewMember.State.STANDING, CrewMember.State.CLIMBING:
			actions = [&"move_up", &"grab", &"interact"]
			labels = ["HINT_WALK", "HINT_DROP" if holding else "HINT_GRAB", "HINT_SIT"]
		CrewMember.State.SWIMMING:
			actions = [&"move_up", &"grab"]
			labels = ["HINT_SWIM", "HINT_GRAB"]
	hud.set_hints(id, actions, labels)


static func _dock_banner(hud: Hud, snapshot: LegSnapshot) -> void:
	var seconds: int = ceili(float(snapshot.dock_ticks_left) / float(LegSim.TICKS_PER_SECOND))
	if snapshot.cast_off_ticks >= 0:
		hud.set_banner(hud.tr("DOCK_CAST_OFF"))
	elif snapshot.aboard_count() == 0:
		hud.set_banner(hud.tr("DOCK_LOAD").format({"seconds": seconds}))
	else:
		hud.set_banner(hud.tr("DOCK_SIT").format({"seconds": seconds}))
