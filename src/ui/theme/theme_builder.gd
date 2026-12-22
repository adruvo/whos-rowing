class_name ThemeBuilder
extends RefCounted
## Builds the UI theme in code. tools/build_theme.gd saves the result to main_theme.tres,
## which the project uses as its default theme. Edit here, rebuild, commit both.

const FONT_PATH: String = "res://assets/fonts/Outfit-Variable.ttf"
const DISPLAY_FONT_PATH: String = "res://assets/fonts/TitanOne-Regular.ttf"
const PANEL_PATH: String = "res://assets/art/panel.png"
const BOARD_PATH: String = "res://assets/art/board.png"
const FONT_SIZE: int = 30
const FONT_SIZE_SMALL: int = 26
const FONT_SIZE_BUTTON: int = 32
const FONT_SIZE_HEADER: int = 60
const FONT_SIZE_TITLE: int = 150
const RADIUS: int = 16


static func build() -> Theme:
	var theme: Theme = Theme.new()
	var regular: Font = _font(400)
	var medium: Font = _font(550)
	var bold: Font = _font(750)
	theme.default_font = regular
	theme.default_font_size = FONT_SIZE
	var display: Font = load(DISPLAY_FONT_PATH)
	_labels(theme, medium, display)
	_buttons(theme, display)
	_panels(theme)
	_sliders(theme)
	_switches(theme)
	_scrolling(theme)
	return theme


static func _font(weight: int) -> FontVariation:
	var font: FontVariation = FontVariation.new()
	var base: Font = load(FONT_PATH)
	font.base_font = base
	var tag: int = TextServerManager.get_primary_interface().name_to_tag("wght")
	font.variation_opentype = {tag: weight}
	return font


static func _labels(theme: Theme, medium: Font, bold: Font) -> void:
	theme.set_color("font_color", "Label", Palette.TEXT)
	_label_variation(theme, "TitleLabel", bold, FONT_SIZE_TITLE, Palette.TEXT)
	_label_variation(theme, "HeaderLabel", bold, FONT_SIZE_HEADER, Palette.TEXT)
	_label_variation(theme, "SectionLabel", medium, FONT_SIZE_SMALL, Palette.ACCENT)
	_label_variation(theme, "DimLabel", theme.default_font, FONT_SIZE_SMALL, Palette.TEXT_DIM)
	_label_variation(theme, "AccentLabel", medium, 34, Palette.ACCENT)
	_label_variation(theme, "KeycapLabel", medium, 24, Palette.TEXT)
	_label_variation(theme, "ScoreLabel", bold, 64, Palette.TEXT)
	_label_variation(theme, "PopLabel", bold, 38, Palette.ACCENT)
	_label_variation(theme, "BigLabel", bold, 40, Palette.TEXT)
	for type: String in ["TitleLabel", "HeaderLabel", "ScoreLabel", "PopLabel", "BigLabel"]:
		theme.set_color("font_outline_color", type, Palette.BACKGROUND_DEEP)
		theme.set_constant("outline_size", type, 14)
	theme.set_color("font_shadow_color", "TitleLabel", Color(0.0, 0.0, 0.0, 0.35))
	theme.set_constant("shadow_offset_y", "TitleLabel", 10)
	theme.set_constant("shadow_outline_size", "TitleLabel", 14)


static func _label_variation(
	theme: Theme, type: String, font: Font, size: int, color: Color
) -> void:
	theme.set_type_variation(type, "Label")
	theme.set_font("font", type, font)
	theme.set_font_size("font_size", type, size)
	theme.set_color("font_color", type, color)


static func _buttons(theme: Theme, font: Font) -> void:
	theme.set_font("font", "Button", font)
	theme.set_font_size("font_size", "Button", FONT_SIZE_BUTTON)
	theme.set_color("font_color", "Button", Palette.TEXT)
	theme.set_color("font_hover_color", "Button", Color.WHITE)
	theme.set_color("font_focus_color", "Button", Color.WHITE)
	theme.set_color("font_pressed_color", "Button", Palette.ACCENT_TEXT)
	theme.set_color("font_hover_pressed_color", "Button", Palette.ACCENT_TEXT)
	theme.set_color("font_disabled_color", "Button", Palette.TEXT_DIM.darkened(0.3))
	var normal: StyleBoxFlat = _box(Palette.SURFACE_RAISED, Palette.OUTLINE, 2)
	normal.border_width_bottom = 7
	theme.set_stylebox("normal", "Button", normal)
	theme.set_stylebox("hover", "Button", _box(Palette.SURFACE_HOVER, Palette.OUTLINE_BRIGHT, 2))
	theme.set_stylebox("pressed", "Button", _box(Palette.ACCENT, Palette.ACCENT_BRIGHT, 2))
	theme.set_stylebox("disabled", "Button", _box(Palette.SURFACE, Palette.SURFACE_RAISED, 2))
	theme.set_stylebox("focus", "Button", _focus_ring(Palette.ACCENT))

	theme.set_type_variation("PrimaryButton", "Button")
	theme.set_color("font_color", "PrimaryButton", Palette.ACCENT_TEXT)
	theme.set_color("font_hover_color", "PrimaryButton", Palette.ACCENT_TEXT)
	theme.set_color("font_focus_color", "PrimaryButton", Palette.ACCENT_TEXT)
	theme.set_color("font_pressed_color", "PrimaryButton", Palette.ACCENT_TEXT)
	var primary: StyleBoxFlat = _box(Palette.ACCENT, Color("d9952a"), 2)
	primary.border_width_bottom = 7
	theme.set_stylebox("normal", "PrimaryButton", primary)
	var primary_hover: StyleBoxFlat = _box(Palette.ACCENT_BRIGHT, Palette.ACCENT_BRIGHT, 2)
	theme.set_stylebox("hover", "PrimaryButton", primary_hover)
	var primary_pressed: StyleBoxFlat = _box(Palette.ACCENT.darkened(0.15), Palette.ACCENT, 2)
	theme.set_stylebox("pressed", "PrimaryButton", primary_pressed)
	theme.set_stylebox("focus", "PrimaryButton", _focus_ring(Color.WHITE))

	theme.set_type_variation("SmallButton", "Button")
	theme.set_font_size("font_size", "SmallButton", FONT_SIZE_SMALL)
	for state: String in ["normal", "hover", "pressed", "disabled"]:
		var small: StyleBoxFlat = theme.get_stylebox(state, "Button").duplicate()
		small.set_corner_radius_all(12)
		small.content_margin_left = 20.0
		small.content_margin_right = 20.0
		small.content_margin_top = 8.0
		small.content_margin_bottom = 8.0
		theme.set_stylebox(state, "SmallButton", small)
	var small_focus: StyleBoxFlat = _focus_ring(Palette.ACCENT)
	small_focus.set_corner_radius_all(15)
	theme.set_stylebox("focus", "SmallButton", small_focus)


static func _panels(theme: Theme) -> void:
	# Painted planks in a frame of rope with brass corners (tools/bake_art.py).
	var panel: StyleBoxTexture = _wood(PANEL_PATH, 64.0)
	panel.set_content_margin_all(62.0)
	theme.set_stylebox("panel", "PanelContainer", panel)

	var row: StyleBoxFlat = _box(Color(Palette.SURFACE_RAISED, 0.55), Color.TRANSPARENT, 0)
	row.set_corner_radius_all(14)
	row.content_margin_left = 28.0
	row.content_margin_right = 20.0
	row.content_margin_top = 10.0
	row.content_margin_bottom = 10.0
	theme.set_type_variation("RowPanel", "PanelContainer")
	theme.set_stylebox("panel", "RowPanel", row)

	var keycap: StyleBoxFlat = _box(Palette.SURFACE_RAISED, Palette.OUTLINE_BRIGHT, 2)
	keycap.set_corner_radius_all(9)
	keycap.border_width_bottom = 5
	keycap.content_margin_left = 14.0
	keycap.content_margin_right = 14.0
	keycap.content_margin_top = 3.0
	keycap.content_margin_bottom = 4.0
	theme.set_type_variation("KeycapPanel", "PanelContainer")
	theme.set_stylebox("panel", "KeycapPanel", keycap)

	var toast: StyleBoxFlat = _box(Palette.SURFACE_RAISED, Palette.ACCENT, 2)
	toast.set_corner_radius_all(18)
	toast.content_margin_left = 36.0
	toast.content_margin_right = 36.0
	toast.content_margin_top = 18.0
	toast.content_margin_bottom = 18.0
	toast.shadow_color = Color(0.0, 0.0, 0.0, 0.4)
	toast.shadow_size = 20
	theme.set_type_variation("ToastPanel", "PanelContainer")
	theme.set_stylebox("panel", "ToastPanel", toast)

	var hud: StyleBoxTexture = _wood(BOARD_PATH, 26.0)
	hud.content_margin_left = 24.0
	hud.content_margin_right = 24.0
	hud.content_margin_top = 10.0
	hud.content_margin_bottom = 10.0
	theme.set_type_variation("HudPanel", "PanelContainer")
	theme.set_stylebox("panel", "HudPanel", hud)

	var badge: StyleBoxFlat = _box(Color(Palette.ACCENT, 0.16), Palette.ACCENT, 2)
	badge.set_corner_radius_all(10)
	badge.content_margin_left = 16.0
	badge.content_margin_right = 16.0
	badge.content_margin_top = 2.0
	badge.content_margin_bottom = 2.0
	theme.set_type_variation("BadgePanel", "PanelContainer")
	theme.set_stylebox("panel", "BadgePanel", badge)

	# Cards of a list that takes focus (the logbook): the focused one gets the accent rim.
	for focused: bool in [false, true]:
		var rim: Color = Palette.ACCENT if focused else Color(Palette.OUTLINE, 0.5)
		var card: StyleBoxFlat = _box(Color(Palette.BACKGROUND_DEEP, 0.72), rim, 3)
		card.set_corner_radius_all(16)
		card.content_margin_left = 22.0
		card.content_margin_right = 22.0
		card.content_margin_top = 10.0
		card.content_margin_bottom = 12.0
		var card_name: String = "CardFocusPanel" if focused else "CardPanel"
		theme.set_type_variation(card_name, "PanelContainer")
		theme.set_stylebox("panel", card_name, card)

	var line: StyleBoxLine = StyleBoxLine.new()
	line.color = Palette.OUTLINE
	line.thickness = 2
	theme.set_stylebox("separator", "HSeparator", line)
	theme.set_constant("separation", "HSeparator", 24)
	theme.set_constant("separation", "VBoxContainer", 14)
	theme.set_constant("separation", "HBoxContainer", 16)


static func _wood(path: String, corner: float) -> StyleBoxTexture:
	var box: StyleBoxTexture = StyleBoxTexture.new()
	var picture: Texture2D = load(path)
	box.texture = picture
	box.set_texture_margin_all(corner)
	box.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT
	box.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT
	return box


static func _sliders(theme: Theme) -> void:
	var track: StyleBoxFlat = _bar(Palette.OUTLINE, 10)
	theme.set_stylebox("slider", "HSlider", track)
	theme.set_stylebox("grabber_area", "HSlider", _bar(Palette.TEXT_DIM, 10))
	theme.set_stylebox("grabber_area_highlight", "HSlider", _bar(Palette.ACCENT, 10))
	theme.set_icon("grabber", "HSlider", ThemeIcons.knob(34, Palette.TEXT, Palette.SURFACE))
	var hot: Texture2D = ThemeIcons.knob(40, Palette.ACCENT, Color.WHITE)
	theme.set_icon("grabber_highlight", "HSlider", hot)
	theme.set_icon(
		"grabber_disabled", "HSlider", ThemeIcons.knob(34, Palette.OUTLINE, Palette.SURFACE)
	)


static func _switches(theme: Theme) -> void:
	var on: Texture2D = ThemeIcons.switch(true, Palette.ACCENT, Palette.ACCENT_TEXT)
	var off: Texture2D = ThemeIcons.switch(false, Palette.OUTLINE, Palette.TEXT_DIM)
	for name: String in ["checked", "checked_mirrored", "checked_disabled"]:
		theme.set_icon(name, "CheckButton", on)
	for name: String in ["unchecked", "unchecked_mirrored", "unchecked_disabled"]:
		theme.set_icon(name, "CheckButton", off)
	var empty: StyleBoxEmpty = StyleBoxEmpty.new()
	empty.set_content_margin_all(6.0)
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		theme.set_stylebox(state, "CheckButton", empty)
	var ring: StyleBoxFlat = _focus_ring(Palette.ACCENT)
	ring.set_corner_radius_all(24)
	ring.set_expand_margin_all(2.0)
	theme.set_stylebox("focus", "CheckButton", ring)
	theme.set_color("font_pressed_color", "CheckButton", Palette.TEXT)
	theme.set_color("font_hover_pressed_color", "CheckButton", Palette.TEXT)


static func _scrolling(theme: Theme) -> void:
	var back: StyleBoxFlat = _bar(Color(Palette.OUTLINE, 0.35), 8)
	back.content_margin_left = 4.0
	back.content_margin_right = 4.0
	theme.set_stylebox("scroll", "VScrollBar", back)
	theme.set_stylebox("grabber", "VScrollBar", _bar(Palette.OUTLINE_BRIGHT, 8))
	theme.set_stylebox("grabber_highlight", "VScrollBar", _bar(Palette.TEXT_DIM, 8))
	theme.set_stylebox("grabber_pressed", "VScrollBar", _bar(Palette.ACCENT, 8))


static func _box(fill: Color, border: Color, border_width: int) -> StyleBoxFlat:
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = border
	box.set_border_width_all(border_width)
	box.set_corner_radius_all(RADIUS)
	box.content_margin_left = 36.0
	box.content_margin_right = 36.0
	box.content_margin_top = 16.0
	box.content_margin_bottom = 16.0
	box.anti_aliasing_size = 1.5
	return box


static func _focus_ring(color: Color) -> StyleBoxFlat:
	var ring: StyleBoxFlat = StyleBoxFlat.new()
	ring.draw_center = false
	ring.border_color = color
	ring.set_border_width_all(4)
	ring.set_corner_radius_all(RADIUS + 6)
	ring.set_expand_margin_all(7.0)
	ring.anti_aliasing_size = 1.5
	return ring


static func _bar(color: Color, height: int) -> StyleBoxFlat:
	var bar: StyleBoxFlat = StyleBoxFlat.new()
	bar.bg_color = color
	bar.set_corner_radius_all(height / 2)
	bar.content_margin_top = float(height) * 0.5
	bar.content_margin_bottom = float(height) * 0.5
	return bar
