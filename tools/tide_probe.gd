extends SceneTree
## How far bots get on each step of the high water (DifficultyDefs), to see that all of them can be
## won. The crew repairs what it can pay for and buys nothing else.
## godot --headless --path . -s res://tools/tide_probe.gd -- [players] [voyages per river] [step]
## step: only this one of the seven


func _init() -> void:
	var words: PackedStringArray = OS.get_cmdline_user_args()
	var players: int = words[0].to_int() if words.size() > 0 else 4
	var runs: int = words[1].to_int() if words.size() > 1 else 1
	var levels: PackedInt32Array = [DifficultyDefs.Level.NORMAL, DifficultyDefs.Level.WILD]
	for level: int in range(DifficultyDefs.Level.TIDE, DifficultyDefs.count()):
		levels.append(level)
	if words.size() > 2:
		levels = [DifficultyDefs.Level.TIDE + words[2].to_int() - 1]
	for level: int in levels:
		var won: int = 0
		var all: int = 0
		var legs: int = 0
		var crates: Vector2i = Vector2i.ZERO
		for river: int in RiverDefs.count():
			for run: int in runs:
				var voyage: VoyageSim = _voyage(river, players, level, 900 + run)
				all += 1
				won += 1 if voyage.won else 0
				legs += voyage.leg_index + 1
				crates += Vector2i(voyage.delivered, voyage.loaded)
		var text: String = "TIDE %s, %d players: won %d of %d, %.1f legs, %d of %d crates"
		var name: String = DifficultyDefs.IDS[level]
		var far: float = float(legs) / float(all)
		print(text % [name, players, won, all, far, crates.x, crates.y])
	quit(0)


func _voyage(river: int, players: int, level: int, seed_value: int) -> VoyageSim:
	var voyage: VoyageSim = VoyageSim.create(river, players, seed_value, 0, 0, level)
	voyage.fault.is_on = false
	var pilots: Array[AutoPilot] = []
	var inputs: Array[PlayerInput] = []
	for slot: int in players:
		pilots.append(AutoPilot.new(slot, seed_value, 0.12))
		pilots[slot].hoists = slot % 2 == 1
		inputs.append(PlayerInput.new())
	while voyage.phase != VoyageSim.Phase.ENDED:
		if voyage.phase == VoyageSim.Phase.LEG:
			for slot: int in players:
				inputs[slot] = pilots[slot].step(voyage.leg)
			voyage.step(inputs)
			continue
		while voyage.phase == VoyageSim.Phase.SHOP and voyage.buy("repair").is_empty():
			pass
		for slot: int in players:
			voyage.set_ready(slot, voyage.phase)
	return voyage
