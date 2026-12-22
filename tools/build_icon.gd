extends SceneTree
## Draws the app icon in code (tools/icon_art.gd) and writes it into assets/icon: icon.png for
## the exe, the window and the taskbar, and out/icon_sizes.png with the small sizes to look at.
## Needs a real window (it renders): tools\build_icon.cmd

const ART: String = "res://tools/icon_art.gd"
const OUT: String = "res://assets/icon"
const LAYER: int = 2048
const SIZES: PackedInt32Array = [256, 128, 64, 48, 32, 16]

var _frame: int = 0
var _back: SubViewport
var _front: SubViewport


func _init() -> void:
	var script: GDScript = load(ART)
	var art: Object = script.new()
	_back = _layer(art.call("background", LAYER), false)
	_front = _layer(art.call("foreground", LAYER), true)


func _process(_delta: float) -> bool:
	_frame += 1
	if _frame < 8:
		return false
	var whole: Image = _read(_back)
	whole.blend_rect(_read(_front), Rect2i(0, 0, LAYER, LAYER), Vector2i.ZERO)
	_cut_corners(whole)
	_save(whole, 512, "icon")
	var strip: Image = Image.create_empty(600, 270, false, Image.FORMAT_RGBA8)
	strip.fill(Color("2b2b2b"))
	var x: int = 6
	for size: int in SIZES:
		var small: Image = whole.duplicate()
		small.resize(size, size, Image.INTERPOLATE_LANCZOS)
		strip.blend_rect(small, Rect2i(0, 0, size, size), Vector2i(x, 6))
		x += size + 8
	strip.save_png("res://out/icon_sizes.png")
	print("Icon written to %s" % OUT)
	return true


## A tile with round corners, like the other icons on a desktop.
func _cut_corners(image: Image) -> void:
	var side: float = float(LAYER)
	var radius: float = side * 0.2
	for y: int in LAYER:
		for x: int in LAYER:
			var dx: float = maxf(radius - minf(float(x), side - float(x)), 0.0)
			var dy: float = maxf(radius - minf(float(y), side - float(y)), 0.0)
			if dx > 0.0 and dy > 0.0 and dx * dx + dy * dy > radius * radius:
				image.set_pixel(x, y, Color(0.0, 0.0, 0.0, 0.0))


func _layer(content: Variant, transparent: bool) -> SubViewport:
	var viewport: SubViewport = SubViewport.new()
	viewport.size = Vector2i(LAYER, LAYER)
	viewport.own_world_3d = true
	viewport.transparent_bg = transparent
	viewport.msaa_3d = Viewport.MSAA_4X
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	if content is Node:
		var node: Node = content
		viewport.add_child(node)
	return viewport


func _read(viewport: SubViewport) -> Image:
	var image: Image = viewport.get_texture().get_image()
	image.convert(Image.FORMAT_RGBA8)
	return image


func _save(source: Image, size: int, file: String) -> void:
	var image: Image = source.duplicate()
	if image.get_width() != size:
		image.resize(size, size, Image.INTERPOLATE_LANCZOS)
	image.save_png("%s/%s.png" % [OUT, file])
