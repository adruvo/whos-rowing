class_name VoyageScreen
extends MenuModal
## A new solo voyage: river or the daily river, boat and difficulty, then cast off.

## Emitted with the choice handed to GameSession, right before the game opens.
signal cast_off

var river: int = 0
var choice: VoyageChoice = VoyageChoice.new()


func _ready() -> void:
	name = "VoyageScreen"
	frame("MENU_NEW_VOYAGE", 940.0)
	choice.setup(river, DailyDefs.day_of(int(Time.get_unix_time_from_system())))
	column.add_child(choice)
	var go: Button = add_button("MENU_CAST_OFF", true)
	go.name = "CastOff"
	go.pressed.connect(_on_cast_off)
	var back: Button = add_button("COMMON_BACK", false)
	back.name = "Back"
	back.pressed.connect(close)
	finish(true)
	UiOverlay.focus(go)


func _on_cast_off() -> void:
	Audio.play_ui(&"ui_confirm")
	GameSession.start_solo(choice.river())
	choice.apply()
	cast_off.emit()
	SceneRouter.go_to_game()
