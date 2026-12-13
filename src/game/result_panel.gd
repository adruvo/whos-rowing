class_name ResultPanel
extends GamePanel
## Pay slip after a leg: what arrived, the bonuses, the total. Lines appear one by one.

signal continue_pressed

var _continue: Button
var _waiting: Label
var _rows: Array[Control] = []


func setup(state: Dictionary) -> void:
	name = "ResultPanel"
	panel.custom_minimum_size = Vector2(760.0, 0.0)
	var result: LegResult = LegResult.from_dict(_dict(state, "result"))
	add_label("RESULT_TITLE", "HeaderLabel")
	var summary: Label = add_label(
		tr("RESULT_DELIVERED").format({"count": result.delivered, "loaded": result.loaded}),
		"DimLabel",
		false
	)
	summary.name = "Summary"
	add_gap(6.0)
	_line("RESULT_CARGO", result.cargo_pay)
	_line("RESULT_TIME", result.time_bonus)
	_line("RESULT_SYNC", result.sync_bonus)
	_line("RESULT_DRY", result.dry_bonus)
	if not result.contract.is_empty():
		var met: bool = result.contract_pay > 0
		var title: String = tr("RESULT_CONTRACT" if met else "RESULT_CONTRACT_FAILED").format(
			{"name": tr(ContractDefs.name_key(result.contract))}
		)
		_line(title, result.contract_pay)
	column.add_child(HSeparator.new())
	var total: Label = add_row("RESULT_TOTAL", "+%d" % result.total())
	total.theme_type_variation = &"ScoreLabel"
	total.name = "Total"
	_rows.append(total.get_parent())
	add_gap(6.0)
	_waiting = add_label("", "DimLabel", false)
	_continue = add_button("RESULT_CONTINUE", true)
	_continue.name = "Continue"
	_continue.pressed.connect(_on_continue)
	refresh(state)


func _ready() -> void:
	super()
	UiOverlay.focus(_continue)
	if Juice.reduced_motion:
		return
	for row: Control in _rows:
		row.modulate.a = 0.0
	for row: Control in _rows:
		await get_tree().create_timer(0.22, true, false, true).timeout
		if not is_instance_valid(row):
			return
		Juice.fade_in(row, 0.12)
		Audio.play_sfx(&"coin", 0.08)


func refresh(state: Dictionary) -> void:
	var text: String = GamePanel.ready_text(state)
	_waiting.text = tr("PANEL_WAITING").format({"ready": text}) if not text.is_empty() else ""
	_waiting.visible = not text.is_empty()


func _line(key: String, coins: int) -> void:
	var value: Label = add_row(key, "+%d" % coins)
	var row: Control = value.get_parent()
	if coins <= 0:
		row.modulate = Color(1.0, 1.0, 1.0, 0.45)
	else:
		_rows.append(row)


func _on_continue() -> void:
	_continue.disabled = true
	continue_pressed.emit()


static func _dict(state: Dictionary, key: String) -> Dictionary:
	var raw: Variant = state.get(key, {})
	if raw is Dictionary:
		var found: Dictionary = raw
		return found
	return {}
