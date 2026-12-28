class_name EndPanel
extends GamePanel
## End of a voyage: won, lost, or the end of the demo with a friendly pointer to the
## full game. Offers another voyage or the menu.

signal again_pressed
signal menu_pressed

var _again: Button


## new_hats: HatDefs ids unlocked by this voyage.
## captain: this player starts the next voyage and may pick its river.
## keeper: what the voyage did for the logbook, the boats and the daily best.
func setup(
	state: Dictionary,
	new_hats: PackedStringArray,
	captain: bool = false,
	is_best: bool = false,
	keeper: VoyageKeeper = null
) -> void:
	name = "EndPanel"
	panel.custom_minimum_size = Vector2(820.0, 0.0)
	var won: bool = state.get("won", false) == true
	var demo: bool = state.get("demo", false) == true
	var daily: bool = VoyageState.number(state, "day") >= 0 and state.has("day")
	var title: String = "END_LOST"
	if won:
		title = "END_DEMO" if demo else "END_WON"
	add_label(title, "HeaderLabel").name = "Title"
	var badge: String = _badge(state)
	if not badge.is_empty():
		add_label(badge, "SectionLabel", false).name = "Badge"
	var result: LegResult = LegResult.from_dict(VoyageState.dictionary(state, "result"))
	var why: String = SeasonNews.lost(state, result)
	var text: Label = add_label(EndPanel.reason_key(won, demo, result), "DimLabel")
	if not why.is_empty():
		text.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		text.text = why
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.custom_minimum_size = Vector2(700.0, 0.0)
	var is_open: bool = OpenNews.is_open(state)
	if is_open:
		_say_how_far(state, text, keeper)
	_add_seals(state, keeper)
	if keeper != null and keeper.opened_anyway >= 0:
		var opened: String = tr(StageDefs.name_key(keeper.opened_anyway))
		var open: Label = add_label("END_OPENED_ANYWAY", "AccentLabel")
		open.name = "OpenedAnyway"
		open.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		open.text = tr("END_OPENED_ANYWAY").format({"stage": opened})
	add_gap(4.0)
	if won:
		_add_last_leg(result)
	add_row("END_EARNED", str(VoyageState.number(state, "earned")))
	add_row("END_DELIVERED", str(VoyageState.number(state, "delivered")))
	add_row("END_SWIMS", str(VoyageState.number(state, "swims")))
	add_row("END_SYNCED", str(VoyageState.number(state, "synced")))
	if daily and keeper != null:
		var best: Label = add_row("END_DAILY_BEST", str(keeper.daily_best))
		best.get_parent().name = "DailyBest"
		if keeper.is_daily_best:
			add_label("END_DAILY_NEW_BEST", "AccentLabel").name = "DailyNewBest"
	elif is_best:
		add_label("END_NEW_BEST", "AccentLabel")
	add_awards(state, "crew_voyage", "END_CREW")
	var hats: PackedStringArray = PackedStringArray()
	for hat: String in new_hats:
		hats.append(tr(HatDefs.name_key(hat)))
	_add_news("END_NEW_HATS", hats, "NewHat")
	if keeper != null:
		var boats: PackedStringArray = PackedStringArray()
		for boat: String in keeper.new_boats:
			boats.append(tr(HullDefs.name_key(boat)))
		_add_news("END_NEW_BOATS", boats, "NewBoat")
		var looks: PackedStringArray = PackedStringArray()
		for key: String in keeper.new_looks:
			looks.append(tr(key))
		_add_news("END_NEW_LOOKS", looks, "NewLook")
		var entries: PackedStringArray = PackedStringArray()
		for id: String in keeper.new_achievements:
			entries.append(tr(AchievementDefs.name_key(id)))
		_add_news("END_NEW_LOG", entries, "NewLog")
	if not daily and not demo and not is_open:
		_add_season()
	if not is_open and not _add_tide(state, won):
		if VoyageState.stage(state) < 0:
			_add_goal(won)
	add_gap(6.0)
	if won and demo:
		var wishlist: Button = add_button("END_WISHLIST", true)
		wishlist.name = "Wishlist"
		wishlist.pressed.connect(_on_wishlist)
	if captain and not (won and demo) and not daily:
		if is_open:
			GameSession.stage = VoyageState.picked(state)
		elif VoyageState.stage(state) >= 0:
			_add_stage_choice(state)
		else:
			_add_river_choice(won)
	add_waiting()
	_again = add_button("END_TRY_AGAIN" if daily else "END_AGAIN", not (won and demo))
	_again.name = "Again"
	_again.pressed.connect(_on_again)
	var menu: Button = add_button("PAUSE_TO_MENU", false)
	menu.name = "Menu"
	menu.pressed.connect(menu_pressed.emit)
	refresh(state)


## The open river always ends with a lost boat: what counts is how far it was.
func _say_how_far(state: Dictionary, text: Label, keeper: VoyageKeeper) -> void:
	var title: Label = column.find_child("Title", false, false)
	title.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	text.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	var said: PackedStringArray = OpenNews.ended(state, keeper.open_best if keeper != null else 0)
	title.text = said[0]
	text.text = "%s %s" % [OpenNews.lost(state), said[1]]


## Why the voyage ended. A won voyage that left most of its last cargo in the river does
## not get the praise of a clean one.
static func reason_key(won: bool, demo: bool, result: LegResult) -> String:
	if not won:
		if result.outcome == LegResult.Outcome.SUNK:
			return "END_SUNK_TEXT"
		return "END_LATE_TEXT" if result.outcome == LegResult.Outcome.LATE else "END_EMPTY_TEXT"
	if demo:
		return "END_DEMO_TEXT"
	return (
		"END_WON_FEW_TEXT"
		if ResultPanel.title_key(result) == "RESULT_TITLE_FEW"
		else "END_WON_TEXT"
	)


## The last leg has no pay slip of its own: what it brought and its contract, at the top of
## the column beside the numbers (the numbers column is full on a crew's end panel).
func _add_last_leg(result: LegResult) -> void:
	var side: VBoxContainer = side_column()
	var leg: Label = add_row(
		tr("END_LAST_LEG").format({"count": result.delivered, "loaded": result.loaded}),
		"+%d" % result.total(),
		side
	)
	leg.get_parent().name = "LastLeg"
	if result.contract.is_empty() or result.needed > 1:
		return
	var met: bool = result.contract_pay > 0
	var title: String = tr("RESULT_CONTRACT").format(
		{"name": tr(ContractDefs.name_key(result.contract))}
	)
	var pay: Label = add_row(
		title, "+%d" % result.contract_pay if met else tr("END_CONTRACT_MISSED"), side
	)
	var row: Control = pay.get_parent() as Control
	row.name = "LastContract"
	if not met:
		row.modulate = Color(1.0, 1.0, 1.0, 0.5)


## One line for everything new of a kind: "New hats: Duck, Chef".
func _add_news(key: String, names: PackedStringArray, node_name: String) -> void:
	if names.is_empty():
		return
	var line: Label = _side_label(tr(key).format({"list": ", ".join(names)}), "AccentLabel")
	line.name = node_name


## News of the voyage go in the column beside the numbers, under the crew awards.
func _side_label(text: String, variation: String) -> Label:
	var label: Label = Label.new()
	label.theme_type_variation = variation
	label.text = text
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2(520.0, 0.0)
	side_column().add_child(label)
	return label


## Boat, difficulty and daily twist, when they are not the plain ones.
static func _badge(state: Dictionary) -> String:
	var parts: PackedStringArray = PackedStringArray()
	if state.has("day") and VoyageState.number(state, "day") >= 0:
		parts.append(TranslationServer.translate("MENU_DAILY"))
		var twist: String = VoyageState.text(state, "twist")
		if DailyDefs.is_twist(twist):
			parts.append(TranslationServer.translate(DailyDefs.name_key(twist)))
	var level: int = VoyageState.number(state, "difficulty") if state.has("difficulty") else 1
	if level != DifficultyDefs.Level.NORMAL:
		parts.append(TranslationServer.translate(DifficultyDefs.name_key(level)))
	var boat: int = VoyageState.number(state, "boat")
	if boat != 0:
		parts.append(TranslationServer.translate(HullDefs.name_key(HullDefs.id_at(boat))))
	return " - ".join(parts)


func _ready() -> void:
	super()
	var first: Control = column.find_child("Wishlist", false, false)
	UiOverlay.focus(first if first != null else _again)


## The seals of a stage: those of this voyage shine, the others say what is still to do.
func _add_seals(state: Dictionary, keeper: VoyageKeeper) -> void:
	var stage: int = VoyageState.stage(state)
	if not StageDefs.is_stage(stage):
		return
	var now: int = VoyageState.number(state, "seals")
	var mine: int = Season.seals(SaveProfile.season(Save.data), stage) | now
	var row: HBoxContainer = HBoxContainer.new()
	row.name = "Seals"
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 14)
	column.add_child(row)
	var names: PackedStringArray = PackedStringArray()
	var fresh: int = keeper.new_seals if keeper != null else now
	var keys: PackedStringArray = ["SEAL_NAME_ARRIVED", "SEAL_NAME_WISH", "SEAL_NAME_FOLLY"]
	for index: int in StageDefs.SEALS:
		row.add_child(WaxSeal.create(1 << index, mine & (1 << index) != 0))
		if fresh & (1 << index):
			names.append(tr(keys[index]))
	_add_news("END_SEALS", names, "NewSeals")
	if fresh & StageDefs.ARRIVED:
		var had: bool = Harbour.was_had(SaveProfile.season(Save.data), Harbour.GIFTS[stage])
		var moved: String = tr("END_LIVES_HERE" if had else "END_MOVED_IN").format(
			{"client": tr(Harbour.resident_key(stage)), "gift": tr(Harbour.gift_key(stage))}
		)
		_side_label(moved, "AccentLabel").name = "MovedIn"


func _add_season() -> void:
	var full: bool = Platform.entitlements.is_full_game()
	var saved: Dictionary = SaveProfile.season(Save.data)
	_side_label(SeasonNews.tonight(saved, full), "AccentLabel").name = "Tonight"
	_side_label(SeasonNews.season(saved, full), "SectionLabel").name = "ThisSeason"


## The captain goes on along the map: what has just opened, or the same again.
func _add_stage_choice(state: Dictionary) -> void:
	var full: bool = Platform.entitlements.is_full_game()
	var saved: Dictionary = SaveProfile.season(Save.data)
	var stages: PackedInt32Array = PackedInt32Array()
	var names: PackedStringArray = PackedStringArray()
	for stage: int in StageDefs.count():
		if Season.is_open(saved, stage, full):
			stages.append(stage)
			names.append(StageDefs.name_key(stage))
	var rowed: int = VoyageState.stage(state)
	var next: int = Season.next(saved, full)
	GameSession.stage = next if VoyageState.flag(state, "won") and next >= 0 else rowed
	if stages.size() < 2:
		return
	var choice: OptionCycle = _choice("SEASON_KIND_STAGE", "Stage", names)
	choice.show_option(maxi(stages.find(GameSession.stage), 0))
	choice.selected.connect(func(index: int) -> void: GameSession.stage = stages[index])


func _add_river_choice(won: bool) -> void:
	var wins: int = SaveProfile.stats(Save.data)["voyages_won"]
	var rivers: PackedInt32Array = RiverDefs.unlocked(wins, Platform.entitlements.is_full_game())
	if rivers.size() < 2:
		return
	if won and _has_opened_one(rivers, wins):
		GameSession.river_index = rivers[-1]
	var names: PackedStringArray = PackedStringArray()
	for river: int in rivers:
		names.append(RiverDefs.name_key(river))
	var choice: OptionCycle = _choice("MENU_RIVER", "River", names)
	choice.show_option(maxi(rivers.find(GameSession.river_index), 0))
	choice.selected.connect(func(index: int) -> void: GameSession.river_index = rivers[index])


func _choice(caption_key: String, id: String, names: PackedStringArray) -> OptionCycle:
	var row: HBoxContainer = HBoxContainer.new()
	column.add_child(row)
	var caption: Label = Label.new()
	caption.text = caption_key
	caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(caption)
	var choice: OptionCycle = OptionCycle.new()
	choice.name = id
	choice.set_options(names, 0)
	row.add_child(choice)
	return choice


## True when the last won voyage is the one that opened the last river of the list.
static func _has_opened_one(rivers: PackedInt32Array, wins: int) -> bool:
	return rivers.size() > 1 and wins == rivers.size() - 1


## The high water rose: the next step is open, and what it changes. That is what the crew comes back
## for once it has seen every river.
func _add_tide(state: Dictionary, won: bool) -> bool:
	var stats: Dictionary = SaveProfile.stats(Save.data)
	var open: int = DifficultyDefs.open_count(stats, Platform.entitlements.is_full_game(), true) - 1
	var rowed: int = VoyageState.number(state, "difficulty")
	# The first step is a gift of the harbour (_add_seals).
	var is_new: bool = DifficultyDefs.tide(rowed) > 0 and open == rowed + 1
	if not won or not is_new or DifficultyDefs.tide(open) == 0:
		return false
	var text: String = tr("END_NEW_TIDE").format(
		{
			"tide": tr(DifficultyDefs.name_key(open)),
			"what": tr(DifficultyDefs.description_key(open))
		}
	)
	_side_label(text, "AccentLabel").name = "NextGoal"
	return true


## What the next voyage is good for: the river that just opened, or the closest thing to
## wear or to fly.
func _add_goal(won: bool) -> void:
	var full: bool = Platform.entitlements.is_full_game()
	var stats: Dictionary = SaveProfile.stats(Save.data)
	var wins: int = stats["voyages_won"]
	var rivers: PackedInt32Array = RiverDefs.unlocked(wins, full)
	if won and _has_opened_one(rivers, wins):
		var river: String = tr(RiverDefs.name_key(rivers[rivers.size() - 1]))
		var opened: String = tr("END_NEW_RIVER").format({"river": river})
		_side_label(opened, "AccentLabel").name = "NextGoal"
		return
	var goal: Dictionary = CosmeticDefs.next_goal(stats, full)
	if goal.is_empty():
		return
	var stat: String = goal["stat"]
	var kind: CosmeticDefs.Kind = goal["kind"]
	var id: String = goal["id"]
	var keys: PackedStringArray = ["END_NEXT_HAT", "END_NEXT_PAINT", "END_NEXT_PENNANT"]
	var text: String = (
		tr(keys[kind])
		. format(
			{
				"hat": tr(CosmeticDefs.name_key(kind, id)),
				"what": tr("STAT_" + stat.to_upper()),
				"now": goal["now"],
				"goal": goal["goal"],
			}
		)
	)
	var label: Label = _side_label(text, "SectionLabel")
	label.name = "NextGoal"


func _on_again() -> void:
	_again.disabled = true
	again_pressed.emit()


## The store page of the full game in the overlay or the browser. The test app has no page
## of this game, so there it stays a friendly line.
func _on_wishlist() -> void:
	var own_app: bool = GameConfig.STEAM_APP_ID != GameConfig.TEST_APP_ID
	if not (own_app and Platform.backend.open_store_page(GameConfig.STEAM_APP_ID)):
		Events.toast_requested.emit("END_WISHLIST_TOAST")
