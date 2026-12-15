class_name LoadCurtain
extends CanvasLayer
## Covers the game while a leg nobody built ahead is built a piece per frame (WorldView),
## then lifts. The sim waits meanwhile, so nobody starts rowing blind.

## Above the HUD and the panels, below the scene fade and the toasts of SceneRouter.
const LAYER: int = 90
const LIFT_SPEED: float = 4.0

var _cover: ColorRect = ColorRect.new()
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


## loading: the world is still building. Down at once, up in a quarter of a second.
func follow(loading: bool, delta: float) -> void:
	if loading:
		_cover.modulate.a = 1.0
	else:
		var speed: float = LIFT_SPEED if not Juice.reduced_motion else LIFT_SPEED * 8.0
		_cover.modulate.a = move_toward(_cover.modulate.a, 0.0, delta * speed)
	_cover.visible = _cover.modulate.a > 0.0


func is_down() -> bool:
	return _cover.visible
