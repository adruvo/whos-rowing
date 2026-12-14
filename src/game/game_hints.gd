class_name GameHints
extends RefCounted
## Picks the input hints and the dock banner for the local player's situation. This is
## the whole tutorial: short lines that follow what the player can do right now. On the
## first leg of a voyage only what is needed to get down the river.

## Water level from which bailing is worth a hint.
const WET: float = 0.15
## The fog line stands where the stumps come from, so it leaves soon. The wisp stays.
const BANNER_SECONDS: float = 2.6
## The first thing to know on the river, for the first seconds of the first leg.
const LESSON_SECONDS: float = 7.0


## sailed: seconds since the boat left the dock.
static func apply(
	hud: Hud,
	snapshot: LegSnapshot,
	slot: int,
	names: PackedStringArray = PackedStringArray(),
	sailed: float = INF
) -> void:
	if slot >= snapshot.player_state.size():
		return
	var state: int = snapshot.player_state[slot]
	var holding: bool = snapshot.player_held[slot] >= 0
	var docked: bool = snapshot.phase == LegSim.Phase.DOCK
	if docked:
		hud.set_banner(dock_text(hud, snapshot, slot, names))
	elif snapshot.leg == 0 and snapshot.wisp_seat < 0 and sailed < LESSON_SECONDS:
		hud.set_banner(
			hud.tr("HINT_LESSON" if names.size() > 1 else "HINT_LESSON_SOLO"), LESSON_SECONDS
		)
	else:
		hud.set_banner(_fog_banner(hud, snapshot, slot, names), BANNER_SECONDS)
	var wet: bool = snapshot.water > WET and not docked
	var stuck: bool = (
		slot < snapshot.oar_phase.size() and snapshot.oar_phase[slot] == OarSim.Phase.BRACE
	)
	var first: bool = snapshot.leg == 0
	var id: String = "%d/%s/%s/%s/%s/%s" % [state, holding, docked, wet, stuck, first]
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
				actions = [&"action_primary", &"action_secondary"]
				labels = ["HINT_LET_GO" if stuck else "HINT_ROW", "HINT_BACK_PADDLE"]
				if not first or wet:
					actions.append(&"interact")
					labels.append("HINT_STAND_BAIL" if wet else "HINT_STAND")
				if not first:
					actions.append(&"call_wheel")
					labels.append("HINT_CALLS")
		CrewMember.State.STANDING, CrewMember.State.CLIMBING:
			actions = [InputHints.MOVE, &"grab", &"interact"]
			labels = ["HINT_WALK", "HINT_DROP" if holding else "HINT_GRAB", "HINT_SIT"]
			if wet and not holding:
				actions.push_front(&"action_primary")
				labels.push_front("HINT_BAIL")
		CrewMember.State.SWIMMING:
			actions = [InputHints.MOVE, &"grab"]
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


## What this player should do at the dock: load, sit down, or wait for somebody.
static func dock_text(
	hud: Hud, snapshot: LegSnapshot, slot: int, names: PackedStringArray
) -> String:
	if snapshot.cast_off_ticks >= 0:
		return hud.tr("DOCK_CAST_OFF")
	var seconds: int = ceili(float(snapshot.dock_ticks_left) / float(LegSim.TICKS_PER_SECOND))
	var key: String = "DOCK_SIT"
	var who: String = ""
	if snapshot.aboard_count() == 0:
		key = "DOCK_LOAD"
	elif snapshot.player_state[slot] == CrewMember.State.SEATED:
		key = "DOCK_WAIT"
		for other: int in mini(snapshot.player_state.size(), names.size()):
			if snapshot.player_state[other] == CrewMember.State.STANDING:
				who = names[other]
				break
	elif snapshot.crate_zone.count(CrateState.Zone.DOCK) > 0:
		key = "DOCK_MORE"
	return hud.tr(key).format({"seconds": seconds, "name": who})
