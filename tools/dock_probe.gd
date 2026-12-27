extends SceneTree
## How long a crew stands at the dock, in seconds, with crews that carry, hoist, or do both:
## godot --headless --path . -s res://tools/dock_probe.gd


func _init() -> void:
	for players: int in [1, 2, 4]:
		for hoisting: int in [0, players / 2, players]:
			var line: PackedStringArray = PackedStringArray()
			for leg_index: int in 4:
				line.append("%.1f s, %d crates" % _dock(players, hoisting, leg_index))
			print("DOCK %d players, %d hoist: %s" % [players, hoisting, " | ".join(line)])
	quit(0)


func _dock(players: int, hoisting: int, leg_index: int) -> Array[float]:
	var voyage: VoyageSim = VoyageSim.create(0, players, 500)
	voyage.leg_index = leg_index
	voyage.start_leg()
	var pilots: Array[AutoPilot] = []
	var inputs: Array[PlayerInput] = []
	for slot: int in players:
		var pilot: AutoPilot = AutoPilot.new(slot, 500, 0.15)
		pilot.set("hoists", slot < hoisting)
		pilots.append(pilot)
		inputs.append(PlayerInput.new())
	while voyage.leg.phase == LegSim.Phase.DOCK:
		for slot: int in players:
			inputs[slot] = pilots[slot].step(voyage.leg)
		voyage.leg.step(inputs)
	return [float(voyage.leg.tick) / LegSim.TICKS_PER_SECOND, float(voyage.leg.loaded)]
