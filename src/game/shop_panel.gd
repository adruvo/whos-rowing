class_name ShopPanel
extends GamePanel
## The boatyard between legs: boat parts and silly add-ons for coins, then cast off.

signal buy_pressed(id: String)
signal contract_pressed(id: String)
signal continue_pressed

var _coins: Label
var _buttons: Dictionary[String, Button] = {}
var _states: Dictionary[String, Label] = {}
var _contracts: Dictionary[String, ContractCard] = {}
var _continue: Button
var _waiting: Label
var _description: Label


func setup(state: Dictionary) -> void:
	name = "ShopPanel"
	panel.custom_minimum_size = Vector2(1240.0, 0.0)
	var head: HBoxContainer = HBoxContainer.new()
	column.add_child(head)
	var title: Label = Label.new()
	title.theme_type_variation = &"HeaderLabel"
	title.text = "SHOP_TITLE"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	_coins = Label.new()
	_coins.theme_type_variation = &"ScoreLabel"
	_coins.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_coins.name = "Coins"
	head.add_child(_coins)
	var grid: GridContainer = GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 10)
	column.add_child(grid)
	for id: String in ShopCatalog.IDS:
		grid.add_child(_item(id))
	_description = add_label("", "DimLabel")
	_description.custom_minimum_size = Vector2(0.0, 34.0)
	_build_contracts(VoyageState.strings(state, "offers"))
	_waiting = add_label("", "DimLabel", false)
	_continue = add_button("SHOP_CAST_OFF", true)
	_continue.name = "Continue"
	_continue.pressed.connect(_on_continue)
	refresh(state)


func _ready() -> void:
	super()
	UiOverlay.focus(_continue)


func item_button(id: String) -> Button:
	return _buttons.get(id)


func refresh(state: Dictionary) -> void:
	var coins: int = VoyageState.number(state, "coins")
	var text: String = "%d" % coins
	if _coins.text != text:
		_coins.text = text
		_coins.pivot_offset = _coins.size * 0.5
		Juice.punch(_coins, 0.25)
	var upgrades: Dictionary = VoyageState.dictionary(state, "upgrades")
	var missing: float = float(
		VoyageState.number(state, "hull_max") - VoyageState.number(state, "hull")
	)
	for id: String in _buttons:
		var level: int = VoyageState.number(upgrades, id)
		var reason: String = ShopCatalog.blocked_reason(id, level, coins, missing)
		_buttons[id].disabled = not reason.is_empty()
		var limit: int = ShopCatalog.max_level(id)
		var owned: String = "%d/%d" % [level, limit] if limit > 0 else ""
		_states[id].text = (
			tr(reason) if reason == "SHOP_OWNED" or reason == "SHOP_NOT_NEEDED" else owned
		)
	for id: String in _contracts:
		_contracts[id].set_taken(id == VoyageState.text(state, "contract"))
	var ready: String = GamePanel.ready_text(state)
	_waiting.text = tr("PANEL_WAITING").format({"ready": ready}) if not ready.is_empty() else ""
	_waiting.visible = not ready.is_empty()


## The button of a contract on the board, null when it is not offered.
func contract_button(id: String) -> Button:
	return _contracts.get(id)


func _build_contracts(offers: PackedStringArray) -> void:
	if offers.is_empty():
		return
	var head: HBoxContainer = HBoxContainer.new()
	head.add_theme_constant_override("separation", 18)
	column.add_child(head)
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
	column.add_child(row)
	for id: String in offers:
		if ContractDefs.index_of(id) < 0:
			continue
		var card: ContractCard = ContractCard.new()
		card.setup(id)
		card.pressed.connect(_on_contract.bind(id))
		row.add_child(card)
		_contracts[id] = card


func _on_contract(id: String) -> void:
	Audio.play_ui(&"ui_confirm")
	contract_pressed.emit(id)


func _item(id: String) -> Control:
	var button: Button = Button.new()
	button.name = "Buy_" + id
	button.custom_minimum_size = Vector2(590.0, 70.0)
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.text = ShopCatalog.name_key(id)
	button.pressed.connect(_on_buy.bind(id))
	button.focus_entered.connect(_describe.bind(id))
	button.mouse_entered.connect(_describe.bind(id))
	var price: Label = Label.new()
	price.theme_type_variation = &"AccentLabel"
	price.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	price.text = str(ShopCatalog.cost(id))
	price.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
	price.position.x -= 30.0
	price.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	price.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(price)
	var owned: Label = Label.new()
	owned.theme_type_variation = &"DimLabel"
	owned.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	owned.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
	owned.position.x -= 110.0
	owned.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	owned.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(owned)
	_buttons[id] = button
	_states[id] = owned
	return button


func _describe(id: String) -> void:
	_description.text = ShopCatalog.description_key(id)


func _on_buy(id: String) -> void:
	Audio.play_sfx(&"coin", 0.05)
	buy_pressed.emit(id)


func _on_continue() -> void:
	_continue.disabled = true
	continue_pressed.emit()
