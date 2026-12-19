extends SceneTree
## Cargo and hull per leg of one river on one difficulty, so a last leg can be compared with
## the legs before it. Every leg is rowed many times on its own, from a fresh boat at the dock
## (as the late tour does), and the whole voyage is rowed as well. For tuning:
## godot --headless --path . -s res://tools/leg_probe.gd -- [runs] [river id] [level] [profile]
## level: gentle | normal | wild. profile: careful (a steady rower) | clumsy (rows out of time,
## steers late).

const SHOPPING: Array[String] = ["high_rails", "repair", "hull_plates", "grippy_deck"]


func _init() -> void:
	var arguments: PackedStringArray = OS.get_cmdline_user_args()
	var runs: int = arguments[0].to_int() if arguments.size() > 0 else 12
	var river: int = RiverDefs.index_of(arguments[1]) if arguments.size() > 1 else 4
	var level: int = DifficultyDefs.index_of(arguments[2]) if arguments.size() > 2 else 2
	var clumsy: bool = arguments.size() > 3 and arguments[3] == "clumsy"
	print(
		(
			"%s on %s, %s, %d runs"
			% [
				RiverDefs.IDS[river],
				DifficultyDefs.IDS[level],
				"clumsy" if clumsy else "careful",
				runs
			]
		)
	)
	for leg: int in RiverDefs.leg_count(river):
		var sums: Dictionary = {"loaded": 0, "delivered": 0, "hull": 0.0, "sunk": 0, "late": 0}
		for run: int in runs:
			_add(sums, _one_leg(river, leg, level, clumsy, 4000 + run * 17))
		print("leg %d alone: %s" % [leg + 1, _line(sums, runs)])
	var whole: Array[Dictionary] = []
	var won: int = 0
	for run: int in runs:
		var played: Dictionary = _voyage(river, level, clumsy, 6000 + run * 13, whole)
		won += 1 if played.get("won", false) == true else 0
	for leg: int in RiverDefs.leg_count(river):
		var sums: Dictionary = {"loaded": 0, "delivered": 0, "hull": 0.0, "sunk": 0, "late": 0}
		var count: int = 0
		for row: Dictionary in whole:
			if row["leg"] == leg:
				_add(sums, row)
				count += 1
		print("leg %d in a voyage (%d rowed): %s" % [leg + 1, count, _line(sums, count)])
	print("voyages won %d/%d" % [won, runs])
	quit(0)


func _pilot(seed_value: int, clumsy: bool) -> AutoPilot:
	var pilot: AutoPilot = AutoPilot.new(0, seed_value, 0.3 if clumsy else 0.08)
	if clumsy:
		pilot.style = AutoPilot.Style.CHAOS
	return pilot


func _one_leg(river: int, leg: int, level: int, clumsy: bool, seed_value: int) -> Dictionary:
	var voyage: VoyageSim = VoyageSim.create(river, 1, seed_value, 0, 0, level)
	if leg > 0:
		voyage.leg_index = leg
		voyage.start_leg()
	var pilot: AutoPilot = _pilot(seed_value, clumsy)
	var inputs: Array[PlayerInput] = [PlayerInput.new()]
	var guard: int = 0
	while voyage.phase == VoyageSim.Phase.LEG and guard < 200000:
		guard += 1
		inputs[0] = pilot.step(voyage.leg)
		voyage.step(inputs)
	return _row(voyage, leg)


func _voyage(
	river: int, level: int, clumsy: bool, seed_value: int, rows: Array[Dictionary]
) -> Dictionary:
	var voyage: VoyageSim = VoyageSim.create(river, 1, seed_value, 0, 0, level)
	var pilot: AutoPilot = _pilot(seed_value, clumsy)
	var inputs: Array[PlayerInput] = [PlayerInput.new()]
	var guard: int = 0
	while voyage.phase != VoyageSim.Phase.ENDED and guard < 800000:
		guard += 1
		if voyage.phase != VoyageSim.Phase.LEG:
			for id: String in SHOPPING:
				voyage.buy(id)
			if voyage.phase == VoyageSim.Phase.SHOP and voyage.contract.is_empty():
				if not voyage.offers.is_empty():
					voyage.choose_contract(voyage.offers[0])
			voyage.set_ready(0)
			continue
		var leg: int = voyage.leg_index
		inputs[0] = pilot.step(voyage.leg)
		voyage.step(inputs)
		if voyage.phase != VoyageSim.Phase.LEG:
			rows.append(_row(voyage, leg))
	return {"won": voyage.won}


func _row(voyage: VoyageSim, leg: int) -> Dictionary:
	var result: LegResult = voyage.last_result
	return {
		"leg": leg,
		"loaded": result.loaded,
		"delivered": result.delivered,
		"hull": voyage.hull_now() / maxf(voyage.hull_max(), 1.0),
		"sunk": 1 if result.outcome == LegResult.Outcome.SUNK else 0,
		"late": 1 if result.outcome == LegResult.Outcome.LATE else 0,
	}


func _add(sums: Dictionary, row: Dictionary) -> void:
	for key: String in ["loaded", "delivered", "sunk", "late"]:
		var now: int = sums[key]
		var more: int = row[key]
		sums[key] = now + more
	var hull: float = sums["hull"]
	var left: float = row["hull"]
	sums["hull"] = hull + left


func _line(sums: Dictionary, count: int) -> String:
	var runs: float = maxf(float(count), 1.0)
	var loaded: int = sums["loaded"]
	var delivered: int = sums["delivered"]
	var hull: float = sums["hull"]
	return (
		"crates %.1f of %.1f (%d%%), hull left %d%%, sunk %d, late %d"
		% [
			float(delivered) / runs,
			float(loaded) / runs,
			roundi(100.0 * float(delivered) / maxf(float(loaded), 1.0)),
			roundi(100.0 * hull / runs),
			sums["sunk"],
			sums["late"],
		]
	)
