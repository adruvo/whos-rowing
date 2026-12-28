class_name AlbumPage
extends GamePanel
## The photo album at the end of a voyage: the best moments of the evening on one page, before
## anybody reads a number. One key writes the page as a picture into the own folder of pictures.

signal closed

const SAVE: StringName = &"save_photos"
const SHOWN: Vector2 = Vector2(1440.0, 810.0)
## An album with less than that is none.
const LEAST: int = 2

var sheet: AlbumSheet = AlbumSheet.new()
## Where the page was saved, "" before.
var saved_as: String = ""

var _save: Button
var _go_on: Button
var _said: Label
var _task: int = -1
var _path: String = ""
var _errors: PackedInt32Array = PackedInt32Array([OK])


func setup(pictures: Array[Texture2D], captions: PackedStringArray, title: String) -> void:
	name = "AlbumPage"
	_dim.color.a = 0.75
	column.add_theme_constant_override("separation", 12)
	add_child(sheet)
	sheet.setup(pictures, captions, title, ThemeDB.get_project_theme())
	var view: TextureRect = TextureRect.new()
	view.name = "Sheet"
	view.texture = sheet.get_texture()
	view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	view.stretch_mode = TextureRect.STRETCH_SCALE
	view.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	view.custom_minimum_size = SHOWN
	column.add_child(view)
	_said = add_label("ALBUM_ONLY_HERE", "DimLabel")
	_said.name = "Said"
	_said.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_said.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	column.add_child(row)
	_save = _button(row, "ALBUM_SAVE", "Save", false)
	_save.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_name_the_key()
	_save.pressed.connect(save)
	_go_on = _button(row, "COURT_GO_ON", "Continue", true)
	_go_on.pressed.connect(closed.emit)


func _ready() -> void:
	super()
	Events.input_device_changed.connect(func(_device: int) -> void: _name_the_key())
	UiOverlay.focus(_go_on)


func _button(row: Control, key: String, id: String, primary: bool) -> Button:
	var button: Button = add_button(key, primary)
	button.name = id
	button.reparent(row, false)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return button


func _name_the_key() -> void:
	_save.text = "%s  [%s]" % [tr("ALBUM_SAVE"), InputHints.glyph(SAVE)]


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(SAVE) and not event.is_echo():
		get_viewport().set_input_as_handled()
		save()


## Writing a picture takes longer than a frame: a thread does it.
func save() -> void:
	if _task >= 0 or not saved_as.is_empty():
		return
	_save.disabled = true
	var picture: Image = sheet.get_texture().get_image()
	_path = AlbumFile.fresh_path(Time.get_datetime_dict_from_system())
	Audio.play_sfx(&"shutter")
	_task = WorkerThreadPool.add_task(func() -> void: _errors[0] = AlbumFile.write(picture, _path))


func _process(delta: float) -> void:
	super(delta)
	if _task < 0 or not WorkerThreadPool.is_task_completed(_task):
		return
	_finish()


func _finish() -> void:
	WorkerThreadPool.wait_for_task_completion(_task)
	_task = -1
	_said.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	if _errors[0] != OK:
		_said.text = tr("ALBUM_FAILED").format({"place": _path.get_base_dir()})
		_save.disabled = false
		return
	saved_as = _path
	_said.theme_type_variation = &"AccentLabel"
	# The end of the path is enough to find it, and tells a stream no name of an account.
	var parts: PackedStringArray = _path.replace("\\", "/").split("/")
	_said.text = tr("ALBUM_SAVED").format({"place": "/".join(parts.slice(-3))})
	if _save.has_focus():
		UiOverlay.focus(_go_on)


func _exit_tree() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
