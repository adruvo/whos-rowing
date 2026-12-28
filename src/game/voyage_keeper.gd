class_name VoyageKeeper
extends RefCounted
## Writes the voyage into the player's save: a resumable copy from every boatyard, and the
## lifetime stats once at the end. In a crew everybody keeps the copy, not only the host, from the
## first leg on, so any of them can take the helm when the captain is gone.

var is_crew: bool = false

## True when the finished voyage earned more than any before.
var is_best: bool = false
## Hats the finished voyage opened.
var new_hats: PackedStringArray = PackedStringArray()
## Logbook entries (AchievementDefs ids) and boats (HullDefs ids) the voyage unlocked.
var new_achievements: PackedStringArray = PackedStringArray()
var new_boats: PackedStringArray = PackedStringArray()
## Paints and pennants this voyage opened, as translation keys.
var new_looks: PackedStringArray = PackedStringArray()
## A daily river: the best score of the day so far, and whether this voyage set it.
var daily_best: int = 0
var is_daily_best: bool = false

## The seals this voyage added to the map (StageDefs.ARRIVED, WISH, FOLLY).
var new_seals: int = 0
## The most stretches of the open river so far.
var open_best: int = 0
## The stage a lost one has opened, NONE for none.
var opened_anyway: int = StageDefs.NONE

var _recorded: bool = false
## The copy written last. In the boatyard the state changes with every click, the copy does not.
var _written: int = 0


func _init(crew: bool = false) -> void:
	is_crew = crew


## A new voyage: the old copy is gone, the stats may be written again.
func begin(fresh: bool) -> void:
	GameSession.gifts = Harbour.bits(SaveProfile.season(Save.data))
	GameSession.met = Season.met(SaveProfile.season(Save.data))
	GameSession.dry = Loose.number(SaveProfile.season(Save.data), Season.DRY)
	_recorded = false
	_written = 0
	if fresh:
		_keep({}, [])


## Call with every new state, too: writes the end of a voyage once, also when the river court still
## sits. A crew that rows again has a new voyage, which counts again; a guest hears of it only here.
func conclude(state: Dictionary) -> void:
	if VoyageState.number(state, "phase") != VoyageSim.Phase.ENDED:
		if _recorded:
			begin(false)
	elif not _recorded:
		new_hats = finish(state)


## Call with every new state. During a leg the copy of the last boatyard stays, so a
## crash or a quit in the middle of a leg costs that leg and not the voyage.
func update(state: Dictionary) -> void:
	if not is_crew and VoyageState.number(state, "phase") == VoyageSim.Phase.LEG:
		# Somebody alone starts a voyage again as fast as this one goes on.
		return
	var saved: Dictionary = VoyageState.dictionary(state, "save")
	var names: Array = Array(VoyageState.strings(state, "names"))
	var copy: int = [saved, names].hash()
	if not saved.is_empty() and copy != _written:
		_written = copy
		_note_open(state)
		SaveProfile.set_moods(Save.data, VoyageState.dictionary(saved, "moods"))
		_keep(saved, names)
		Save.save_game()


## Everybody aboard has been so far down the open river, and has met what was there.
func _note_open(state: Dictionary) -> void:
	var run: Dictionary = VoyageState.dictionary(state, "open")
	if run.is_empty():
		return
	SaveProfile.add_open(
		Save.data,
		VoyageState.number(run, "behind"),
		VoyageState.number(run, "week"),
		OpenRun.pairings_in(run.get("met")),
		VoyageState.number(run, "dry")
	)


## Lifetime stats and hats of a finished voyage. Returns the hats that are new.
func finish(state: Dictionary) -> PackedStringArray:
	var fresh: PackedStringArray = PackedStringArray()
	if _recorded:
		return fresh
	_recorded = true
	var full: bool = Platform.entitlements.is_full_game()
	var stats_before: Dictionary = SaveProfile.stats(Save.data)
	var before: PackedStringArray = HatDefs.unlocked(stats_before, full)
	var boats_before: PackedStringArray = HullDefs.unlocked(stats_before, full)
	var won: bool = VoyageState.flag(state, "won") and not VoyageState.flag(state, "demo")
	var earned: int = VoyageState.number(state, "earned")
	var day: int = VoyageState.number(state, "day") if state.has("day") else -1
	SaveProfile.add_stats(Save.data, VoyageState.dictionary(state, "tally"))
	SaveProfile.add_stats(
		Save.data,
		SaveProfile.voyage_facts(
			VoyageState.number(state, "river"),
			VoyageState.number(state, "boat"),
			VoyageState.number(state, "difficulty"),
			won,
			day >= 0,
			VoyageState.number(state, "players"),
			earned
		)
	)
	if day >= 0:
		is_daily_best = SaveProfile.record_daily(Save.data, day, earned)
		daily_best = SaveProfile.daily_best(Save.data, day)
		# Refused by the platform layer while the game runs as the Steam test app.
		Platform.backend.submit_score(DailyDefs.board(day), earned)
	_note_open(state)
	open_best = Season.open_best(SaveProfile.season(Save.data))
	var stage: int = VoyageState.stage(state)
	var seals: int = VoyageState.number(state, "seals")
	SaveProfile.add_stats(Save.data, SaveProfile.stage_facts(stage, seals))
	new_seals = seals & ~Season.seals(SaveProfile.season(Save.data), stage)
	var before_it: Dictionary = SaveProfile.season(Save.data)
	SaveProfile.add_seals(Save.data, stage, seals)
	if not won:
		SaveProfile.lose_stage(Save.data, stage)
	var after: int = stage + 1
	var is_new: bool = StageDefs.is_stage(stage) and not Season.is_open(before_it, after, full)
	is_new = is_new and Season.is_open(SaveProfile.season(Save.data), after, full)
	opened_anyway = after if is_new and not won else StageDefs.NONE
	is_best = SaveProfile.record_voyage(
		Save.data,
		VoyageState.number(state, "earned"),
		VoyageState.number(state, "delivered"),
		VoyageState.number(state, "swims"),
		VoyageState.number(state, "synced"),
		won,
		VoyageState.number(state, "contracts")
	)
	var stats_after: Dictionary = SaveProfile.stats(Save.data)
	for hat: String in HatDefs.unlocked(stats_after, full):
		if not before.has(hat):
			fresh.append(hat)
	new_boats = PackedStringArray()
	for boat: String in HullDefs.unlocked(stats_after, full):
		if not boats_before.has(boat):
			new_boats.append(boat)
	new_looks = PackedStringArray()
	for item: Dictionary in CosmeticDefs.fresh(stats_before, stats_after, full):
		var kind: CosmeticDefs.Kind = item["kind"]
		var id: String = item["id"]
		if kind != CosmeticDefs.Kind.HAT:
			new_looks.append(CosmeticDefs.name_key(kind, id))
	new_achievements = AchievementDefs.fresh(stats_before, stats_after)
	for id: String in AchievementDefs.unlocked(stats_after):
		Platform.backend.unlock_achievement(AchievementDefs.steam_name(id))
	Platform.backend.store_stats()
	_keep({}, [])
	Save.save_game()
	return fresh


func _keep(saved: Dictionary, names: Array) -> void:
	if is_crew:
		SaveProfile.set_crew_voyage(Save.data, saved, names)
	else:
		SaveProfile.set_voyage(Save.data, saved)
