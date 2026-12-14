class_name VoyageKeeper
extends RefCounted
## Writes the voyage into the player's save: a resumable copy from every boatyard, and the
## lifetime stats once at the end. In a crew everybody keeps the copy, not only the host,
## so any of them can host it again.

var is_crew: bool = false

## True when the finished voyage earned more than any before.
var is_best: bool = false

var _recorded: bool = false


func _init(crew: bool = false) -> void:
	is_crew = crew


## A new voyage: the old copy is gone, the stats may be written again.
func begin(fresh: bool) -> void:
	_recorded = false
	if fresh:
		_keep({}, [])


## Call with every new state. During a leg the copy of the last boatyard stays, so a
## crash or a quit in the middle of a leg costs that leg and not the voyage.
func update(state: Dictionary) -> void:
	var saved: Dictionary = VoyageState.dictionary(state, "save")
	if not saved.is_empty():
		_keep(saved, Array(VoyageState.strings(state, "names")))
		Save.save_game()


## Lifetime stats and hats of a finished voyage. Returns the hats that are new.
func finish(state: Dictionary) -> PackedStringArray:
	var fresh: PackedStringArray = PackedStringArray()
	if _recorded:
		return fresh
	_recorded = true
	var full: bool = Platform.entitlements.is_full_game()
	var before: PackedStringArray = HatDefs.unlocked(SaveProfile.stats(Save.data), full)
	var won: bool = VoyageState.flag(state, "won") and not VoyageState.flag(state, "demo")
	is_best = SaveProfile.record_voyage(
		Save.data,
		VoyageState.number(state, "earned"),
		VoyageState.number(state, "delivered"),
		VoyageState.number(state, "swims"),
		VoyageState.number(state, "synced"),
		won,
		VoyageState.number(state, "contracts")
	)
	for hat: String in HatDefs.unlocked(SaveProfile.stats(Save.data), full):
		if not before.has(hat):
			fresh.append(hat)
	_keep({}, [])
	Save.save_game()
	return fresh


func _keep(saved: Dictionary, names: Array) -> void:
	if is_crew:
		SaveProfile.set_crew_voyage(Save.data, saved, names)
	else:
		SaveProfile.set_voyage(Save.data, saved)
