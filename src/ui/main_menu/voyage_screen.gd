class_name VoyageScreen
extends MenuModal
## A new solo voyage: river or the daily river, boat and difficulty, then cast off.

## Emitted with the choice handed to GameSession, right before the game opens.
signal cast_off

## Title, two buttons, the keys and the frame.
const AROUND: float = 424.0

var river: int = 0
var choice: VoyageChoice = VoyageChoice.new()

## The rows scroll when large letters leave no room for all of them.
var _scroll: ScrollContainer = ScrollContainer.new()
var _frame: PanelContainer = PanelContainer.new()


func _ready() -> void:
	name = "VoyageScreen"
	frame("MENU_NEW_VOYAGE", 1500.0)
	choice.setup(river, DailyDefs.day_of(int(Time.get_unix_time_from_system())))
	var pair: HBoxContainer = HBoxContainer.new()
	pair.add_theme_constant_override("separation", 28)
	column.add_child(pair)
	choice.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.name = "Scroll"
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	_scroll.custom_minimum_size = Vector2(860.0, 0.0)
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
	_frame.custom_minimum_size = Vector2(580.0, 430.0)
	pair.add_child(_frame)
	choice.look_changed.connect(_show_boat)
	_show_boat()
	var go: Button = add_button("MENU_CAST_OFF", true)
	go.name = "CastOff"
	go.pressed.connect(_on_cast_off)
	var back: Button = add_button("COMMON_BACK", false)
	back.name = "Back"
	back.pressed.connect(close)
	finish(true)
	UiOverlay.focus(go)
	_fit.call_deferred()


## The buttons under the rows stay in view.
func _fit() -> void:
	var room: float = maxf(get_viewport_rect().size.y - AROUND, 260.0)
	_scroll.custom_minimum_size.y = minf(choice.get_combined_minimum_size().y, room)


## A postcard of the river with the boat as it would leave the dock.
func _show_boat() -> void:
	for old: Node in _frame.get_children():
		_frame.remove_child(old)
		old.queue_free()
	var look: PackedStringArray = [choice.paint(), choice.pennant(), SaveProfile.hat(Save.data)]
	_frame.add_child(
		StagePicture.of_voyage(
			choice.river(), choice.boat(), look, Vector2(560.0, 410.0), choice.kits()
		)
	)


func _on_cast_off() -> void:
	Audio.play_ui(&"ui_confirm")
	GameSession.start_solo(choice.river())
	choice.apply()
	cast_off.emit()
	SceneRouter.go_to_game()
