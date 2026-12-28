class_name WayCard
extends Button
## One of the two ways on from a crossroads of the open river: the water, who waits there, what the
## client asks for and what it brings.

const TAKEN_COLOR: Color = Color("2f9e5b")
const EXTENT: Vector2 = Vector2(590.0, 268.0)

var _state: Label
var _stamp: StyleBoxFlat


func setup(code: int, index: int) -> void:
	name = "Way%d" % index
	custom_minimum_size = EXTENT
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var margin: MarginContainer = MarginContainer.new()
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side: String in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 24)
	margin.add_theme_constant_override("margin_top", 12)
	add_child(margin)
	var column: VBoxContainer = VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation", 2)
	margin.add_child(column)
	var head: HBoxContainer = HBoxContainer.new()
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(head)
	var title: Label = _label(&"AccentLabel", WayCard.big_text(code), head)
	title.name = "Big"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_state = _label(&"SectionLabel", tr("WAY_TAKEN"), head)
	_state.add_theme_color_override("font_color", TAKEN_COLOR)
	_label(&"", tr(LegWonders.name_key(MixCode.river(code), MixCode.leg(code))), column).name = "Where"
	var rule: Label = _label(&"DimLabel", WayCard.rule_text(code), column)
	rule.name = "Rule"
	rule.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rule.max_lines_visible = 2
	if MixCode.pair_index(code) >= 0:
		var pair: Label = _label(&"DimLabel", WayCard.pair_text(code), column)
		pair.name = "Pair"
		pair.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	if MixCode.prize(code) != MixCode.Prize.NONE:
		_label(&"SectionLabel", WayCard.prize_text(code), column).name = "Prize"
	_stamp = StyleBoxFlat.new()
	_stamp.draw_center = false
	_stamp.border_color = TAKEN_COLOR
	_stamp.set_border_width_all(6)
	_stamp.set_corner_radius_all(18)
	set_taken(false)


func set_taken(taken: bool) -> void:
	_state.visible = taken
	queue_redraw()


func is_taken() -> bool:
	return _state.visible


func _draw() -> void:
	if is_taken():
		draw_style_box(_stamp, Rect2(Vector2.ZERO, size))


## Who waits there.
static func big_text(code: int) -> String:
	var big: int = MixCode.big(code)
	if big == TroubleDefs.Kind.NONE:
		return TranslationServer.translate("WAY_QUIET")
	return TranslationServer.translate("WAY_BIG_" + TroubleDefs.IDS[big].to_upper())


static func rule_text(code: int) -> String:
	return TranslationServer.translate(StageDefs.rule_key(code))


## The name of a guest as a word and not as a shout.
static func _calm(kind: int) -> String:
	var shout: String = TranslationServer.translate(TroubleDefs.name_key(kind))
	return shout.trim_suffix("!").capitalize()


## The two guests that come together.
static func pair_text(code: int) -> String:
	var both: Vector2i = DailyDefs.PAIRS[MixCode.pair_index(code)]
	var names: Dictionary = {
		"first": _calm(both.x),
		"second": _calm(both.y),
	}
	return TranslationServer.translate("WAY_PAIR").format(names)


static func prize_text(code: int) -> String:
	var keys: PackedStringArray = ["", "PRIZE_COINS", "PRIZE_KIT", "PRIZE_HULL", "PRIZE_BUOY"]
	return TranslationServer.translate(keys[MixCode.prize(code)]).format({"coins": OpenRun.COINS})


func _label(variation: StringName, text: String, parent: Control) -> Label:
	var label: Label = Label.new()
	label.theme_type_variation = variation
	label.text = text
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(label)
	return label
