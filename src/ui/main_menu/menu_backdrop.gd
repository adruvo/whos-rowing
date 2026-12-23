class_name MenuBackdrop
extends Control
## Behind the menu: a picture of the river at first, the living river (MenuRiver) as soon as it
## is loaded, built and drawn. The menu in front of it works from the first frame.

## The scripts behind the buttons are loaded too (MenuDoors): the first press waits for nothing.
signal rooms_ready

## Needs nearly every script and shader of the game, so a thread loads it.
const RIVER: String = "res://src/ui/main_menu/menu_river.gd"
## The menu slides in first: loading on a thread still costs a long frame now and then.
const HOLD_SECONDS: float = 0.12
## A picture of this river, taken from the game (tools/build_splash.gd).
const START: Texture2D = preload("res://assets/art/start.webp")

## What a thread loaded ahead for the buttons, kept so it stays in memory.
static var _warm: Array[Resource] = []

var _river: MenuLive
var _cover: TextureRect = TextureRect.new()
var _shade: TextureRect = TextureRect.new()
var _age: float = 0.0
var _is_asked: bool = false
var _left: PackedStringArray = [MenuDoors.ROOMS, SceneRouter.GAME]


func _ready() -> void:
	BootClock.mark("menu scene loaded")
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cover.texture = START
	_cover.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_cover.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_cover.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_cover)
	# Shade under the menu column so the buttons read on bright sand.
	var gradient: Gradient = Gradient.new()
	gradient.set_color(0, Color(Palette.BACKGROUND_DEEP, 0.82))
	gradient.set_color(1, Color(Palette.BACKGROUND_DEEP, 0.0))
	var texture: GradientTexture2D = GradientTexture2D.new()
	texture.gradient = gradient
	texture.width = 64
	texture.height = 4
	_shade.texture = texture
	_shade.stretch_mode = TextureRect.STRETCH_SCALE
	_shade.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	_shade.anchor_right = 0.62
	_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_shade)


func _process(delta: float) -> void:
	if _age <= 0.0:
		BootClock.mark("menu drawn and awake")
	_age += delta
	if _river == null:
		_load_river()
	elif not _left.is_empty():
		_warm_up(_left[0])
	if _river != null and _river.is_shown and _cover.visible:
		if _cover.modulate.a >= 1.0:
			BootClock.mark("live river")
			Audio.make_sounds()
		var speed: float = 3.0 if not Juice.reduced_motion else 30.0
		_cover.modulate.a = move_toward(_cover.modulate.a, 0.0, delta * speed)
		_cover.visible = _cover.modulate.a > 0.0


## For the tool that takes the picture of the start.
func show_shade(shown: bool) -> void:
	_shade.visible = shown


## True while the picture still hides part of the river.
func is_covered() -> bool:
	return _cover.visible


func set_hat(hat: String) -> void:
	if _river != null:
		_river.set_hat(hat)


func _load_river() -> void:
	if not _is_asked:
		if _age > HOLD_SECONDS or ResourceLoader.has_cached(RIVER):
			_is_asked = ResourceLoader.load_threaded_request(RIVER) == OK
		return
	if ResourceLoader.load_threaded_get_status(RIVER) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		return
	BootClock.mark("river loaded")
	var script: GDScript = ResourceLoader.load_threaded_get(RIVER)
	_river = script.new()
	_river.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_river)
	move_child(_river, 0)


## One after another behind the river: what the first press of a button needs.
func _warm_up(path: String) -> void:
	match ResourceLoader.load_threaded_get_status(path):
		ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			ResourceLoader.load_threaded_request(path)
			return
		ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			return
	_warm.append(ResourceLoader.load_threaded_get(path))
	_left.remove_at(0)
	if path == MenuDoors.ROOMS:
		rooms_ready.emit()
