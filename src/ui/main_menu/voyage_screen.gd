class_name VoyageScreen
extends MenuModal
## A new solo voyage: a stage on the map of the season, or a long voyage without it, then the boat
## and what it carries, then cast off.

## Emitted with the choice handed to GameSession, right before the game opens.
signal cast_off

## Title, two buttons, the keys and the frame.
const AROUND: float = 408.0
const LEFT: Vector2 = Vector2(690.0, 390.0)

var river: int = 0
var choice: VoyageChoice = VoyageChoice.new()

## The rows scroll when large letters leave no room for all of them.
var _scroll: ScrollContainer = ScrollContainer.new()
var _map: SeasonMap = SeasonMap.new()
var _card: StageCard = StageCard.new()
var _go: Button
var _frame: PanelContainer = PanelContainer.new()


func _ready() -> void:
	name = "VoyageScreen"
	frame("MENU_NEW_VOYAGE", 1500.0)
	choice.setup(river, DailyDefs.day_of(int(Time.get_unix_time_from_system())))
	column.add_child(_map)
	var pair: HBoxContainer = HBoxContainer.new()
	pair.add_theme_constant_override("separation", 28)
	column.add_child(pair)
	choice.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.name = "Scroll"
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	_scroll.custom_minimum_size = Vector2(700.0, 0.0)
	_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pair.add_child(_scroll)
	# The frame around a chosen row needs room of its own.
	var edge: MarginContainer = MarginContainer.new()
	for side: String in ["left", "right"]:
		edge.add_theme_constant_override("margin_" + side, 6)
	edge.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	edge.add_child(choice)
	_scroll.add_child(edge)
	choice.minimum_size_changed.connect(_fit)
	get_viewport().size_changed.connect(_fit)
	_frame.name = "Picture"
	_frame.theme_type_variation = &"CardPanel"
	_frame.custom_minimum_size = LEFT
	pair.add_child(_frame)
	pair.move_child(_frame, 0)
	_go = add_button("MENU_CAST_OFF", true)
	_go.name = "CastOff"
	_go.pressed.connect(_on_cast_off)
	_map.setup(SaveProfile.season(Save.data), Platform.entitlements.is_full_game(), choice.stage)
	_map.stage_picked.connect(choice.pick_stage)
	choice.changed.connect(_show_left)
	choice.look_changed.connect(_show_boat)
	_show_left()
	var back: Button = add_button("COMMON_BACK", false)
	back.name = "Back"
	back.pressed.connect(close)
	finish(true)
	UiOverlay.focus(_go)
	_fit.call_deferred()


## The buttons under the rows stay in view.
func _fit() -> void:
	var around: float = AROUND + (SeasonMap.EXTENT.y if _map.visible else 0.0)
	var room: float = maxf(get_viewport_rect().size.y - around, 260.0)
	_scroll.custom_minimum_size.y = minf(choice.get_combined_minimum_size().y, room)


## Beside the rows: what the stage asks for, or a postcard of the long voyage.
func _show_left() -> void:
	_map.visible = choice.is_stage()
	_fit()
	if not choice.is_stage():
		_go.disabled = false
		_show_boat()
		return
	var full: bool = Platform.entitlements.is_full_game()
	var saved: Dictionary = SaveProfile.season(Save.data)
	_empty_left()
	_card.show_stage(choice.stage, saved, full)
	_frame.add_child(_card)
	_go.disabled = not Season.is_open(saved, choice.stage, full)


func _empty_left() -> void:
	for old: Node in _frame.get_children():
		_frame.remove_child(old)
		if old != _card:
			old.queue_free()


## A postcard of the river with the boat as it would leave the dock.
func _show_boat() -> void:
	if choice.is_stage():
		return
	_empty_left()
	var look: PackedStringArray = [choice.paint(), choice.pennant(), SaveProfile.hat(Save.data)]
	_frame.add_child(
		StagePicture.of_voyage(
			choice.river(), choice.boat(), look, LEFT - Vector2(20.0, 20.0), choice.kits()
		)
	)


func _exit_tree() -> void:
	if _card.get_parent() == null:
		_card.queue_free()


func _on_cast_off() -> void:
	Audio.play_ui(&"ui_confirm")
	GameSession.start_solo(choice.river())
	choice.apply()
	cast_off.emit()
	SceneRouter.go_to_game()
