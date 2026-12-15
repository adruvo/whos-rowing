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
	add_label(title, "HeaderLabel")
	var badge: String = _badge(state)
	if not badge.is_empty():
		add_label(badge, "SectionLabel", false).name = "Badge"
	var result: LegResult = LegResult.from_dict(VoyageState.dictionary(state, "result"))
	var reason: String = "END_WON_TEXT"
	if not won:
		reason = "END_SUNK_TEXT" if result.outcome == LegResult.Outcome.SUNK else "END_EMPTY_TEXT"
		if result.outcome == LegResult.Outcome.LATE:
			reason = "END_LATE_TEXT"
	elif demo:
		reason = "END_DEMO_TEXT"
	var text: Label = add_label(reason, "DimLabel")
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.custom_minimum_size = Vector2(700.0, 0.0)
	add_gap(4.0)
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
	_add_goal(won)
	add_gap(6.0)
	if won and demo:
		var wishlist: Button = add_button("END_WISHLIST", true)
		wishlist.name = "Wishlist"
		wishlist.pressed.connect(_on_wishlist)
	if captain and not (won and demo) and not daily:
		_add_river_choice(won)
	add_waiting()
	_again = add_button("END_TRY_AGAIN" if daily else "END_AGAIN", not (won and demo))
	_again.name = "Again"
	_again.pressed.connect(_on_again)
	var menu: Button = add_button("PAUSE_TO_MENU", false)
	menu.name = "Menu"
	menu.pressed.connect(menu_pressed.emit)
	refresh(state)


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
	var row: HBoxContainer = HBoxContainer.new()
	column.add_child(row)
	var caption: Label = Label.new()
	caption.text = "MENU_RIVER"
	caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(caption)
	var choice: OptionCycle = OptionCycle.new()
	choice.name = "River"
	choice.set_options(names, maxi(rivers.find(GameSession.river_index), 0))
	choice.selected.connect(func(index: int) -> void: GameSession.river_index = rivers[index])
	row.add_child(choice)


## True when the last won voyage is the one that opened the last river of the list.
static func _has_opened_one(rivers: PackedInt32Array, wins: int) -> bool:
	return rivers.size() > 1 and wins == rivers.size() - 1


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


func _on_wishlist() -> void:
	Events.toast_requested.emit("END_WISHLIST_TOAST")
