class_name LogbookScreen
extends MenuModal
## Forty entries a crew can earn, two columns, with how far each one is. Entries come from the
## lifetime stats in the save (AchievementDefs), so the list is the same with or without Steam.
## In the demo the entries only the full game can earn stand last and say so.

const COLUMNS: int = 2

var _scroll: ScrollContainer


func _ready() -> void:
	name = "LogbookScreen"
	frame("MENU_LOG_TITLE", 1500.0)
	var stats: Dictionary = SaveProfile.stats(Save.data)
	var full: bool = Platform.entitlements.is_full_game()
	var done: int = AchievementDefs.unlocked(stats).size()
	var count: Label = add_text(
		tr("MENU_LOG_COUNT").format({"done": done, "total": AchievementDefs.count()}),
		"SectionLabel",
		false
	)
	count.name = "Count"
	_scroll = ScrollContainer.new()
	_scroll.name = "Scroll"
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.custom_minimum_size = Vector2(0.0, 560.0)
	_scroll.follow_focus = true
	column.add_child(_scroll)
	var grid: GridContainer = GridContainer.new()
	grid.name = "Grid"
	grid.columns = COLUMNS
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 10)
	_scroll.add_child(grid)
	var first: Control = null
	for id: String in _ordered(stats, full):
		var card: Control = _card(id, stats, _beyond(id, stats, full))
		grid.add_child(card)
		first = card if first == null else first
	var back: Button = add_button("COMMON_BACK", false)
	back.name = "Back"
	back.pressed.connect(close)
	finish()
	UiOverlay.focus(first if first != null else back)


## The panel height follows the screen: the list scrolls, the buttons stay in view.
func _process(_delta: float) -> void:
	var room: float = get_viewport_rect().size.y - 430.0
	_scroll.custom_minimum_size.y = clampf(room, 300.0, 720.0)


## Not earned and out of reach of the demo.
static func _beyond(id: String, stats: Dictionary, full: bool) -> bool:
	return (
		not full
		and AchievementDefs.needs_full_game(id)
		and not AchievementDefs.is_unlocked(id, stats)
	)


## Earned entries first, then the closest ones, in the demo the full game ones last. A stable
## order for equal progress.
static func _ordered(stats: Dictionary, full: bool = true) -> PackedStringArray:
	var ids: Array = Array(AchievementDefs.IDS)
	var order: Dictionary = {}
	for index: int in ids.size():
		var id: String = ids[index]
		var part: float = (
			float(AchievementDefs.progress(id, stats)) / float(AchievementDefs.goal(id))
		)
		if _beyond(id, stats, full):
			part = -1.0
		order[id] = Vector2(-part, float(index))
	ids.sort_custom(
		func(a: String, b: String) -> bool:
			var left: Vector2 = order[a]
			var right: Vector2 = order[b]
			return left.x < right.x or (left.x == right.x and left.y < right.y)
	)
	return PackedStringArray(ids)


func _card(id: String, stats: Dictionary, beyond: bool) -> Control:
	var done: bool = AchievementDefs.is_unlocked(id, stats)
	var card: PanelContainer = PanelContainer.new()
	card.name = id
	card.theme_type_variation = &"CardPanel"
	card.focus_mode = Control.FOCUS_ALL
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.custom_minimum_size = Vector2(700.0, 0.0)
	card.focus_entered.connect(func() -> void: card.theme_type_variation = &"CardFocusPanel")
	card.focus_exited.connect(func() -> void: card.theme_type_variation = &"CardPanel")
	var goal: int = AchievementDefs.goal(id)
	var progress: int = mini(AchievementDefs.progress(id, stats), goal)
	var line: HBoxContainer = HBoxContainer.new()
	line.add_theme_constant_override("separation", 16)
	card.add_child(line)
	line.add_child(
		MedalBadge.create(
			float(progress) / float(maxi(goal, 1)) if not beyond else 0.0,
			AchievementDefs.IDS.find(id)
		)
	)
	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", 2)
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(box)
	var top: HBoxContainer = HBoxContainer.new()
	box.add_child(top)
	var title: Label = Label.new()
	title.text = AchievementDefs.name_key(id)
	title.theme_type_variation = &"AccentLabel" if done else &""
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title)
	var mark: Label = Label.new()
	mark.name = "Mark"
	mark.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	mark.theme_type_variation = &"AccentLabel" if done else &"DimLabel"
	mark.text = tr("MENU_LOG_EARNED") if done else "%d / %d" % [progress, goal]
	if beyond:
		mark.text = tr("MENU_LOG_FULL_GAME")
	top.add_child(mark)
	var text: Label = Label.new()
	text.text = AchievementDefs.description_key(id)
	text.theme_type_variation = &"DimLabel"
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(text)
	if not beyond:
		box.add_child(_bar(float(progress) / float(maxi(goal, 1)), done))
	if done:
		card.self_modulate = Color(1.0, 0.93, 0.75)
	elif beyond:
		card.modulate = Color(1.0, 1.0, 1.0, 0.55)
	else:
		card.modulate = Color(1.0, 1.0, 1.0, 0.78)
	return card


## How far an entry is, as a thin bar: gold when earned, pale blue on the way.
static func _bar(part: float, done: bool) -> Control:
	var bar: Control = Control.new()
	bar.name = "Bar"
	bar.custom_minimum_size = Vector2(0.0, 8.0)
	var track: ColorRect = ColorRect.new()
	track.color = Palette.BACKGROUND_DEEP
	track.anchor_right = 1.0
	track.anchor_bottom = 1.0
	bar.add_child(track)
	var fill: ColorRect = ColorRect.new()
	fill.name = "Fill"
	fill.color = Palette.ACCENT if done else Palette.OUTLINE_BRIGHT
	fill.anchor_right = clampf(part, 0.0, 1.0)
	fill.anchor_bottom = 1.0
	bar.add_child(fill)
	return bar
