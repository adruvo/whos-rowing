class_name EndPanel
extends GamePanel
## End of a voyage: won, lost, or the end of the demo with a friendly pointer to the
## full game. Offers another voyage or the menu.

signal again_pressed
signal menu_pressed

var _again: Button


## new_hats: HatDefs ids unlocked by this voyage. can_restart: false for crew guests.
func setup(state: Dictionary, new_hats: PackedStringArray, can_restart: bool) -> void:
	name = "EndPanel"
	panel.custom_minimum_size = Vector2(820.0, 0.0)
	var won: bool = state.get("won", false) == true
	var demo: bool = state.get("demo", false) == true
	var title: String = "END_LOST"
	if won:
		title = "END_DEMO" if demo else "END_WON"
	add_label(title, "HeaderLabel")
	var result: LegResult = LegResult.from_dict(_dict(state, "result"))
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
	add_row("END_EARNED", str(_int(state, "earned")))
	add_row("END_DELIVERED", str(_int(state, "delivered")))
	add_row("END_SWIMS", str(_int(state, "swims")))
	add_row("END_SYNCED", str(_int(state, "synced")))
	for hat: String in new_hats:
		var unlocked: Label = add_label(
			tr("END_NEW_HAT").format({"hat": tr(HatDefs.name_key(hat))}), "AccentLabel", false
		)
		unlocked.name = "NewHat"
	add_gap(6.0)
	if won and demo:
		var wishlist: Button = add_button("END_WISHLIST", true)
		wishlist.name = "Wishlist"
		wishlist.pressed.connect(_on_wishlist)
	_again = add_button("END_AGAIN", not (won and demo))
	_again.name = "Again"
	_again.visible = can_restart
	_again.pressed.connect(again_pressed.emit)
	var menu: Button = add_button("PAUSE_TO_MENU", false)
	menu.name = "Menu"
	menu.pressed.connect(menu_pressed.emit)
	if not can_restart:
		_again = menu


func _ready() -> void:
	super()
	var first: Control = column.find_child("Wishlist", false, false)
	UiOverlay.focus(first if first != null else _again)


func _on_wishlist() -> void:
	Events.toast_requested.emit("END_WISHLIST_TOAST")


static func _dict(state: Dictionary, key: String) -> Dictionary:
	var raw: Variant = state.get(key, {})
	if raw is Dictionary:
		var found: Dictionary = raw
		return found
	return {}


static func _int(data: Dictionary, key: String) -> int:
	var raw: Variant = data.get(key, 0)
	if raw is int or raw is float:
		var number: float = raw
		return int(number)
	return 0
