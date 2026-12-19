class_name VoyageChoice
extends VBoxContainer
## How the next voyage is rowed: river (or today's daily river), boat and difficulty, with a
## line that says what the choice changes. Used by the solo screen and the crew screen, so
## both offer the same and remember the last pick.

signal changed

var _rivers: PackedInt32Array = PackedInt32Array()
var _boats: PackedStringArray = PackedStringArray()
var _river: OptionCycle
var _boat: OptionCycle
var _level: OptionCycle
var _boat_row: Control
var _level_row: Control
var _paints: PackedStringArray = PackedStringArray()
var _pennants: PackedStringArray = PackedStringArray()
var _paint: OptionCycle
var _pennant: OptionCycle
var _info: Label
var _today: int = -1


## river: the river picked so far. today: DailyDefs.day_of the current date, -1 to leave the
## daily river out of the list.
func setup(river: int, today: int) -> void:
	name = "VoyageChoice"
	add_theme_constant_override("separation", 8)
	_today = today
	var full: bool = Platform.entitlements.is_full_game()
	var stats: Dictionary = SaveProfile.stats(Save.data)
	_rivers = RiverDefs.unlocked(Loose.number(stats, "voyages_won"), full)
	var river_names: PackedStringArray = PackedStringArray()
	for index: int in _rivers:
		river_names.append(RiverDefs.name_key(index))
	if today >= 0:
		var daily: String = tr(RiverDefs.name_key(DailyDefs.river_of(today, full)))
		river_names.append("%s: %s" % [tr("MENU_DAILY"), daily])
	_river = _option("MENU_RIVER", river_names, maxi(_rivers.find(river), 0))
	_river.name = "River"
	_boats = HullDefs.unlocked(stats, full)
	var boat_names: PackedStringArray = PackedStringArray()
	for id: String in _boats:
		boat_names.append(HullDefs.name_key(id))
	_boat = _option("MENU_BOAT", boat_names, maxi(_boats.find(SaveProfile.boat(Save.data)), 0))
	_boat.name = "Boat"
	_boat_row = _boat.get_parent()
	var level_names: PackedStringArray = PackedStringArray()
	for level: int in DifficultyDefs.count():
		level_names.append(DifficultyDefs.name_key(level))
	_level = _option("MENU_LEVEL", level_names, SaveProfile.difficulty(Save.data))
	_level.name = "Difficulty"
	_level_row = _level.get_parent()
	# What the boat looks like: only offered once there is more than one to pick.
	_paints = CosmeticDefs.unlocked(CosmeticDefs.Kind.PAINT, stats, full)
	_paint = _look_option(
		"MENU_PAINT", CosmeticDefs.Kind.PAINT, _paints, SaveProfile.paint(Save.data)
	)
	_paint.name = "Paint"
	_pennants = CosmeticDefs.unlocked(CosmeticDefs.Kind.PENNANT, stats, full)
	_pennant = _look_option(
		"MENU_PENNANT", CosmeticDefs.Kind.PENNANT, _pennants, SaveProfile.pennant(Save.data)
	)
	_pennant.name = "Pennant"
	_info = Label.new()
	_info.name = "Info"
	_info.theme_type_variation = &"DimLabel"
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_info.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_info.custom_minimum_size = Vector2(0.0, 96.0)
	add_child(_info)
	_river.selected.connect(_on_changed.unbind(1))
	_boat.selected.connect(_on_changed.unbind(1))
	_level.selected.connect(_on_changed.unbind(1))
	_refresh()


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and _info != null:
		_refresh()


func first_focus() -> Control:
	return _river


func is_daily() -> bool:
	return _today >= 0 and _river.index >= _rivers.size()


func river() -> int:
	if is_daily():
		return DailyDefs.river_of(_today, Platform.entitlements.is_full_game())
	return _rivers[clampi(_river.index, 0, _rivers.size() - 1)]


func boat() -> int:
	return HullDefs.index_of(_boats[clampi(_boat.index, 0, _boats.size() - 1)])


func level() -> int:
	return DifficultyDefs.clamp_level(_level.index)


## The day of the daily river, -1 for a river of choice.
func day() -> int:
	return _today if is_daily() else -1


## What a guest reads about the captain's pick (NetWire.read_plan): the voyage in one line,
## then what the difficulty or today's twist changes. Empty for an empty plan.
static func describe(plan: Dictionary) -> PackedStringArray:
	if plan.is_empty():
		return PackedStringArray()
	var river_name: String = TranslationServer.translate(
		RiverDefs.name_key(Loose.number(plan, "river"))
	)
	var day_number: int = Loose.number(plan, "day")
	var leg: int = Loose.number(plan, "leg")
	var level_index: int = DifficultyDefs.clamp_level(Loose.number(plan, "level"))
	var boat_name: String = TranslationServer.translate(
		HullDefs.name_key(HullDefs.id_at(Loose.number(plan, "boat")))
	)
	var level_name: String = TranslationServer.translate(DifficultyDefs.name_key(level_index))
	if day_number >= 0:
		var twist: String = DailyDefs.twist_of(day_number)
		return PackedStringArray(
			[
				"%s: %s" % [TranslationServer.translate("MENU_DAILY"), river_name],
				TranslationServer.translate("MENU_DAILY_TWIST").format(
					{"twist": TranslationServer.translate(DailyDefs.name_key(twist))}
				),
				TranslationServer.translate(DailyDefs.description_key(twist)),
			]
		)
	var where: String = river_name
	if leg > 0:
		where = (TranslationServer.translate("LOBBY_VOYAGE_SAVED").format(
			{"river": river_name, "leg": leg}
		))
	return PackedStringArray(
		[
			"%s  \u00b7  %s  \u00b7  %s" % [where, boat_name, level_name],
			TranslationServer.translate(DifficultyDefs.description_key(level_index)),
		]
	)


## Hands the choice to the next game and keeps it in the profile for next time.
func apply() -> void:
	GameSession.river_index = river()
	GameSession.choose(boat(), level(), _today if is_daily() else -1)
	SaveProfile.set_boat(Save.data, HullDefs.id_at(boat()))
	SaveProfile.set_difficulty(Save.data, level())
	SaveProfile.set_paint(Save.data, _paints[clampi(_paint.index, 0, _paints.size() - 1)])
	SaveProfile.set_pennant(Save.data, _pennants[clampi(_pennant.index, 0, _pennants.size() - 1)])
	Save.save_game()


func _on_changed() -> void:
	_refresh()
	changed.emit()


func _refresh() -> void:
	var daily: bool = is_daily()
	_boat_row.visible = not daily and _boats.size() > 1
	_level_row.visible = not daily
	var lines: PackedStringArray = PackedStringArray()
	if daily:
		var twist: String = DailyDefs.twist_of(_today)
		lines.append(tr("MENU_DAILY_TWIST").format({"twist": tr(DailyDefs.name_key(twist))}))
		lines.append(tr(DailyDefs.description_key(twist)))
	else:
		if _boats.size() > 1:
			lines.append(tr(HullDefs.description_key(HullDefs.id_at(boat()))))
		lines.append(tr(DifficultyDefs.description_key(level())))
	_info.text = "\n\n".join(lines) if not daily else "\n".join(lines)


func _look_option(
	title: String, kind: CosmeticDefs.Kind, ids: PackedStringArray, current: String
) -> OptionCycle:
	var names: PackedStringArray = PackedStringArray()
	for id: String in ids:
		names.append(CosmeticDefs.name_key(kind, id))
	var cycle: OptionCycle = _option(title, names, maxi(ids.find(current), 0))
	var row: Control = cycle.get_parent() as Control
	row.visible = ids.size() > 1
	return cycle


func _option(title: String, names: PackedStringArray, current: int) -> OptionCycle:
	var row: HBoxContainer = HBoxContainer.new()
	var label: Label = Label.new()
	label.text = title
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	var cycle: OptionCycle = OptionCycle.new()
	cycle.set_options(names, maxi(current, 0))
	row.add_child(cycle)
	add_child(row)
	return cycle
