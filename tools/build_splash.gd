extends Node
## Takes the pictures of the start from the game itself: the river of the menu without a word
## on it (assets/art/start.webp, shown while the live river is built) and the same with the
## shade and the title (assets/icon/splash.png, the first thing the engine shows).
##
## Run: tools\build_splash.cmd, then look at both.

const SIZE: Vector2i = Vector2i(1920, 1080)
## Seconds on the river before the picture is taken.
const MOMENT: float = 2.5

var argument: String = ""


func _ready() -> void:
	Settings.use_path("user://splash_settings.cfg")
	Save.use_path("user://splash_save.json")
	Settings.set_language("en")
	Settings.set_welcomed()
	Settings.set_graphics(SettingsData.Graphics.HIGH)
	get_window().size = SIZE
	await get_tree().process_frame
	var menu: Node = get_tree().current_scene
	var backdrop: MenuBackdrop = menu.get_node("Backdrop")
	while backdrop.is_covered():
		await get_tree().process_frame
	var wait: float = argument.to_float() if argument.contains(".") else MOMENT
	await get_tree().create_timer(wait).timeout
	for found: Node in menu.find_children("*", "Control", true, false):
		var control: Control = found
		if control.name != &"Title" and (control is Label or control is Button):
			control.modulate.a = 0.0
		if control is PanelContainer or control.name == &"Hints":
			control.modulate.a = 0.0
	get_tree().paused = true
	backdrop.process_mode = Node.PROCESS_MODE_PAUSABLE
	(await _shoot()).save_png("res://assets/icon/splash.png")
	(menu.get_node("%Content") as Control).visible = false
	backdrop.show_shade(false)
	await RenderingServer.frame_post_draw
	(await _shoot()).save_webp("res://assets/art/start.webp", true, 0.9)
	print("Splash written")
	get_tree().quit()


func _shoot() -> Image:
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var image: Image = get_viewport().get_texture().get_image()
	image.convert(Image.FORMAT_RGB8)
	return image
