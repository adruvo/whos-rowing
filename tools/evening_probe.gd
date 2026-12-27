extends SceneTree
## A scripted captain plays the season for ten hours with a crew of bots and writes down when
## something new happens: a stage, a client, a gift of the harbour, a big one, something to wear.
## The aim of docs/season.md: every 10 minutes in the first three hours, every 30 until hour ten.
## godot --headless --path . -s res://tools/evening_probe.gd -- [players] [hours] [seed] [tries]
## Pilots never go for a folly. tries: a crew that wants a missing seal gets it at that many tries,
## a guess about people and no measure. 0: only what the pilots earn.

## The map, the lobby, the yard and the talk around a voyage (minutes, a guess).
const AROUND: float = 3.0

var _data: Dictionary = SaveMigrations.defaults()
var _clock: float = 0.0
var _tries: int = 0
var _tried: int = 0
## When a new place, client, rule or seal came, and when anything did, the logbook included.
var _news: PackedFloat32Array = PackedFloat32Array([0.0])
var _any: PackedFloat32Array = PackedFloat32Array([0.0])


func _init() -> void:
	var words: PackedStringArray = OS.get_cmdline_user_args()
	var players: int = words[0].to_int() if words.size() > 0 else 4
	var hours: float = words[1].to_float() if words.size() > 1 else 10.0
	var seed_value: int = words[2].to_int() if words.size() > 2 else 1
	_tries = words[3].to_int() if words.size() > 3 else 0
	var round_number: int = 0
	while _clock < hours * 60.0:
		_play(players, seed_value * 1000 + round_number)
		round_number += 1
	_report(180.0)
	_report(hours * 60.0)
	print("EVENING %d voyages, %d seals" % [round_number, Season.total(SaveProfile.season(_data))])
	quit(0)


## The next stage of the map. When all are served: the first one with a seal missing.
func _pick(round_number: int) -> int:
	var saved: Dictionary = SaveProfile.season(_data)
	var next: int = Season.next(saved)
	if next >= 0:
		return next
	# Everybody is served: a step of the high water and a seal that is missing, by turns.
	var tide: int = Loose.number(SaveProfile.stats(_data), "tide")
	if round_number % 2 == 0 and tide < DifficultyDefs.count() - DifficultyDefs.Level.TIDE:
		return StageDefs.NONE
	for step: int in StageDefs.count():
		var stage: int = (step + (round_number / 2 if _tries == 0 else 0)) % StageDefs.count()
		if Season.seals(saved, stage) != 7:
			return stage
	return StageDefs.NONE


func _play(players: int, seed_value: int) -> void:
	var season: Dictionary = SaveProfile.season(_data)
	var stage: int = _pick(seed_value)
	var gifts: int = Harbour.bits(season)
	var kits: PackedStringArray = Harbour.kits(season).slice(-2)
	var voyage: VoyageSim = null
	if StageDefs.is_stage(stage):
		voyage = VoyageSim.on_stage(stage, players, seed_value, 0, 1, kits, gifts)
	else:
		var level: int = (
			DifficultyDefs.open_count(SaveProfile.stats(_data), true, Harbour.has(season, "water"))
			- 1
		)
		voyage = VoyageSim.create(
			seed_value % RiverDefs.count(), players, seed_value, 0, 0, level, -1, true, kits, gifts
		)
	# Nobody here can sit in the court.
	voyage.fault.is_on = false
	var ticks: int = _row(voyage, players, seed_value)
	_clock += AROUND + float(ticks) / float(LegSim.TICKS_PER_SECOND) / 60.0
	_learn(voyage, stage)


func _row(voyage: VoyageSim, players: int, seed_value: int) -> int:
	var pilots: Array[AutoPilot] = []
	var inputs: Array[PlayerInput] = []
	var ticks: int = 0
	for slot: int in players:
		pilots.append(AutoPilot.new(slot, seed_value, 0.12))
		pilots[slot].hoists = slot % 2 == 1
		inputs.append(PlayerInput.new())
	while voyage.phase != VoyageSim.Phase.ENDED:
		if voyage.phase == VoyageSim.Phase.LEG:
			for slot: int in players:
				inputs[slot] = pilots[slot].step(voyage.leg)
			voyage.step(inputs)
			ticks += 1
			continue
		while voyage.phase == VoyageSim.Phase.SHOP and voyage.buy("repair").is_empty():
			pass
		for slot: int in players:
			voyage.set_ready(slot, voyage.phase)
	return ticks


## Writes the voyage into the save as the game does, and what of it nobody had seen before.
func _learn(voyage: VoyageSim, stage: int) -> void:
	var before: Dictionary = SaveProfile.season(_data).duplicate(true)
	var fresh: PackedStringArray = PackedStringArray()
	var known: Dictionary = SaveProfile.stats(_data)
	SaveProfile.add_stats(_data, voyage.tally)
	SaveProfile.add_stats(
		_data,
		SaveProfile.voyage_facts(
			voyage.river_index, 0, voyage.difficulty, voyage.won, false, 4, voyage.earned
		)
	)
	SaveProfile.record_voyage(_data, voyage.earned, voyage.delivered, 0, 0, voyage.won)
	if StageDefs.is_stage(stage):
		var seals: int = voyage.seals | _sought(before, stage)
		SaveProfile.add_seals(_data, stage, seals)
		var new_seals: int = seals & ~Season.seals(before, stage)
		if new_seals & StageDefs.ARRIVED:
			fresh.append("client and gift: " + Harbour.GIFTS[stage])
			if stage + 1 < StageDefs.count():
				fresh.append("stage " + StageDefs.IDS[stage + 1])
		elif new_seals:
			fresh.append("seal")
	elif voyage.won and DifficultyDefs.tide(voyage.difficulty) > 0:
		var step: int = DifficultyDefs.tide(voyage.difficulty)
		if step > Loose.number(known, "tide"):
			fresh.append("high water %d won" % step)
	if not fresh.is_empty():
		_news.append(_clock)
	fresh.append_array(_trophies(known))
	if not fresh.is_empty():
		_any.append(_clock)
	var name: String = StageDefs.IDS[stage] if StageDefs.is_stage(stage) else "long"
	print("EVENING %3d min %s: %s" % [roundi(_clock), name, ", ".join(fresh)])


## The seal a crew went for on purpose.
func _sought(before: Dictionary, stage: int) -> int:
	if _tries == 0 or not Season.has(before, stage, StageDefs.ARRIVED):
		return 0
	_tried += 1
	if _tried % _tries != 0:
		return 0
	return StageDefs.FOLLY if Season.has(before, stage, StageDefs.WISH) else StageDefs.WISH


## Hats, boats, paints, pennants and pages of the logbook that were not there before.
func _trophies(known: Dictionary) -> PackedStringArray:
	var fresh: PackedStringArray = PackedStringArray()
	var stats: Dictionary = SaveProfile.stats(_data)
	for id: String in HatDefs.unlocked(stats, true):
		if not HatDefs.is_unlocked(id, known, true):
			fresh.append("hat " + id)
	for id: String in HullDefs.unlocked(stats, true):
		if not HullDefs.is_unlocked(id, known, true):
			fresh.append("boat " + id)
	for id: String in AchievementDefs.fresh(known, stats):
		fresh.append("page " + id)
	if not CosmeticDefs.fresh(known, stats, true).is_empty():
		fresh.append("paint or pennant")
	return fresh


func _report(until: float) -> void:
	print(
		(
			"EVENING until %d min: longest wait for something new %.0f min, for a new place or rule %.0f"
			% [until, _longest(_any, until), _longest(_news, until)]
		)
	)


func _longest(news: PackedFloat32Array, until: float) -> float:
	var longest: float = 0.0
	var last: float = 0.0
	for at: float in news:
		if at <= until:
			longest = maxf(longest, at - last)
			last = at
	return maxf(longest, minf(until, _clock) - last)
