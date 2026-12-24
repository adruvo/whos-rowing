class_name ShopPanel
extends GamePanel
## The boatyard between legs: boat parts and silly add-ons for coins, then cast off. Shows
## a few parts that make sense now, the whole catalog opens with one button.

signal buy_pressed(id: String)
signal contract_pressed(id: String)
signal continue_pressed

## Size of the picture on a tall and on a low card.
const PICTURE: Vector2 = Vector2(150.0, 104.0)
const PICTURE_LOW: Vector2 = Vector2(76.0, 56.0)

var _coins: Label
var _buttons: Dictionary[String, Button] = {}
var _states: Dictionary[String, Label] = {}
## The price labels: dim when the part cannot be bought, so a yellow price means "you can".
var _prices: Dictionary[String, Label] = {}
var _contracts: Dictionary[String, ContractCard] = {}
var _continue: Button
var _description: Label
var _contract_box: VBoxContainer = VBoxContainer.new()
var _all: GridContainer
var _more: Button
## The part whose description is shown, and the levels the boat has.
var _described: String = ""
var _levels: Dictionary = {}
## What the accept button does with the thing that has the focus.
var _hints: HintBar
## Who of the crew bought what last, so a purchase is never silent.
var _news: Label
## The pictures of the parts, each a whole boat: one per frame after the panel is open. All 18 at
## once stopped a captain's game, and with it the crew's, for 0.2 s and far longer on a busy PC.
var _pictures: Array[Callable] = []


func setup(state: Dictionary) -> void:
	name = "ShopPanel"
	panel.custom_minimum_size = Vector2(1360.0, 0.0)
	var head: HBoxContainer = HBoxContainer.new()
	column.add_child(head)
	var title: Label = Label.new()
	title.theme_type_variation = &"HeaderLabel"
	title.text = "SHOP_TITLE"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	# The same gold disc as on the river: a bare number did not say it was money.
	head.add_theme_constant_override("separation", 14)
	head.add_child(Hud.coin_chip(Palette.ACCENT))
	_coins = Label.new()
	_coins.theme_type_variation = &"ScoreLabel"
	_coins.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_coins.name = "Coins"
	head.add_child(_coins)
	var upgrades: Dictionary = VoyageState.dictionary(state, "upgrades")
	var picks: PackedStringArray = ShopCatalog.picks(
		upgrades,
		VoyageState.number(state, "coins"),
		_missing_hull(state),
		VoyageState.number(state, "river"),
		BoatSpec.free_seats(VoyageState.number(state, "players"))
	)
	var shelf: GridContainer = _grid(2)
	for id: String in picks:
		shelf.add_child(_item(id, true))
	# Eighteen parts: three narrow columns keep the whole yard on a 1280x800 screen.
	_all = _grid(3)
	_all.visible = false
	for id: String in ShopCatalog.IDS:
		if not picks.has(id):
			_all.add_child(_item(id, false))
	_description = add_label("", "DimLabel")
	_description.visible = false
	_more = Button.new()
	_more.name = "More"
	_more.theme_type_variation = &"SmallButton"
	_more.text = "SHOP_MORE"
	_more.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_more.pressed.connect(show_all)
	column.add_child(_more)
	column.add_child(_contract_box)
	# The first boatyard of a voyage is enough to take in without a second list.
	if VoyageState.number(state, "leg") > 0 or VoyageState.number(state, "river") > 0:
		_build_contracts(VoyageState.strings(state, "offers"))
	_news = add_label("", "AccentLabel", false)
	_news.name = "News"
	_news.visible = false
	add_waiting()
	_continue = add_button("SHOP_CAST_OFF", true)
	_continue.name = "Continue"
	_continue.pressed.connect(_on_continue)
	_continue.focus_entered.connect(_hint.bind("HINT_SELECT"))
	_more.focus_entered.connect(_hint.bind("HINT_SELECT"))
	_hints = add_hints([&"ui_accept"], ["HINT_SELECT"])
	refresh(state)


func _ready() -> void:
	super()
	UiOverlay.focus(_continue)


func _process(delta: float) -> void:
	super(delta)
	if not _pictures.is_empty():
		var next: Callable = _pictures.pop_front()
		next.call()


func item_button(id: String) -> Button:
	return _buttons.get(id)


## Somebody else of the crew bought a part: say who and make the part jump.
func announce(text: String, id: String) -> void:
	_news.text = text
	_news.visible = true
	_news.pivot_offset = _news.size * 0.5
	Juice.punch(_news, 0.18, 0.3)
	var button: Button = _buttons.get(id)
	if button != null and button.is_visible_in_tree():
		button.pivot_offset = button.size * 0.5
		Juice.punch(button, 0.06, 0.3)


func news_text() -> String:
	return _news.text if _news.visible else ""


## The whole catalog instead of the few picks and the contracts.
func show_all() -> void:
	_more.visible = false
	_all.visible = true
	panel.custom_minimum_size.x = 1580.0
	_description.visible = true
	_contract_box.visible = false
	for id: String in _buttons:
		if _all.is_ancestor_of(_buttons[id]):
			UiOverlay.focus(_buttons[id])
			return


func refresh(state: Dictionary) -> void:
	super(state)
	var coins: int = VoyageState.number(state, "coins")
	var text: String = "%d" % coins
	if _coins.text != text:
		_coins.text = text
		_coins.pivot_offset = _coins.size * 0.5
		Juice.punch(_coins, 0.25)
	var upgrades: Dictionary = VoyageState.dictionary(state, "upgrades")
	var missing: float = _missing_hull(state)
	var free: int = BoatSpec.free_seats(VoyageState.number(state, "players"))
	for id: String in _buttons:
		var level: int = VoyageState.number(upgrades, id)
		var reason: String = ShopCatalog.blocked_reason(id, level, coins, missing, free)
		_buttons[id].disabled = not reason.is_empty()
		_prices[id].modulate.a = 1.0 if reason.is_empty() else 0.4
		var done: bool = reason in ["SHOP_OWNED", "SHOP_NOT_NEEDED", "SHOP_NO_SEAT"]
		_states[id].text = tr(reason) if done else ShopPanel.level_text(id, level)
		# A low card has room for one word beside the name: the price, or why there is none.
		if _all.is_ancestor_of(_buttons[id]):
			_states[id].visible = done
			_prices[id].visible = not done
	for id: String in _contracts:
		_contracts[id].set_taken(id == VoyageState.text(state, "contract"))
	_levels = upgrades
	if not _described.is_empty():
		_describe(_described)
	_show_hint()


## "1/2" of a part with levels, "" for one without.
static func level_text(id: String, level: int) -> String:
	var limit: int = ShopCatalog.max_level(id)
	return "%d/%d" % [level, limit] if limit > 0 else ""


func _build_contracts(offers: PackedStringArray) -> void:
	if offers.is_empty():
		return
	var head: HBoxContainer = HBoxContainer.new()
	head.add_theme_constant_override("separation", 18)
	_contract_box.add_child(head)
	var title: Label = Label.new()
	title.theme_type_variation = &"SectionLabel"
	title.text = "CONTRACT_TITLE"
	head.add_child(title)
	var hint: Label = Label.new()
	hint.theme_type_variation = &"DimLabel"
	hint.text = "CONTRACT_HINT"
	head.add_child(hint)
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	_contract_box.add_child(row)
	for id: String in offers:
		if ContractDefs.index_of(id) < 0:
			continue
		var card: ContractCard = ContractCard.new()
		card.setup(id)
		card.pressed.connect(_on_contract.bind(id))
		card.focus_entered.connect(_hint.bind("CONTRACT_TAKE"))
		row.add_child(card)
		_contracts[id] = card


## The prompt says "Buy" on a part and "Take it" on a contract, not the same for all.
func _hint(key: String) -> void:
	_hints.set_hints([&"ui_accept"], [key])
	_show_hint()


## No prompt on a part that cannot be bought.
func _show_hint() -> void:
	var owner_now: Control = get_viewport().gui_get_focus_owner() if is_inside_tree() else null
	var dead: bool = owner_now is BaseButton and (owner_now as BaseButton).disabled
	_hints.modulate.a = 0.0 if dead else 1.0


func _on_contract(id: String) -> void:
	Audio.play_ui(&"ui_confirm")
	contract_pressed.emit(id)


func _grid(columns: int) -> GridContainer:
	var grid: GridContainer = GridContainer.new()
	grid.columns = columns
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 10)
	column.add_child(grid)
	return grid


static func _missing_hull(state: Dictionary) -> float:
	return float(VoyageState.number(state, "hull_max") - VoyageState.number(state, "hull"))


## explained: a tall card that says what the part does.
func _item(id: String, explained: bool) -> Control:
	var button: Button = Button.new()
	button.name = "Buy_" + id
	button.custom_minimum_size = Vector2(640.0, 128.0) if explained else Vector2(450.0, 66.0)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if not explained:
		button.add_theme_font_size_override("font_size", 25)
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.text = ShopCatalog.name_key(id)
	_picture(button, id, explained)
	if explained:
		_explain(button, id)
	button.pressed.connect(_on_buy.bind(id))
	button.focus_entered.connect(_describe.bind(id))
	button.focus_entered.connect(_hint.bind("SHOP_HINT_BUY"))
	button.mouse_entered.connect(_describe.bind(id))
	var price: Label = Label.new()
	price.theme_type_variation = &"AccentLabel"
	price.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	price.text = str(ShopCatalog.cost(id))
	_pin_right(price, 30.0, explained)
	price.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(price)
	var owned: Label = Label.new()
	owned.theme_type_variation = &"DimLabel"
	owned.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_pin_right(owned, 30.0, explained)
	# Under the price of a tall card: a long name needs the first line.
	owned.position.y += 44.0 if explained else 0.0
	owned.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(owned)
	_buttons[id] = button
	_states[id] = owned
	_prices[id] = price
	return button


## Beside the name: in the middle of a low card, at the top of a tall one.
static func _pin_right(label: Label, inset: float, tall: bool) -> void:
	label.set_anchors_and_offsets_preset(
		Control.PRESET_TOP_RIGHT if tall else Control.PRESET_CENTER_RIGHT
	)
	label.position += Vector2(-inset, 12.0 if tall else 0.0)
	label.grow_horizontal = Control.GROW_DIRECTION_BEGIN


## What the part looks like on the boat, at the left end of its card.
func _picture(button: Button, id: String, tall: bool) -> void:
	var extent: Vector2 = PICTURE if tall else PICTURE_LOW
	_pictures.append(_draw_picture.bind(button, id, extent))
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var box: StyleBox = button.get_theme_stylebox(state).duplicate()
		box.content_margin_left = extent.x + 32.0
		button.add_theme_stylebox_override(state, box)


func _draw_picture(button: Button, id: String, extent: Vector2) -> void:
	var stage: StagePicture = StagePicture.of_part(id, extent)
	stage.name = "Picture"
	stage.position = Vector2(12.0, (button.custom_minimum_size.y - extent.y) * 0.5)
	button.add_child(stage)
	button.move_child(stage, 0)


func _explain(button: Button, id: String) -> void:
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var box: StyleBox = button.get_theme_stylebox(state).duplicate()
		box.content_margin_bottom = 74.0
		button.add_theme_stylebox_override(state, box)
	var text: Label = Label.new()
	text.theme_type_variation = &"DimLabel"
	text.text = ShopCatalog.description_key(id)
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.add_theme_constant_override("line_spacing", -4)
	text.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	text.offset_left = PICTURE.x + 32.0
	text.offset_top = 58.0
	# Room for the price and for the longest word under it ("Not needed").
	text.offset_right = -150.0
	text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(text)


func _describe(id: String) -> void:
	_described = id
	var level: String = ShopPanel.level_text(id, VoyageState.number(_levels, id))
	_description.text = "  ".join([tr(ShopCatalog.description_key(id)), level]).strip_edges()


func _on_buy(id: String) -> void:
	Audio.play_sfx(&"coin", 0.05)
	buy_pressed.emit(id)


func _on_continue() -> void:
	_continue.disabled = true
	continue_pressed.emit()
