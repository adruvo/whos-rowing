class_name ResultPanel
extends GamePanel
## Pay slip after a leg: what arrived, the bonuses, the total. Lines appear one by one.

signal continue_pressed

## Up to this many awards leave room for the portrait.
const FEW: int = 2
## Seconds from one line to the next.
const ROW: float = 0.13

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
	if OpenNews.is_open(state):
		_add_open(state)
	add_gap(6.0)
	_line("RESULT_CARGO", result.cargo_pay)
	_line("RESULT_TIME", result.time_bonus)
	_line("RESULT_SYNC", result.sync_bonus)
	_line("RESULT_DRY", result.dry_bonus)
	if result.ducklings > 0:
		_line(tr("RESULT_DUCKLINGS").format({"count": result.ducklings}), result.duckling_pay())
	if result.mail_pay > 0:
		_line(tr("RESULT_MAIL"), result.mail_pay)
	if result.deeds > 0:
		_line(tr("RESULT_DEEDS").format({"count": result.deeds}), result.deed_pay())
	if not result.contract.is_empty():
		var met: bool = result.contract_pay > 0
		var title: String = tr("RESULT_CONTRACT" if met else "RESULT_CONTRACT_FAILED").format(
			{"name": tr(ContractDefs.name_key(result.contract))}
		)
		_line(title, result.contract_pay)
	if result.bonus_pay > 0:
		_line("RESULT_WILD", result.bonus_pay)
	_add_folly(state)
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
	var awards: int = add_awards(state, "crew_leg", "RESULT_CREW", result).size()
	_has_awards = awards > 0
	if awards <= FEW:
		_portrait(state, result)
	refresh(state)


## The open river: a lost stretch, or what it brought, and what is left.
func _add_open(state: Dictionary) -> void:
	var is_lost: bool = VoyageState.flag(OpenNews.run(state), "is_lost")
	if is_lost:
		(column.find_child("Title", false, false) as Label).text = "OPEN_LOST_TITLE"
	var text: String = OpenNews.after(state)
	if text.is_empty():
		text = OpenNews.buoys(state)
	var line: Label = add_label(text, "SectionLabel" if is_lost else "AccentLabel", false)
	line.name = "Open"
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.custom_minimum_size.x = 640.0


## The folly of a stage: done, or what it is, because there is another leg to try it on.
func _add_folly(state: Dictionary) -> void:
	var stage: int = VoyageState.stage(state)
	if not StageDefs.is_stage(stage):
		return
	var done: bool = VoyageState.number(state, "seals") & StageDefs.FOLLY != 0
	var key: String = "RESULT_FOLLY_DONE" if done else "RESULT_FOLLY_OPEN"
	var what: String = tr(Folly.name_key(StageDefs.folly(stage)))
	var line: Label = add_label(
		tr(key).format({"what": what}), "AccentLabel" if done else "DimLabel", false
	)
	line.name = "Folly"
	_rows.append(line)


## With few awards the own rower stands beside the pay slip, proud or sorry.
func _portrait(state: Dictionary, result: LegResult) -> void:
	var slot: int = maxi(GameSession.my_slot(), 0)
	var hats: PackedStringArray = VoyageState.strings(state, "hats")
	var hat: String = hats[slot] if slot < hats.size() else ""
	var glad: bool = result.delivered * 2 >= maxi(result.loaded, 1)
	var stage: StagePicture = StagePicture.of_rower(slot, hat, glad, Vector2(430.0, 470.0))
	stage.name = "Portrait"
	stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stage.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if _has_awards:
		stage.custom_minimum_size.y = 260.0
		side_column().add_child(stage)
		return
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 34)
	panel.remove_child(column)
	panel.add_child(row)
	row.add_child(stage)
	column.custom_minimum_size.x = 700.0
	row.add_child(column)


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
		await get_tree().create_timer(ROW, true, false, true).timeout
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
