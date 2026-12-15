class_name LogbookScreen
extends MenuModal
## Forty entries a crew can earn, two columns, with how far each one is. Entries come from the
## lifetime stats in the save (AchievementDefs), so the list is the same with or without Steam.

const COLUMNS: int = 2

var _scroll: ScrollContainer


func _ready() -> void:
	name = "LogbookScreen"
	frame("MENU_LOG_TITLE", 1500.0)
	var stats: Dictionary = SaveProfile.stats(Save.data)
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
	for id: String in _ordered(stats):
		var card: Control = _card(id, stats)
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


## Earned entries first, then the closest ones. A stable order for equal progress.
static func _ordered(stats: Dictionary) -> PackedStringArray:
	var ids: Array = Array(AchievementDefs.IDS)
	var order: Dictionary = {}
	for index: int in ids.size():
		var id: String = ids[index]
		var part: float = (
			float(AchievementDefs.progress(id, stats)) / float(AchievementDefs.goal(id))
		)
		order[id] = Vector2(-part, float(index))
	ids.sort_custom(
		func(a: String, b: String) -> bool:
			var left: Vector2 = order[a]
			var right: Vector2 = order[b]
			return left.x < right.x or (left.x == right.x and left.y < right.y)
	)
	return PackedStringArray(ids)


func _card(id: String, stats: Dictionary) -> Control:
	var done: bool = AchievementDefs.is_unlocked(id, stats)
	var card: PanelContainer = PanelContainer.new()
	card.name = id
	card.theme_type_variation = &"CardPanel"
	card.focus_mode = Control.FOCUS_ALL
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.custom_minimum_size = Vector2(700.0, 0.0)
	card.focus_entered.connect(func() -> void: card.theme_type_variation = &"CardFocusPanel")
	card.focus_exited.connect(func() -> void: card.theme_type_variation = &"CardPanel")
	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", 2)
	card.add_child(box)
	var top: HBoxContainer = HBoxContainer.new()
	box.add_child(top)
	var title: Label = Label.new()
	title.text = AchievementDefs.name_key(id)
	title.theme_type_variation = &"AccentLabel" if done else &""
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title)
	var goal: int = AchievementDefs.goal(id)
	var mark: Label = Label.new()
	mark.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	mark.theme_type_variation = &"AccentLabel" if done else &"DimLabel"
	mark.text = "%d / %d" % [AchievementDefs.progress(id, stats), goal]
	top.add_child(mark)
	var text: Label = Label.new()
	text.text = AchievementDefs.description_key(id)
	text.theme_type_variation = &"DimLabel"
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(text)
	if not done:
		card.modulate = Color(1.0, 1.0, 1.0, 0.72)
	return card
