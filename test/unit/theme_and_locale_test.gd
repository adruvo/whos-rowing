extends GdUnitTestSuite

const MIN_FONT_SIZE: int = 24


func after_test() -> void:
	Palette.color_safe = false


func _csv_rows() -> Array[PackedStringArray]:
	var rows: Array[PackedStringArray] = []
	var file: FileAccess = FileAccess.open("res://locale/strings.csv", FileAccess.READ)
	while not file.eof_reached():
		var row: PackedStringArray = file.get_csv_line()
		if row.size() > 1:
			rows.append(row)
	return rows


func _source_text(dir_path: String) -> String:
	var text: String = ""
	for file: String in DirAccess.get_files_at(dir_path):
		if file.ends_with(".gd") or file.ends_with(".tscn"):
			text += FileAccess.get_file_as_string(dir_path.path_join(file))
	for dir: String in DirAccess.get_directories_at(dir_path):
		text += _source_text(dir_path.path_join(dir))
	return text


func test_palette_color_safe_variant_avoids_red_and_green() -> void:
	var normal_negative: Color = Palette.negative()
	Palette.color_safe = true
	assert_object(Palette.negative()).is_not_equal(normal_negative)
	assert_float(Palette.positive().b).is_greater(Palette.positive().r)
	assert_float(Palette.negative().b).is_less(0.2)
	assert_object(Palette.pickup()).is_equal(Palette.positive())


func test_text_colors_have_enough_contrast() -> void:
	assert_float(_contrast(Palette.TEXT, Palette.SURFACE)).is_greater(7.0)
	assert_float(_contrast(Palette.TEXT_DIM, Palette.SURFACE)).is_greater(4.5)
	assert_float(_contrast(Palette.ACCENT_TEXT, Palette.ACCENT)).is_greater(7.0)
	assert_float(_contrast(Palette.ACCENT, Palette.BACKGROUND)).is_greater(4.5)


func _contrast(a: Color, b: Color) -> float:
	var light: float = maxf(_luminance(a), _luminance(b))
	var dark: float = minf(_luminance(a), _luminance(b))
	return (light + 0.05) / (dark + 0.05)


## Relative luminance as WCAG defines it.
func _luminance(color: Color) -> float:
	var linear: Color = color.srgb_to_linear()
	return 0.2126 * linear.r + 0.7152 * linear.g + 0.0722 * linear.b


func test_theme_builder_defines_every_used_variation() -> void:
	var theme: Theme = ThemeBuilder.build()
	assert_object(theme.default_font).is_not_null()
	assert_int(theme.default_font_size).is_greater_equal(MIN_FONT_SIZE)
	var source: String = _source_text("res://src")
	var regex: RegEx = RegEx.create_from_string('theme_type_variation = &"(\\w+)"')
	var used: Dictionary[String, bool] = {}
	for found: RegExMatch in regex.search_all(source):
		used[found.get_string(1)] = true
	assert_int(used.size()).is_greater(5)
	for variation: String in used:
		assert_str(String(theme.get_type_variation_base(variation))).is_not_empty()


func test_theme_fonts_are_readable_on_steam_deck() -> void:
	# 1280x800 shows the 1920x1080 base at 2/3 size, so 24 px is 16 px on screen.
	var theme: Theme = ThemeBuilder.build()
	for type: String in theme.get_font_size_type_list():
		for item: String in theme.get_font_size_list(type):
			assert_int(theme.get_font_size(item, type)).is_greater_equal(MIN_FONT_SIZE)


func test_theme_has_visible_focus_states() -> void:
	var theme: Theme = ThemeBuilder.build()
	for type: String in ["Button", "PrimaryButton", "SmallButton", "CheckButton"]:
		var focus: StyleBoxFlat = theme.get_stylebox("focus", type)
		assert_int(focus.border_width_left).is_greater_equal(3)
		assert_bool(focus.draw_center).is_false()
	assert_object(theme.get_icon("grabber_highlight", "HSlider")).is_not_null()


func test_saved_theme_resource_matches_builder() -> void:
	var saved: Theme = load("res://src/ui/theme/main_theme.tres")
	var built: Theme = ThemeBuilder.build()
	assert_int(saved.default_font_size).is_equal(built.default_font_size)
	assert_array(Array(saved.get_type_list())).contains_exactly_in_any_order(
		Array(built.get_type_list())
	)
	var saved_button: StyleBoxFlat = saved.get_stylebox("normal", "Button")
	var built_button: StyleBoxFlat = built.get_stylebox("normal", "Button")
	assert_object(saved_button.bg_color).is_equal(built_button.bg_color)
	assert_str(str(ProjectSettings.get_setting("gui/theme/custom"))).is_equal(
		"res://src/ui/theme/main_theme.tres"
	)


func test_theme_icons() -> void:
	var knob: ImageTexture = ThemeIcons.knob(32, Color.WHITE, Color.BLACK)
	assert_object(knob.get_size()).is_equal(Vector2(32.0, 32.0))
	var knob_image: Image = knob.get_image()
	assert_float(knob_image.get_pixel(0, 0).a).is_equal(0.0)
	assert_float(knob_image.get_pixel(16, 16).a).is_equal(1.0)
	var on: Image = ThemeIcons.switch(true, Color.RED, Color.WHITE).get_image()
	var off: Image = ThemeIcons.switch(false, Color.RED, Color.WHITE).get_image()
	assert_object(on.get_size()).is_equal(ThemeIcons.SWITCH_SIZE)
	var right: Vector2i = Vector2i(ThemeIcons.SWITCH_SIZE.x - 22, 22)
	assert_object(on.get_pixelv(right)).is_equal(Color.WHITE)
	assert_object(off.get_pixelv(right)).is_equal(Color.RED)
	assert_float(off.get_pixel(0, 0).a).is_equal(0.0)


func test_font_license_is_shipped() -> void:
	assert_bool(FileAccess.file_exists("res://assets/fonts/OFL.txt")).is_true()
	assert_bool(FileAccess.file_exists(ThemeBuilder.FONT_PATH)).is_true()


func test_csv_has_en_and_sk_for_every_key() -> void:
	var rows: Array[PackedStringArray] = _csv_rows()
	assert_array(Array(rows[0])).is_equal(["keys", "en", "sk"])
	var seen: Dictionary[String, bool] = {}
	for index: int in range(1, rows.size()):
		var row: PackedStringArray = rows[index]
		assert_int(row.size()).is_equal(3)
		assert_str(row[1]).override_failure_message("missing en for " + row[0]).is_not_empty()
		assert_str(row[2]).override_failure_message("missing sk for " + row[0]).is_not_empty()
		assert_bool(seen.has(row[0])).override_failure_message("duplicate " + row[0]).is_false()
		seen[row[0]] = true
	assert_int(seen.size()).is_greater(50)


func test_every_key_used_in_code_is_translated() -> void:
	var keys: Dictionary[String, bool] = {}
	for row: PackedStringArray in _csv_rows():
		keys[row[0]] = true
	var prefixes: String = (
		"MENU|COMMON|QUIT|HINT|SETTINGS|ACTION|PAUSE|GAME|TOAST"
		+ "|HUD|DOCK|POP|RESULT|PANEL|SHOP|END|LOBBY|NET"
	)
	var regex: RegEx = RegEx.create_from_string('"((?:%s)_[A-Z0-9_]+)"' % prefixes)
	var found_keys: int = 0
	for found: RegExMatch in regex.search_all(_source_text("res://src")):
		var key: String = found.get_string(1)
		if key.ends_with("_"):
			continue
		found_keys += 1
		assert_bool(keys.has(key)).override_failure_message("not in strings.csv: " + key).is_true()
	assert_int(found_keys).is_greater(40)
	for action: StringName in Settings.REMAPPABLE_ACTIONS:
		assert_bool(keys.has("ACTION_" + String(action).to_upper())).is_true()


func test_translations_are_loaded_for_both_languages() -> void:
	var before: String = TranslationServer.get_locale()
	TranslationServer.set_locale("en")
	assert_str(tr("MENU_PLAY")).is_equal("Row solo")
	TranslationServer.set_locale("sk")
	assert_str(tr("MENU_PLAY")).is_equal("Veslovať sám")
	TranslationServer.set_locale(before)


func test_every_data_driven_key_is_translated() -> void:
	var keys: Dictionary[String, bool] = {}
	for row: PackedStringArray in _csv_rows():
		keys[row[0]] = true
	var wanted: PackedStringArray = PackedStringArray()
	for type: int in CrateDefs.count():
		wanted.append(CrateDefs.label_key(type))
	for river: int in RiverDefs.count():
		wanted.append(RiverDefs.name_key(river))
	for id: String in ShopCatalog.IDS:
		wanted.append(ShopCatalog.name_key(id))
		for level: int in maxi(ShopCatalog.max_level(id), 1):
			wanted.append(ShopCatalog.description_key(id, level))
	for id: String in HatDefs.IDS:
		wanted.append(HatDefs.name_key(id))
	for id: String in HullDefs.IDS:
		wanted.append(HullDefs.name_key(id))
		wanted.append(HullDefs.description_key(id))
	for level: int in DifficultyDefs.count():
		wanted.append(DifficultyDefs.name_key(level))
		wanted.append(DifficultyDefs.description_key(level))
	for twist: String in DailyDefs.TWISTS:
		wanted.append(DailyDefs.name_key(twist))
		wanted.append(DailyDefs.description_key(twist))
	for id: String in ContractDefs.IDS:
		wanted.append(ContractDefs.name_key(id))
		wanted.append(ContractDefs.description_key(id))
	for id: String in AchievementDefs.IDS:
		wanted.append(AchievementDefs.name_key(id))
		wanted.append(AchievementDefs.description_key(id))
	for key: String in wanted:
		assert_bool(keys.has(key)).override_failure_message("not in strings.csv: " + key).is_true()
