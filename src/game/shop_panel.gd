class_name ShopPanel
extends GamePanel
## The boatyard between legs: the next step of the two kits aboard, a repair, a duck with an oar,
## and the contracts. Four things to buy, each said in full.

signal buy_pressed(id: String)
signal contract_pressed(id: String)
signal continue_pressed

## Size of the picture on a card.
const PICTURE: Vector2 = Vector2(150.0, 104.0)

var _coins: Label
var _buttons: Dictionary[String, Button] = {}
var _states: Dictionary[String, Label] = {}
## The price labels: dim when the part cannot be bought, so a yellow price means "you can".
var _prices: Dictionary[String, Label] = {}
var _contracts: Dictionary[String, ContractCard] = {}
## The two ways on from a crossroads of the open river.
var _ways: Dictionary[String, WayCard] = {}
var _continue: Button
var _texts: Dictionary[String, Label] = {}
## The step each picture shows.
var _drawn: Dictionary[String, int] = {}
var _contract_box: VBoxContainer = VBoxContainer.new()
## What the accept button does with the thing that has the focus.
var _hints: HintBar
## Who of the crew bought what last, so a purchase is never silent.
var _news: Label
## The pictures of the parts, each a whole boat: one per frame after the panel is open, or the game
## of the captain, and with it the crew's, stands still.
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
	var shelf: GridContainer = _grid(2)
	var free: int = BoatSpec.free_seats(VoyageState.number(state, "players"))
	for id: String in ShopCatalog.offers(upgrades):
		# A full boat has no use for one more oar, and nothing to read about it.
		if id == ShopCatalog.SPARE_OAR and free <= 0:
			continue
		shelf.add_child(_item(id))
	column.add_child(_contract_box)
	# The first boatyard of a voyage is enough to take in without a second list.
	var is_first: bool = VoyageState.number(state, "leg") + VoyageState.number(state, "river") == 0
	if not is_first and not OpenNews.is_open(state):
		_build_contracts(VoyageState.strings(state, "offers"))
	if OpenNews.is_open(state):
		_build_ways(state)
	_news = add_label("", "AccentLabel", false)
	_news.name = "News"
	_news.visible = false
	add_waiting()
	_continue = add_button("SHOP_CAST_OFF", true)
	_continue.name = "Continue"
	_continue.pressed.connect(_on_continue)
	_continue.focus_entered.connect(_hint.bind("HINT_SELECT"))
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
		var is_full: bool = ShopCatalog.is_kit(id) and level >= KitDefs.STEPS
		_prices[id].text = "" if is_full else str(ShopCatalog.cost(id, level))
		# What it brings, and of a full kit the rule it has changed.
		_texts[id].text = ShopCatalog.description_key(id, mini(level, KitDefs.STEPS - 1))
		_show_picture(id, mini(level + 1, KitDefs.STEPS))
	for id: String in _ways:
		_ways[id].set_taken(id == VoyageState.text(state, "contract"))
	for id: String in _contracts:
		_contracts[id].set_taken(id == VoyageState.text(state, "contract"))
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


## The crossroads: one of the two ways is always taken.
func _build_ways(state: Dictionary) -> void:
	var run: Dictionary = OpenNews.run(state)
	var title: Label = add_label(
		(
			"%s  %s"
			% [
				tr("WAY_TITLE").format({"number": VoyageState.number(run, "number")}),
				OpenNews.buoys(state)
			]
		),
		"SectionLabel",
		false
	)
	title.name = "Crossroads"
	column.remove_child(title)
	_contract_box.add_child(title)
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	_contract_box.add_child(row)
	var codes: PackedInt32Array = OpenRun.codes(run, "ways", Mixer.WAYS)
	for index: int in codes.size():
		var id: String = OpenWater.OFFER + str(index)
		var card: WayCard = WayCard.new()
		card.setup(codes[index], index)
		card.pressed.connect(_on_contract.bind(id))
		card.focus_entered.connect(_hint.bind("CONTRACT_TAKE"))
		row.add_child(card)
		_ways[id] = card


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


func _item(id: String) -> Control:
	var button: Button = Button.new()
	button.name = "Buy_" + id
	button.custom_minimum_size = Vector2(640.0, 162.0)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.text = ShopCatalog.name_key(id)
	_make_room(button)
	_explain(button, id)
	button.pressed.connect(_on_buy.bind(id))
	button.focus_entered.connect(_hint.bind("SHOP_HINT_BUY"))
	var price: Label = Label.new()
	price.theme_type_variation = &"AccentLabel"
	price.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_pin_right(price, 30.0)
	price.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(price)
	var owned: Label = Label.new()
	owned.theme_type_variation = &"DimLabel"
	owned.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_pin_right(owned, 30.0)
	# Under the price: a long name needs the first line.
	owned.position.y += 44.0
	owned.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(owned)
	_buttons[id] = button
	_states[id] = owned
	_prices[id] = price
	return button


## Beside the name.
static func _pin_right(label: Label, inset: float) -> void:
	label.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	label.position += Vector2(-inset, 12.0)
	label.grow_horizontal = Control.GROW_DIRECTION_BEGIN


## The left end of a card is for the picture.
func _make_room(button: Button) -> void:
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var box: StyleBox = button.get_theme_stylebox(state).duplicate()
		box.content_margin_left = PICTURE.x + 32.0
		button.add_theme_stylebox_override(state, box)


## What the next step looks like on the boat.
func _show_picture(id: String, step: int) -> void:
	if _drawn.get(id, 0) == step or not ShopCatalog.is_kit(id) and _drawn.has(id):
		return
	_drawn[id] = step
	_pictures.append(_draw_picture.bind(_buttons[id], id, step))


func _draw_picture(button: Button, id: String, step: int) -> void:
	var old: Node = button.find_child("Picture", false, false)
	if old != null:
		button.remove_child(old)
		old.queue_free()
	var stage: StagePicture = StagePicture.of_part(id, PICTURE, step)
	stage.name = "Picture"
	stage.position = Vector2(12.0, (button.custom_minimum_size.y - PICTURE.y) * 0.5)
	button.add_child(stage)
	button.move_child(stage, 0)


func _explain(button: Button, id: String) -> void:
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var box: StyleBox = button.get_theme_stylebox(state).duplicate()
		box.content_margin_bottom = 86.0
		button.add_theme_stylebox_override(state, box)
	var text: Label = Label.new()
	text.theme_type_variation = &"DimLabel"
	_texts[id] = text
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.add_theme_constant_override("line_spacing", -4)
	text.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	text.offset_left = PICTURE.x + 32.0
	text.offset_top = 58.0
	# Room for the price and for the longest word under it ("Not needed").
	text.offset_right = -150.0
	text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(text)


func _on_buy(id: String) -> void:
	Audio.play_sfx(&"coin", 0.05)
	buy_pressed.emit(id)


func _on_continue() -> void:
	_continue.disabled = true
	continue_pressed.emit()
