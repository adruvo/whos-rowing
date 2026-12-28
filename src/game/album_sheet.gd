class_name AlbumSheet
extends SubViewport
## The page of the photo album as it is saved: up to six photographs glued on paper, what happened
## on them, and where it was. AlbumPage shows exactly this, and AlbumFile writes exactly this.

const SIZE: Vector2i = Vector2i(1920, 1080)
const PAPER: Color = Color("e6d3ae")
const LINES: Color = Color("d8c196")
const INK: Color = Color("3c3128")
const CARD: Color = Color("fdf9ef")
const TILTS: PackedFloat32Array = [-0.022, 0.014, -0.012, 0.018, -0.016, 0.021]
## Per number of pictures: columns, and the width of a picture.
const PLANS: Array[Vector2i] = [
	Vector2i(1, 1000), Vector2i(2, 820), Vector2i(3, 560), Vector2i(2, 540), Vector2i(3, 540)
]
const HEAD: float = 108.0
const FOOT: float = 14.0
const CAPTION: float = 74.0

var _root: Control = Control.new()


## pictures and captions go together. title: what the voyage was.
func setup(
	pictures: Array[Texture2D], captions: PackedStringArray, title: String, look: Theme = null
) -> void:
	size = SIZE
	disable_3d = true
	handle_input_locally = false
	render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_root.theme = look
	_root.size = SIZE
	add_child(_root)
	var back: ColorRect = ColorRect.new()
	back.color = PAPER
	back.size = SIZE
	_root.add_child(back)
	for line: int in 14:
		var rule: ColorRect = ColorRect.new()
		rule.color = LINES
		rule.position = Vector2(0.0, 74.0 * float(line + 1))
		rule.size = Vector2(SIZE.x, 2.0)
		_root.add_child(rule)
	var head: Label = _write(title, &"HeaderLabel", Rect2(60.0, 14.0, 1180.0, 90.0))
	head.name = "Title"
	head.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var game: Label = _write(
		tr("GAME_TITLE").replace("\n", " "), &"BigLabel", Rect2(1240.0, 24.0, 620.0, 70.0)
	)
	game.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var plan: Vector2i = PLANS[clampi(pictures.size(), 1, PLANS.size()) - 1]
	var extent: Vector2 = Vector2(plan.y, float(plan.y) * 0.75)
	if pictures.size() > 3:
		extent = Vector2(480.0, 360.0)
	var rows: int = ceili(float(pictures.size()) / float(plan.x))
	for index: int in pictures.size():
		var row: int = index / plan.x
		var here: int = mini(pictures.size() - row * plan.x, plan.x)
		var at: Vector2 = Vector2(
			SIZE.x * (float(index % plan.x) + 0.5) / float(plan.x),
			HEAD + (SIZE.y - HEAD - FOOT) * (float(row) + 0.5) / float(rows)
		)
		if here < plan.x:
			at.x = SIZE.x * (float(index % plan.x) + 0.5) / float(here)
		_glue(pictures[index], captions[index], at, extent, index)


func _glue(picture: Texture2D, caption: String, at: Vector2, extent: Vector2, index: int) -> void:
	var card: PanelContainer = PanelContainer.new()
	card.name = "Card%d" % index
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = CARD
	box.set_corner_radius_all(3)
	box.set_content_margin_all(12.0)
	box.content_margin_bottom = 2.0
	box.shadow_color = Color(0.0, 0.0, 0.0, 0.3)
	box.shadow_size = 10
	box.shadow_offset = Vector2(0.0, 5.0)
	card.add_theme_stylebox_override("panel", box)
	card.size = extent + Vector2(24.0, 14.0 + CAPTION)
	card.position = at - card.size * 0.5
	card.pivot_offset = card.size * 0.5
	card.rotation = TILTS[index % TILTS.size()]
	_root.add_child(card)
	var rows: VBoxContainer = VBoxContainer.new()
	rows.add_theme_constant_override("separation", 0)
	card.add_child(rows)
	var view: TextureRect = TextureRect.new()
	view.texture = picture
	view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	view.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	view.custom_minimum_size = extent
	rows.add_child(view)
	var text: Label = Label.new()
	text.name = "Caption"
	text.theme_type_variation = &"SectionLabel"
	text.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	text.text = caption
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	text.custom_minimum_size = Vector2(extent.x, CAPTION)
	text.add_theme_constant_override("line_spacing", -6)
	text.add_theme_color_override("font_color", INK)
	text.add_theme_constant_override("outline_size", 0)
	rows.add_child(text)


func _write(text: String, look: StringName, place: Rect2) -> Label:
	var label: Label = Label.new()
	label.theme_type_variation = look
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	label.text = text
	label.position = place.position
	label.size = place.size
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_color_override("font_color", INK)
	label.add_theme_constant_override("outline_size", 0)
	_root.add_child(label)
	return label
