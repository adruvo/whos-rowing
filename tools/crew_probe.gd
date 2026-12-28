extends SceneTree
## What does a pair miss that a crew of four has? Rows whole voyages with bots that know the boat
## and says what happened to them (tools/leg_tally.gd), without a screen.
## godot --headless --path . -s res://tools/crew_probe.gd -- [voyages per river] [players: 2,4]

const LegTally: GDScript = preload("res://tools/leg_tally.gd")
const SHOPPING: Array[String] = ["repair", "tinker", "fisher"]


func _init() -> void:
	var words: PackedStringArray = OS.get_cmdline_user_args()
	var runs: int = words[0].to_int() if words.size() > 0 else 2
	var crews: PackedStringArray = (words[1] if words.size() > 1 else "2,4").split(",")
	for players: String in crews:
		var tally: LegTally = LegTally.new()
		var won: int = 0
		for river: int in RiverDefs.count():
			for run: int in runs:
				won += 1 if _voyage(river, players.to_int(), 300 + run, tally) else 0
		tally.tell("%s bots, %d of %d won" % [players, won, runs * RiverDefs.count()])
	quit(0)


func _voyage(river: int, players: int, seed_value: int, tally: LegTally) -> bool:
	var voyage: VoyageSim = VoyageSim.create(river, players, seed_value)
	voyage.fault.is_on = false
	var pilots: Array[AutoPilot] = []
	var inputs: Array[PlayerInput] = []
	for slot: int in players:
		pilots.append(AutoPilot.new(slot, seed_value, 0.1))
	inputs.resize(players)
	while voyage.phase != VoyageSim.Phase.ENDED:
		if voyage.phase == VoyageSim.Phase.LEG:
			var leg: LegSim = voyage.leg
			for slot: int in players:
				inputs[slot] = pilots[slot].step(leg)
			voyage.step(inputs)
			tally.read(leg)
			if voyage.phase != VoyageSim.Phase.LEG:
				tally.finish(voyage.last_result)
			continue
		if voyage.phase == VoyageSim.Phase.SHOP:
			for item: String in SHOPPING:
				while voyage.buy(item) == "":
					pass
		for slot: int in players:
			voyage.set_ready(slot)
	return voyage.won
