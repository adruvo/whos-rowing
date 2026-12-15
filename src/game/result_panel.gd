class_name ResultPanel
extends GamePanel
## Pay slip after a leg: what arrived, the bonuses, the total. Lines appear one by one.

signal continue_pressed

var _continue: Button
var _rows: Array[Control] = []
var _has_awards: bool = false


func setup(state: Dictionary) -> void:
	name = "ResultPanel"
	panel.custom_minimum_size = Vector2(760.0, 0.0)
	var result: LegResult = LegResult.from_dict(VoyageState.dictionary(state, "result"))
	add_label(ResultPanel.title_key(result), "HeaderLabel").name = "Title"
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
	if result.bonus_pay > 0:
		_line("RESULT_WILD", result.bonus_pay)
	column.add_child(HSeparator.new())
	var total: Label = add_row("RESULT_TOTAL", "+%d" % result.total())
	total.theme_type_variation = &"ScoreLabel"
	total.name = "Total"
	_rows.append(total.get_parent())
	add_gap(6.0)
	add_waiting()
	_continue = add_button("RESULT_CONTINUE", true)
	_continue.name = "Continue"
	_continue.pressed.connect(_on_continue)
	# The awards stand from the start: a column with only its title looks broken.
	_has_awards = not add_awards(state, "crew_leg", "RESULT_CREW").is_empty()
	refresh(state)


## The headline says how it went: every crate, most of them, or hardly any.
static func title_key(result: LegResult) -> String:
	if result.loaded > 0 and result.delivered >= result.loaded:
		return "RESULT_TITLE_ALL"
	if result.delivered * 2 < result.loaded:
		return "RESULT_TITLE_FEW"
	return "RESULT_TITLE"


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
	if _has_awards:
		Audio.play_sfx(&"boing", 0.08)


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
