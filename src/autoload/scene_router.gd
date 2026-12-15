extends Node
## Changes scenes with a fade and hosts the global overlay (fade, toasts).
## Knows scene paths, nothing about game rules.

signal scene_changed(path: String)

const MAIN_MENU: String = "res://src/ui/main_menu/main_menu.tscn"
const GAME: String = "res://src/game/game.tscn"
const FADE_SECONDS: float = 0.22
const OVERLAY_LAYER: int = 100
## Longest wait for a new scene to finish building its world behind the fade, in frames.
const HOLD_FRAMES: int = 240

var is_transitioning: bool = false

var _layer: CanvasLayer
var _fade: ColorRect
var _toast: Toast


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_layer = CanvasLayer.new()
	_layer.layer = OVERLAY_LAYER
	add_child(_layer)
	_toast = Toast.new()
	_layer.add_child(_toast)
	_fade = ColorRect.new()
	_fade.color = Palette.BACKGROUND_DEEP
	_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.modulate.a = 0.0
	_layer.add_child(_fade)
	Events.toast_requested.connect(_toast.show_message)
	DevTools.attach_if_requested(self)


func go_to_menu() -> void:
	go_to(MAIN_MENU)


## Opens the game scene. What it runs is set in GameSession first.
func go_to_game() -> void:
	go_to(GAME)


## Fades out, swaps the scene, fades in. Calls made during a transition are ignored.
func go_to(path: String) -> void:
	if is_transitioning:
		return
	is_transitioning = true
	var root: Window = get_tree().root
	root.gui_disable_input = true
	_fade.mouse_filter = Control.MOUSE_FILTER_STOP
	await _fade_to(1.0)
	get_tree().paused = false
	var error: Error = get_tree().change_scene_to_file(path)
	if error != OK:
		push_error("Cannot open scene %s: %s" % [path, error_string(error)])
	await get_tree().scene_changed
	# A new river is built a piece per frame (WorldView): the screen stays dark meanwhile.
	var waited: int = 0
	while get_tree().get_node_count_in_group(&"world_loading") > 0 and waited < HOLD_FRAMES:
		await get_tree().process_frame
		waited += 1
	await _fade_to(0.0)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.gui_disable_input = false
	is_transitioning = false
	scene_changed.emit(path)


## Text of the toast on screen, "" when none is shown.
func toast_text() -> String:
	return _toast.current_text()


func quit_game() -> void:
	Settings.save()
	Save.save_game()
	Platform.backend.shutdown()
	get_tree().quit()


func _fade_to(alpha: float) -> void:
	var tween: Tween = create_tween()
	tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	var seconds: float = FADE_SECONDS * (0.5 if Juice.reduced_motion else 1.0)
	tween.tween_property(_fade, "modulate:a", alpha, seconds)
	await tween.finished
