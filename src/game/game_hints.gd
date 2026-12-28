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

## Floe doors and whirlpools get a line on the first two legs of a voyage, while the boat is
## at one: the river shows the rule, the line says what the crew does about it.
const HAZARD_LEGS: int = 2
const FLOE_AHEAD: float = 20.0

## What only the whole crew can do gets its line from so far off (m), until it is over.
const DEED_AHEAD: float = 24.0
const DEED_SECONDS: float = 14.0

## Lost ducklings get a line until the first one swims along, from so far off (m).
const DUCKLING_AHEAD: float = 24.0

## The first duckling that came along has explained itself.
static var _met_duckling: bool = false


## sailed: seconds since the boat left the dock. river: the leg, for its floes and whirls.
## panel: a panel is open, its buttons are all that counts, so no line and no keys.
static func apply(
	hud: Hud,
	snapshot: LegSnapshot,
	slot: int,
	names: PackedStringArray = PackedStringArray(),
	sailed: float = INF,
	river: River = null,
	panel: bool = false
) -> void:
	if panel:
		hud.set_banner("")
		hud.set_hints("panel", [], [])
		return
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
		var line: String = _fog_banner(hud, snapshot, slot, names)
		var hazard: String = hazard_key(river, snapshot)
		var deed: String = deed_line(hud, river, snapshot)
		var fork: String = ForkHint.line(hud, river, snapshot) if deed.is_empty() else ""
		var alarm: String = StationHints.alarm(hud, snapshot)
		var lesson: String = StationHints.lesson(hud, river, snapshot, slot)
		deed = deed if alarm.is_empty() else alarm
		if not deed.is_empty():
			hud.set_banner(deed, DEED_SECONDS)
			line = deed
		elif not fork.is_empty():
			hud.set_banner(fork, ForkHint.SECONDS)
			line = fork
		elif snapshot.leaning:
			line = hud.tr("HINT_SHOVE")
		elif line.is_empty() and not hazard.is_empty():
			line = hud.tr(hazard)
		var is_lesson: bool = line.is_empty() and not lesson.is_empty()
		if deed.is_empty() and fork.is_empty():
			line = lesson if is_lesson else line
			hud.set_banner(line, StationHints.LESSON_SECONDS if is_lesson else BANNER_SECONDS)
	var wet: bool = snapshot.water > WET and not docked
	var stuck: bool = (
		slot < snapshot.oar_phase.size() and snapshot.oar_phase[slot] == OarSim.Phase.BRACE
	)
	var first: bool = snapshot.leg == 0
	var seated: bool = state == CrewMember.State.SEATED and slot < snapshot.oar_phase.size()
	hud.rest_hints(snapshot.leg, docked, seated and snapshot.oar_phase[slot] == OarSim.Phase.READY)
	var grab: String = "HINT_DROP" if holding else "HINT_GRAB"
	if state == CrewMember.State.STANDING:
		grab = PrankHint.key(snapshot, slot, grab)
	elif seated and not docked:
		grab = PrankHint.from_bench(snapshot, slot)
	var place: Station.Job = StationHints.place(snapshot, slot)
	var double: bool = DoubleOar.is_shown(snapshot, slot)
	var id: String = (
		"%d/%s/%s/%s/%s/%s/%d/%s" % [state, grab, docked, wet, stuck, first, place, double]
	)
	if id == hud.hint_id():
		return
	var actions: Array[StringName] = []
	var labels: Array[String] = []
	match state:
		CrewMember.State.SEATED:
			if docked:
				actions = [&"action_primary", &"interact"]
				labels = ["HINT_HOIST", "HINT_STAND"]
			else:
				actions = [&"action_primary", &"action_secondary"]
				labels = ["HINT_LET_GO" if stuck else row_key(), "HINT_BACK_PADDLE"]
				if double:
					actions.append(InputHints.SIDEWAYS)
					labels.append("HINT_EASE")
				if not first or wet:
					actions.append(&"interact")
					labels.append("HINT_STAND_BAIL" if wet else "HINT_STAND")
				if not first and grab != "":
					actions.append(&"grab")
					labels.append(grab)
				if not first:
					actions.append(&"call_wheel")
					labels.append("HINT_CALLS")
		CrewMember.State.STANDING, CrewMember.State.CLIMBING:
			actions = [InputHints.MOVE, &"grab", &"interact"]
			labels = ["HINT_WALK", grab, "HINT_SIT"]
			if place != Station.Job.NONE:
				actions.push_front(&"action_primary")
				labels.push_front(StationHints.KEYS[place])
			elif wet and not holding:
				actions.push_front(&"action_primary")
				labels.push_front("HINT_BAIL")
			elif holding and not docked:
				actions.push_front(&"action_primary")
				labels.push_front("HINT_AIM")
		CrewMember.State.SWIMMING:
			actions = [InputHints.MOVE, &"grab"]
			labels = ["HINT_SWIM", "HINT_GRAB"]
	hud.set_hints(id, actions, labels)


## What the whole crew has to do right now (Deeds), "" for nothing.
static func deed_line(hud: Hud, river: River, snapshot: LegSnapshot) -> String:
	if river == null or snapshot.phase != LegSim.Phase.RIVER:
		return ""
	var here: int = snapshot.player_state.size()
	here -= snapshot.player_state.count(CrewMember.State.AWAY)
	if DeedSim.is_hanging(snapshot.deeds):
		return hud.tr("HINT_BRINK" if here > 1 else "HINT_BRINK_SOLO")
	var y: float = snapshot.boat_position.y
	var next: int = DeedSim.next_of(river, snapshot.deeds, y)
	if next >= 0 and river.deeds[next].z - y < DEED_AHEAD:
		if Deeds.kind_of(river.deeds[next]) == Deeds.Kind.JAM:
			var is_first: bool = river.river_index + river.leg_index == 0
			var need: int = DeedSim.heaves(snapshot.oar_phase.size(), here == 1, is_first)
			var left: int = need - DeedSim.progress_of(snapshot.deeds)
			var key: String = "HINT_JAM" if here > 1 else "HINT_JAM_SOLO"
			return hud.tr(key).format({"count": maxi(left, 1)})
	return ""


## The line for a floe door ahead, a whirlpool around the boat or a lost duckling, "" for none.
static func hazard_key(river: River, snapshot: LegSnapshot) -> String:
	if river == null or snapshot.phase != LegSim.Phase.RIVER or snapshot.leg >= HAZARD_LEGS:
		return ""
	if river.whirl_at(snapshot.boat_position) >= 0:
		return "HINT_WHIRL"
	var bow: float = snapshot.boat_position.y + BoatSpec.HALF_LENGTH
	var gate: int = river.next_floe_gate(bow)
	if gate < river.floe_gates.size() and river.floe_gates[gate].x - bow < FLOE_AHEAD:
		var here: int = snapshot.player_state.size()
		here -= snapshot.player_state.count(CrewMember.State.AWAY)
		return "HINT_FLOE_ALONE" if here == 1 else "HINT_FLOE"
	_met_duckling = _met_duckling or snapshot.ducklings != 0
	if snapshot.leg == 0 and not _met_duckling:
		var spot: Vector2 = Ducklings.ahead(river, bow, snapshot.ducklings, DUCKLING_AHEAD)
		if spot != Vector2.INF:
			return "HINT_DUCKLING"
	return ""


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
	var waits: bool = snapshot.crate_zone.count(CrateState.Zone.DOCK) > 0
	var seated: bool = snapshot.player_state[slot] == CrewMember.State.SEATED
	if seated and waits and snapshot.aboard_count() < DockHand.enough(hud.contract):
		key = "DOCK_HOIST"
	elif snapshot.aboard_count() == 0:
		key = "DOCK_LOAD"
	elif seated:
		key = "DOCK_WAIT"
		for other: int in mini(snapshot.player_state.size(), names.size()):
			if snapshot.player_state[other] == CrewMember.State.STANDING:
				who = names[other]
				break
	elif waits:
		key = "DOCK_MORE"
	return hud.tr(key).format({"seconds": seconds, "name": who})


static func row_key() -> String:
	return "HINT_ROW_HOLD" if Settings.data.hold_to_row else "HINT_ROW"
