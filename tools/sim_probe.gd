extends SceneTree
## Plays seeded voyages and prints how coordinated, normal and chaotic crews do. For
## tuning: godot --headless --path . -s res://tools/sim_probe.gd --
## [voyages] [river] [sloppy] [players] [talk|silent] [style]


func _init() -> void:
	var arguments: PackedStringArray = OS.get_cmdline_user_args()
	var runs: int = arguments[0].to_int() if arguments.size() > 0 else 6
	var river: int = arguments[1].to_int() if arguments.size() > 1 else 0
	var sloppy: float = arguments[2].to_float() if arguments.size() > 2 else 0.1
	var crews: Array = [1, 2, 3, 4]
	if arguments.size() > 3:
		crews = [arguments[3].to_int()]
	for players: int in crews:
		for style: int in AutoPilot.Style.values():
			if arguments.size() > 5 and AutoPilot.Style.keys()[style] != arguments[5]:
				continue
			var trial: CrewTrial = CrewTrial.new()
			trial.talks = arguments.size() < 5 or arguments[4] != "silent"
			for run: int in runs:
				trial.play(river, players, 1000 + run, style as AutoPilot.Style, sloppy)
			var label: String = AutoPilot.Style.keys()[style]
			print("%d players %-9s %s" % [players, label, trial.report()])
	quit(0)
