class_name VoyageChoice
extends VBoxContainer
## How the next voyage is rowed: river (or today's daily river), boat and difficulty, with a
## line that says what the choice changes. Used by the solo screen and the crew screen, so
## both offer the same and remember the last pick.

signal changed
## The boat would look different now.
signal look_changed

## What is rowed: a stage of the map, one of the long voyages without it, or the open river.
enum Kind { STAGE, LONG, OPEN, WEEK }

## The stage of the map this is about, also while a long voyage is picked.
var stage: int = 0

var _kind: OptionCycle
var _map: Button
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
var _swatch: ColorRect
var _trim: ColorRect
var _looks: Label
var _info: Label
var _kits: Array[OptionCycle] = []
var _kit_info: Label
## Nobody chooses kits before the first voyage: they come with the ones that need no words.
var _season: Dictionary = {}
## The kits the harbour has.
var _open_kits: PackedStringArray = PackedStringArray()
var _has_kits: bool = false
var _today: int = -1


## river: the river picked so far. today: DailyDefs.day_of the current date, -1 to leave the
## daily river out of the list.
func setup(river: int, today: int) -> void:
	_season = SaveProfile.season(Save.data)
	name = "VoyageChoice"
	add_theme_constant_override("separation", 4)
	_today = today
	var full: bool = Platform.entitlements.is_full_game()
	var stats: Dictionary = SaveProfile.stats(Save.data)
	_rivers = RiverDefs.unlocked(Loose.number(stats, "voyages_won"), full)
	var last: int = StageDefs.count() - 1 if full else StageDefs.IN_DEMO - 1
	var next: int = Season.next(SaveProfile.season(Save.data), full)
	stage = next if next >= 0 else last
	var kinds: PackedStringArray = ["SEASON_KIND_STAGE", "SEASON_KIND_LONG"]
	if Season.has_open_water(_season, full):
		kinds.append_array(["SEASON_KIND_OPEN", "SEASON_KIND_WEEK"])
	_kind = _option("MENU_VOYAGE", kinds, Kind.STAGE)
	_kind.name = "Kind"
	_kind.selected.connect(_on_changed.unbind(1))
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
	for level: int in DifficultyDefs.open_count(stats, full, Harbour.has(_season, "water")):
		level_names.append(DifficultyDefs.name_key(level))
	_level = _option("MENU_LEVEL", level_names, SaveProfile.difficulty(Save.data))
	_level.name = "Difficulty"
	_level_row = _level.get_parent()
	_has_kits = Loose.number(stats, "crates_delivered") > 0
	_open_kits = Harbour.kits(_season)
	_build_kits()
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
	_looks = _looks_line(stats, full)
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
	_paint.selected.connect(_refresh_swatch.unbind(1))
	_pennant.selected.connect(_refresh_swatch.unbind(1))
	_refresh()


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and _info != null:
		_refresh()


func first_focus() -> Control:
	return _kind


## A stage of the map instead of whatever was picked.
func pick_stage(picked: int) -> void:
	stage = picked
	_kind.show_option(Kind.STAGE)
	_on_changed()


## One of the long voyages: the rivers and the daily one.
func pick_long() -> void:
	_kind.show_option(Kind.LONG)
	_on_changed()


func is_stage() -> bool:
	return _kind.index == Kind.STAGE


func is_open_water() -> bool:
	return _kind.index >= Kind.OPEN


func pick_open(of_the_week: bool = false) -> void:
	_kind.show_option(Kind.WEEK if of_the_week else Kind.OPEN)
	_on_changed()


## What GameSession and the crew get to know of it (StageDefs).
func picked() -> int:
	match _kind.index:
		Kind.STAGE:
			return stage
		Kind.OPEN:
			return StageDefs.OPEN
		Kind.WEEK:
			return StageDefs.OPEN_WEEK
	return StageDefs.NONE


## For the crew screen, which has no room for the map: a button that opens it over the panel.
func offer_map(panel: Control, screen: Control) -> void:
	_map = Button.new()
	_map.name = "Map"
	_map.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_map.custom_minimum_size = Vector2(0.0, 60.0)
	add_child(_map)
	move_child(_map, 1)
	_map.pressed.connect(
		func() -> void:
			var map: SeasonScreen = SeasonScreen.new()
			map.stage = stage
			map.chosen.connect(pick_stage)
			UiOverlay.open(panel, map, screen)
	)
	_refresh()


func is_daily() -> bool:
	return _kind.index == Kind.LONG and _today >= 0 and _river.index >= _rivers.size()


func river() -> int:
	if is_stage():
		return StageDefs.river(stage)
	if is_open_water():
		return 0
	if is_daily():
		return DailyDefs.river_of(_today, Platform.entitlements.is_full_game())
	return _rivers[clampi(_river.index, 0, _rivers.size() - 1)]


func boat() -> int:
	return HullDefs.index_of(_boats[clampi(_boat.index, 0, _boats.size() - 1)])


func paint() -> String:
	return _paints[clampi(_paint.index, 0, _paints.size() - 1)]


func pennant() -> String:
	return _pennants[clampi(_pennant.index, 0, _pennants.size() - 1)]


func level() -> int:
	return DifficultyDefs.clamp_level(_level.index)


## The two kits, the ones of the day for a daily river.
func kits() -> PackedStringArray:
	if is_daily():
		return KitDefs.of_day(_today)
	if not _has_kits:
		return StageDefs.kits(stage if is_stage() else StageDefs.NONE, KitDefs.FIRST)
	return StageDefs.kits(stage if is_stage() else StageDefs.NONE, _own_kits())


func _own_kits() -> PackedStringArray:
	return [_open_kits[_kits[0].index], _open_kits[_kits[1].index]]


## The day of the daily river, -1 for a river of choice.
func day() -> int:
	return _today if is_daily() else -1


## The pick for the crew.
func plan() -> PackedByteArray:
	return NetWire.plan(river(), boat(), level(), day(), -1, kits(), picked())


## A saved voyage for the crew.
static func plan_of(saved: VoyageSim) -> PackedByteArray:
	return NetWire.plan(
		saved.river_index,
		saved.boat_type,
		saved.difficulty,
		saved.day,
		saved.next_leg() - StageDefs.first_leg(saved.stage),
		KitDefs.packed(saved.upgrades),
		saved.stage if saved.open == null else StageDefs.OPEN
	)


## The voyage a crew did not finish, in one line.
static func saved_line(saved: Dictionary) -> String:
	if saved.has("open"):
		var run: Dictionary = VoyageState.dictionary(saved, "open")
		return TranslationServer.translate("OPEN_TITLE").format(
			{"number": VoyageState.number(run, "number")}
		)
	var stage_now: int = StageDefs.index_of(VoyageState.text(saved, "stage"))
	var key: String = RiverDefs.name_key(maxi(VoyageSim.saved_river(saved), 0))
	if stage_now >= 0:
		key = StageDefs.name_key(stage_now)
	var leg: int = VoyageState.number(saved, "leg") + 2 - StageDefs.first_leg(stage_now)
	return TranslationServer.translate("LOBBY_VOYAGE_SAVED").format(
		{"river": TranslationServer.translate(key), "leg": leg}
	)


## What a guest reads about the captain's pick (NetWire.read_plan): the voyage in one line,
## then what the difficulty or today's twist changes. Empty for an empty plan.
static func describe(plan: Dictionary) -> PackedStringArray:
	if plan.is_empty():
		return PackedStringArray()
	var stage_now: int = Loose.number(plan, "stage") if plan.has("stage") else StageDefs.NONE
	var river_key: String = RiverDefs.name_key(Loose.number(plan, "river"))
	if StageDefs.is_stage(stage_now):
		river_key = StageDefs.name_key(stage_now)
	var river_name: String = TranslationServer.translate(river_key)
	var day_number: int = Loose.number(plan, "day")
	var leg: int = Loose.number(plan, "leg")
	var level_index: int = DifficultyDefs.clamp_level(Loose.number(plan, "level"))
	var boat_name: String = TranslationServer.translate(
		HullDefs.name_key(HullDefs.id_at(Loose.number(plan, "boat")))
	)
	var level_name: String = TranslationServer.translate(DifficultyDefs.name_key(level_index))
	if StageDefs.is_open_water(stage_now):
		var is_week: bool = stage_now == StageDefs.OPEN_WEEK
		var what: String = "SEASON_KIND_WEEK" if is_week else "SEASON_KIND_OPEN"
		var about: String = "OPEN_WEEK_DESC" if is_week else "OPEN_DESC"
		return PackedStringArray(
			[
				"%s  \u00b7  %s" % [TranslationServer.translate(what), boat_name],
				VoyageChoice.describe_kits(plan),
				TranslationServer.translate(about),
			]
		)
	if day_number >= 0:
		var twist: String = DailyDefs.twist_of(day_number)
		return PackedStringArray(
			[
				"%s: %s" % [TranslationServer.translate("MENU_DAILY"), river_name],
				TranslationServer.translate("MENU_DAILY_TWIST").format(
					{"twist": TranslationServer.translate(DailyDefs.name_key(twist))}
				),
				TranslationServer.translate(DailyDefs.description_key(twist)),
				VoyageChoice.describe_kits(plan),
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
			VoyageChoice.describe_kits(plan),
			TranslationServer.translate(
				(
					StageDefs.rule_key(stage_now)
					if StageDefs.is_stage(stage_now)
					else DifficultyDefs.description_key(level_index)
				)
			),
		]
	)


## The kits of a plan in one line.
static func describe_kits(plan: Dictionary) -> String:
	var names: PackedStringArray = PackedStringArray()
	for id: String in VoyageState.strings(plan, "kits"):
		names.append(TranslationServer.translate(KitDefs.name_key(id)))
	return "  \u00b7  ".join(names)


## Hands the choice to the next game and keeps it in the profile for next time.
func apply() -> void:
	GameSession.river_index = river()
	GameSession.choose(boat(), level(), _today if is_daily() else -1, kits(), picked())
	if not is_daily():
		SaveProfile.set_kits(Save.data, _own_kits())
	SaveProfile.set_boat(Save.data, HullDefs.id_at(boat()))
	SaveProfile.set_difficulty(Save.data, level())
	SaveProfile.set_paint(Save.data, paint())
	SaveProfile.set_pennant(Save.data, pennant())
	Save.save_game()


func _on_changed() -> void:
	_refresh()
	changed.emit()


func _refresh() -> void:
	_refresh_swatch()
	var daily: bool = is_daily()
	(_river.get_parent() as Control).visible = _kind.index == Kind.LONG
	if _map != null:
		_map.visible = is_stage()
		_map.text = "%d.  %s" % [stage + 1, tr(StageDefs.name_key(stage))]
	_boat_row.visible = not daily and _boats.size() > 1
	# The open river rises by itself.
	_level_row.visible = not daily and not is_open_water()
	var can_pick: bool = _has_kits and _open_kits.size() > KitDefs.PACKED
	for cycle: OptionCycle in _kits:
		(cycle.get_parent() as Control).visible = not daily and can_pick
	if is_stage() and not StageDefs.LENT[stage].is_empty():
		# The client brings the other one.
		(_kits[1].get_parent() as Control).visible = false
	_kit_info.visible = daily or _has_kits
	var steps: PackedStringArray = PackedStringArray()
	for id: String in kits():
		steps.append("%s: %s" % [tr(KitDefs.name_key(id)), tr(KitDefs.step_key(id, 1))])
	_kit_info.text = "\n".join(steps)
	var lines: PackedStringArray = PackedStringArray()
	if daily:
		var twist: String = DailyDefs.twist_of(_today)
		lines.append(tr("MENU_DAILY_TWIST").format({"twist": tr(DailyDefs.name_key(twist))}))
		lines.append(tr(DailyDefs.description_key(twist)))
		lines.append(DailyScreen.pair_text(_today))
	else:
		if _boats.size() > 1:
			lines.append(tr(HullDefs.description_key(HullDefs.id_at(boat()))))
		if is_open_water():
			lines.append_array(_about_open_water())
		else:
			lines.append(tr(DifficultyDefs.description_key(level())))
	_info.text = "\n".join(lines)


func _about_open_water() -> PackedStringArray:
	var week: int = -1
	if _kind.index == Kind.WEEK:
		week = OpenRun.week_of(int(Time.get_unix_time_from_system()))
	var best: int = Season.open_best(_season, week)
	var about: PackedStringArray = [tr("OPEN_WEEK_DESC" if week >= 0 else "OPEN_DESC")]
	if best > 0:
		about.append(tr("OPEN_BEST").format({"count": best}))
	return about


func _build_kits() -> void:
	var names: PackedStringArray = PackedStringArray()
	for id: String in _open_kits:
		names.append(KitDefs.name_key(id))
	var last: PackedStringArray = PackedStringArray()
	for id: String in SaveProfile.kits(Save.data) + _open_kits:
		if _open_kits.has(id) and not last.has(id):
			last.append(id)
	for index: int in KitDefs.PACKED:
		var title: String = "MENU_KIT" if index == 0 else "MENU_KIT_TOO"
		var cycle: OptionCycle = _option(title, names, _open_kits.find(last[index]))
		cycle.name = "Kit%d" % (index + 1)
		cycle.selected.connect(_on_kit.bind(index))
		_kits.append(cycle)
	_kit_info = Label.new()
	_kit_info.name = "KitInfo"
	_kit_info.theme_type_variation = &"DimLabel"
	_kit_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_kit_info.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	add_child(_kit_info)


## Nobody packs the same kit twice: the other one steps aside.
func _on_kit(kit: int, index: int) -> void:
	var other: OptionCycle = _kits[1 - index]
	if other.index == kit:
		other.show_option(posmod(kit + 1, _open_kits.size()))
	_on_changed()


func _look_option(
	title: String, kind: CosmeticDefs.Kind, ids: PackedStringArray, current: String
) -> OptionCycle:
	var names: PackedStringArray = PackedStringArray()
	for id: String in ids:
		names.append(CosmeticDefs.name_key(kind, id))
	var cycle: OptionCycle = _option(title, names, maxi(ids.find(current), 0))
	var row: Control = cycle.get_parent() as Control
	row.visible = ids.size() > 1
	if kind == CosmeticDefs.Kind.PAINT:
		row.add_child(_swatch_box())
		row.move_child(row.get_child(row.get_child_count() - 1), 1)
	return cycle


## A sample of the paint beside its name: hull color with a band of the trim, as the boat
## would wear it. A name like Lagoon says little before it is seen.
func _swatch_box() -> Control:
	var box: PanelContainer = PanelContainer.new()
	box.name = "Swatch"
	box.theme_type_variation = &"CardPanel"
	box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var colors: VBoxContainer = VBoxContainer.new()
	colors.add_theme_constant_override("separation", 0)
	box.add_child(colors)
	_swatch = ColorRect.new()
	_swatch.custom_minimum_size = Vector2(72.0, 26.0)
	colors.add_child(_swatch)
	_trim = ColorRect.new()
	_trim.custom_minimum_size = Vector2(72.0, 10.0)
	colors.add_child(_trim)
	return box


func _refresh_swatch() -> void:
	if _swatch == null or _paints.is_empty():
		return
	var kind: int = HullDefs.index_of(_boats[clampi(_boat.index, 0, _boats.size() - 1)])
	var colors: PackedColorArray = CosmeticDefs.paint_colors(
		paint(), BoatModel.HULL_PAINTS[kind * 2], BoatModel.HULL_PAINTS[kind * 2 + 1]
	)
	_swatch.color = colors[0]
	_trim.color = colors[1]
	look_changed.emit()


## How many paints and pennants are earned and the closest one still to earn. Only once
## there is something to pick, like the rows above it.
func _looks_line(stats: Dictionary, full: bool) -> Label:
	var line: Label = Label.new()
	line.name = "Looks"
	line.theme_type_variation = &"DimLabel"
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	line.visible = _paints.size() > 1 or _pennants.size() > 1
	var parts: PackedStringArray = [
		(
			tr("MENU_LOOKS_COUNT")
			. format(
				{
					"paints": _paints.size(),
					"paint_total": CosmeticDefs.count(CosmeticDefs.Kind.PAINT),
					"pennants": _pennants.size(),
					"pennant_total": CosmeticDefs.count(CosmeticDefs.Kind.PENNANT),
				}
			)
		)
	]
	var next: Dictionary = VoyageChoice.closest_look(stats, full)
	if not next.is_empty():
		var kind: CosmeticDefs.Kind = next["kind"]
		var key: String = (
			"END_NEXT_PAINT" if kind == CosmeticDefs.Kind.PAINT else "END_NEXT_PENNANT"
		)
		var stat: String = next["stat"]
		(
			parts
			. append(
				(
					tr(key)
					. format(
						{
							"hat": tr(CosmeticDefs.name_key(kind, str(next["id"]))),
							"what": tr("STAT_" + stat.to_upper()),
							"now": next["now"],
							"goal": next["goal"],
						}
					)
				)
			)
		)
	line.text = " ".join(parts)
	add_child(line)
	return line


## The paint or pennant closest to being earned, empty when all of them are.
static func closest_look(stats: Dictionary, full: bool) -> Dictionary:
	var best: Dictionary = {}
	var best_part: float = -1.0
	for kind: int in [CosmeticDefs.Kind.PAINT, CosmeticDefs.Kind.PENNANT]:
		var goal: Dictionary = CosmeticDefs.next_goal(stats, full, kind)
		if goal.is_empty():
			continue
		var part: float = (
			float(Loose.number(goal, "now")) / float(maxi(Loose.number(goal, "goal"), 1))
		)
		if part > best_part:
			best_part = part
			best = goal
	return best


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
