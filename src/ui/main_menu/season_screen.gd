class_name SeasonScreen
extends MenuModal
## The map of the season over the crew screen: the captain picks a stage for everybody.

signal chosen(stage: int)

var stage: int = 0

var _map: SeasonMap = SeasonMap.new()
var _card: StageCard = StageCard.new()
var _go: Button


func _ready() -> void:
	name = "SeasonScreen"
	frame("SEASON_TITLE", 1500.0)
	var full: bool = Platform.entitlements.is_full_game()
	var saved: Dictionary = SaveProfile.season(Save.data)
	column.add_child(_map)
	_map.setup(saved, full, stage)
	var box: PanelContainer = PanelContainer.new()
	box.theme_type_variation = &"CardPanel"
	box.custom_minimum_size = Vector2(0.0, 330.0)
	box.add_child(_card)
	column.add_child(box)
	_go = add_button("SEASON_CHOOSE", true)
	_go.name = "Choose"
	_go.pressed.connect(_on_go)
	finish()
	_map.stage_picked.connect(_show)
	_show(stage)
	UiOverlay.focus(_map.stone(stage))


func _show(picked: int) -> void:
	var full: bool = Platform.entitlements.is_full_game()
	var saved: Dictionary = SaveProfile.season(Save.data)
	stage = picked
	_card.show_stage(picked, saved, full)
	_go.disabled = not Season.is_open(saved, picked, full)


func _on_go() -> void:
	Audio.play_ui(&"ui_confirm")
	chosen.emit(stage)
	close()
