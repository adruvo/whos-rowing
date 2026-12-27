extends SceneTree
## Who is where, in numbers (docs/stations.md): rows the legs of every river with crews of bots that
## use the stations, and the same legs with everybody at the oar. Prints how long each is away from
## the oar, the share of each station, and what it brings.
## godot --headless --path . -s res://tools/station_probe.gd -- [runs] [players or 0 for 2 to 4]


class Tally:
	var legs: int = 0
	var ticks: int = 0
	var loaded: int = 0
	var delivered: int = 0
	var coins: int = 0
	var lost: int = 0
	var hull: float = 0.0
	var spent: PackedInt32Array = PackedInt32Array()
	var away: PackedInt32Array = PackedInt32Array()

	func _init() -> void:
		spent.resize(Station.Job.size())
		away.resize(BoatSpec.MAX_SEATS)

	func line(players: int) -> String:
		var parts: PackedStringArray = PackedStringArray()
		for slot: int in players:
			parts.append("%d%%" % roundi(100.0 * float(away[slot]) / maxf(float(ticks), 1.0)))
		var jobs: PackedStringArray = PackedStringArray()
		for job: int in range(1, Station.Job.size()):
			var part: float = 100.0 * float(spent[job]) / maxf(float(ticks), 1.0)
			jobs.append("%s %.1f%%" % [str(Station.Job.keys()[job]).to_lower(), part])
		return (
			(
				"%3d legs, %5.1f s, lost cargo %4.1f%%, hull lost %5.1f, not arrived %d, coins %5.1f"
				% [
					legs,
					float(ticks) / 30.0 / maxf(float(legs), 1.0),
					100.0 * (1.0 - float(delivered) / maxf(float(loaded), 1.0)),
					hull / maxf(float(legs), 1.0),
					lost,
					float(coins) / maxf(float(legs), 1.0)
				]
			)
			+ ", away [%s], %s" % [" ".join(parts), ", ".join(jobs)]
		)


func _init() -> void:
	var words: PackedStringArray = OS.get_cmdline_user_args()
	var runs: int = maxi(words[0].to_int() if words.size() > 0 else 2, 1)
	var only: int = words[1].to_int() if words.size() > 1 else 0
	for players: int in [only] if only > 0 else [2, 3, 4]:
		for works: bool in [true, false]:
			var tally: Tally = Tally.new()
			for river: int in RiverDefs.count():
				for run: int in runs:
					for leg: int in RiverDefs.leg_count(river):
						_row(tally, river, leg, players, 700 + run, works)
			print("%d %s %s" % [players, "stations" if works else "oars    ", tally.line(players)])
	print("PROBE OK")
	quit()


func _row(tally: Tally, river: int, leg: int, players: int, seed_value: int, works: bool) -> void:
	var voyage: VoyageSim = VoyageSim.create(river, players, seed_value)
	voyage.fault.is_on = false
	voyage.leg_index = leg
	voyage.start_leg()
	var pilots: Array[AutoPilot] = []
	var inputs: Array[PlayerInput] = []
	for slot: int in players:
		pilots.append(AutoPilot.new(slot, seed_value, 0.1))
		pilots[slot].places.is_off = not works
		inputs.append(PlayerInput.new())
	var sim: LegSim = voyage.leg
	while voyage.phase == VoyageSim.Phase.LEG:
		for slot: int in players:
			inputs[slot] = pilots[slot].step(sim)
		voyage.step(inputs)
		if sim.phase == LegSim.Phase.RIVER:
			for member: CrewMember in sim.crew.members:
				tally.away[member.slot] += 1 if member.state != CrewMember.State.SEATED else 0
	tally.legs += 1
	tally.ticks += sim.river_ticks
	tally.loaded += voyage.last_result.loaded
	tally.delivered += voyage.last_result.delivered
	tally.coins += voyage.last_result.total()
	tally.lost += 0 if voyage.last_result.is_success() else 1
	tally.hull += sim.hull_lost
	for job: int in sim.stations.spent.size():
		tally.spent[job] += sim.stations.spent[job]
