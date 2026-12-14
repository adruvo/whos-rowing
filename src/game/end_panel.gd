class_name EndPanel
extends GamePanel
## End of a voyage: won, lost, or the end of the demo with a friendly pointer to the
## full game. Offers another voyage or the menu.

signal again_pressed
signal menu_pressed

var _again: Button


## new_hats: HatDefs ids unlocked by this voyage.
## captain: this player starts the next voyage and may pick its river.
func setup(
	state: Dictionary, new_hats: PackedStringArray, captain: bool = false, is_best: bool = false
) -> void:
	name = "EndPanel"
	panel.custom_minimum_size = Vector2(820.0, 0.0)
	var won: bool = state.get("won", false) == true
	var demo: bool = state.get("demo", false) == true
	var title: String = "END_LOST"
	if won:
		title = "END_DEMO" if demo else "END_WON"
	add_label(title, "HeaderLabel")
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
	if is_best:
		add_label("END_NEW_BEST", "AccentLabel")
	for hat: String in new_hats:
		var unlocked: Label = add_label(
			tr("END_NEW_HAT").format({"hat": tr(HatDefs.name_key(hat))}), "AccentLabel", false
		)
		unlocked.name = "NewHat"
	_add_goal(won)
	add_gap(6.0)
	if won and demo:
		var wishlist: Button = add_button("END_WISHLIST", true)
		wishlist.name = "Wishlist"
		wishlist.pressed.connect(_on_wishlist)
	if captain and not (won and demo):
		_add_river_choice(won)
	add_waiting()
	_again = add_button("END_AGAIN", not (won and demo))
	_again.name = "Again"
	_again.pressed.connect(_on_again)
	var menu: Button = add_button("PAUSE_TO_MENU", false)
	menu.name = "Menu"
	menu.pressed.connect(menu_pressed.emit)
	refresh(state)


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


## What the next voyage is good for: the river that just opened, or the closest hat.
func _add_goal(won: bool) -> void:
	var full: bool = Platform.entitlements.is_full_game()
	var stats: Dictionary = SaveProfile.stats(Save.data)
	var wins: int = stats["voyages_won"]
	var rivers: PackedInt32Array = RiverDefs.unlocked(wins, full)
	if won and _has_opened_one(rivers, wins):
		var river: String = tr(RiverDefs.name_key(rivers[rivers.size() - 1]))
		var opened: String = tr("END_NEW_RIVER").format({"river": river})
		add_label(opened, "AccentLabel", false).name = "NextGoal"
		return
	var goal: Dictionary = HatDefs.next_goal(stats, full)
	if goal.is_empty():
		return
	var stat: String = goal["stat"]
	var hat: String = goal["id"]
	var text: String = (
		tr("END_NEXT_HAT")
		. format(
			{
				"hat": tr(HatDefs.name_key(hat)),
				"what": tr("STAT_" + stat.to_upper()),
				"now": goal["now"],
				"goal": goal["goal"],
			}
		)
	)
	var label: Label = add_label(text, "SectionLabel", false)
	label.name = "NextGoal"


func _on_again() -> void:
	_again.disabled = true
	again_pressed.emit()


func _on_wishlist() -> void:
	Events.toast_requested.emit("END_WISHLIST_TOAST")
