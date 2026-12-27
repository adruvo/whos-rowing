extends SceneTree
## Are all pairs of kits worth the same (docs/stations.md)? Rows the same legs with each of the 15
## pairs, further up in both kits from leg to leg like a crew that buys them, and prints what a leg
## earns when the hull is paid for.
## godot --headless --path . -s res://tools/kit_probe.gd -- [runs] [players] [from pair] [to pair]

## Steps of the first and the second kit on each leg of a voyage.
const STEPS: Array[Vector2i] = [Vector2i(1, 1), Vector2i(2, 1), Vector2i(2, 2), Vector2i(3, 3)]
const HULL_PRICE: float = float(ShopCatalog.REPAIR_COST) / ShopCatalog.REPAIR_AMOUNT


func _init() -> void:
	var words: PackedStringArray = OS.get_cmdline_user_args()
	var runs: int = maxi(words[0].to_int() if words.size() > 0 else 1, 1)
	var players: int = clampi(words[1].to_int() if words.size() > 1 else 4, 1, 4)
	var from: int = words[2].to_int() if words.size() > 2 else 0
	var to: int = words[3].to_int() if words.size() > 3 else 14
	var pair: int = -1
	for first: int in KitDefs.count():
		for second: int in range(first + 1, KitDefs.count()):
			pair += 1
			if pair >= from and pair <= to:
				_pair(first, second, runs, players)
	print("PROBE OK")
	quit()


func _pair(first: int, second: int, runs: int, players: int) -> void:
	var worth: float = 0.0
	var seconds: float = 0.0
	var gone: int = 0
	var loaded: int = 0
	var sunk: int = 0
	var sync: int = 0
	var early: int = 0
	var legs: int = 0
	for river: int in RiverDefs.count():
		for run: int in runs:
			for leg: int in RiverDefs.leg_count(river):
				# Every kit is the dearer one half of the time.
				var turned: bool = (river + run) % 2 == 1
				var steps: Vector2i = STEPS[mini(leg, STEPS.size() - 1)]
				var upgrades: Dictionary = {
					KitDefs.IDS[first]: steps.y if turned else steps.x,
					KitDefs.IDS[second]: steps.x if turned else steps.y,
				}
				var voyage: VoyageSim = _row(river, leg, players, 900 + run, upgrades)
				var result: LegResult = voyage.last_result
				legs += 1
				worth += float(result.total()) - voyage.leg.hull_lost * HULL_PRICE
				seconds += result.seconds
				sync += result.sync_bonus
				early += result.time_bonus
				loaded += result.loaded
				gone += result.loaded - result.delivered
				sunk += 0 if result.is_success() else 1
	print(
		(
			"PAIR %-11s %-11s %d legs, worth %6.1f, %5.1f s, sync %.0f, early %.0f, lost %4.1f%%, late %d"
			% [
				KitDefs.IDS[first],
				KitDefs.IDS[second],
				legs,
				worth / float(legs),
				seconds / float(legs),
				float(sync) / float(legs),
				float(early) / float(legs),
				100.0 * float(gone) / maxf(float(loaded), 1.0),
				sunk
			]
		)
	)


func _row(river: int, leg: int, players: int, seed_value: int, upgrades: Dictionary) -> VoyageSim:
	var voyage: VoyageSim = VoyageSim.create(river, players, seed_value)
	voyage.fault.is_on = false
	voyage.leg_index = leg
	voyage.upgrades = upgrades
	voyage.start_leg()
	var pilots: Array[AutoPilot] = []
	var inputs: Array[PlayerInput] = []
	for slot: int in players:
		pilots.append(AutoPilot.new(slot, seed_value, 0.1))
		inputs.append(PlayerInput.new())
	var sim: LegSim = voyage.leg
	while voyage.phase == VoyageSim.Phase.LEG:
		for slot: int in players:
			inputs[slot] = pilots[slot].step(sim)
		voyage.step(inputs)
	return voyage
