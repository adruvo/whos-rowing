class_name LoadCurtain
extends CanvasLayer
## Covers the game while a leg nobody built ahead is built a piece per frame (WorldView),
## then lifts. The sim waits meanwhile, so nobody starts rowing blind. For a guest it stays down
## until the first picture of the leg has come. Also shows the line about things that stop the
## game, on top of everything: the captain may stand still while the boatyard is open.

## Above the HUD and the panels, below the scene fade and the toasts of SceneRouter.
const LAYER: int = 90
const LIFT_SPEED: float = 4.0
const PLATE_TOP: float = 170.0
## A guest who waits for its first picture reads why after so many seconds.
const WAIT_SECONDS: float = 1.0

var _cover: ColorRect = ColorRect.new()
var _plate: PanelContainer = PanelContainer.new()
var _words: Label = Label.new()
var _notice: String = ""
var _waited: float = 0.0
## Parts of the scene that join it a few frames later; freed here if the scene goes first.
var _held: Array[Node] = []


func _exit_tree() -> void:
	for part: Node in _held:
		if is_instance_valid(part) and part.get_parent() == null:
			part.free()
	_held.clear()


## Nodes the scene adds later: none of them may be left behind outside the tree.
func hold(parts: Array[Node]) -> void:
	_held = parts


func _ready() -> void:
	layer = LAYER
	_cover.color = Palette.BACKGROUND_DEEP
	_cover.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cover.visible = false
	add_child(_cover)
	_plate.theme_type_variation = &"HudPanel"
	# Above the boat, where the hints are: the crew rows on under it.
	_plate.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_plate.offset_top = PLATE_TOP
	_plate.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_plate.visible = false
	add_child(_plate)
	_words.theme_type_variation = &"BigLabel"
	_words.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_plate.add_child(_words)


## loading: the world is still building, blind: there is nothing to show yet. Down at once, up in
## a quarter of a second.
func follow(loading: bool, blind: bool, delta: float) -> void:
	_waited = _waited + delta if blind and not loading else 0.0
	_show_words()
	if loading or blind:
		_cover.modulate.a = 1.0
	else:
		var speed: float = LIFT_SPEED if not Juice.reduced_motion else LIFT_SPEED * 8.0
		_cover.modulate.a = move_toward(_cover.modulate.a, 0.0, delta * speed)
	_cover.visible = _cover.modulate.a > 0.0


func is_down() -> bool:
	return _cover.visible


## A calm line over the boat, for what happens to the connection. "" hides it.
func set_notice(text: String) -> void:
	_notice = text
	_show_words()


## The line that is on the screen now, "" for none.
func notice() -> String:
	return _words.text if _plate.visible else ""


func _show_words() -> void:
	var text: String = _notice
	if text.is_empty() and _waited > WAIT_SECONDS:
		text = tr("NET_WAITING_HOST")
	if text == notice():
		return
	_words.text = text
	_plate.offset_left = 0.0
	_plate.offset_right = 0.0
	_plate.visible = not text.is_empty()
