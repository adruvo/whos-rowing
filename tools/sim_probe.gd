extends SceneTree
## Plays seeded voyages with the AutoPilot and prints what happened. A quick look at the
## balance while tuning: godot --headless --path . -s res://tools/sim_probe.gd -- 8 1


func _init() -> void:
	var arguments: PackedStringArray = OS.get_cmdline_user_args()
	var runs: int = arguments[0].to_int() if arguments.size() > 0 else 6
	var players: int = arguments[1].to_int() if arguments.size() > 1 else 1
	var river: int = arguments[2].to_int() if arguments.size() > 2 else 0
	var sloppy: float = arguments[3].to_float() if arguments.size() > 3 else 0.1
	var started: int = Time.get_ticks_msec()
	var ticks: int = 0
	for run: int in runs:
		var voyage: VoyageSim = VoyageSim.new(river, players, 1000 + run)
		var pilots: Array[AutoPilot] = []
		var inputs: Array[PlayerInput] = []
		for slot: int in players:
			pilots.append(AutoPilot.new(slot, run, sloppy))
			inputs.append(PlayerInput.new())
		var line: String = "run %d:" % run
		while voyage.phase != VoyageSim.Phase.ENDED:
			if voyage.phase == VoyageSim.Phase.LEG:
				for slot: int in players:
					inputs[slot] = pilots[slot].step(voyage.leg)
				voyage.step(inputs)
				ticks += 1
				if voyage.phase != VoyageSim.Phase.LEG:
					var result: LegResult = voyage.last_result
					line += (
						" [%d/%d %ds +%d(t%d s%d) hull %d b%d sw%d]"
						% [
							result.delivered,
							result.loaded,
							int(result.seconds),
							result.total(),
							result.time_bonus,
							result.sync_bonus,
							int(voyage.hull),
							voyage.leg.bumps,
							result.swims
						]
					)
			else:
				for id: String in ["hull_plates", "high_rails", "grippy_deck", "repair"]:
					voyage.buy(id)
				for slot: int in players:
					voyage.set_ready(slot)
		print("%s won=%s earned=%d" % [line, voyage.won, voyage.earned])
	var elapsed: int = Time.get_ticks_msec() - started
	print("%d ticks in %d ms (%.1f us per tick)" % [ticks, elapsed, 1000.0 * elapsed / ticks])
	quit(0)
