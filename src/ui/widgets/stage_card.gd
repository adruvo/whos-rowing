class_name StageCard
extends VBoxContainer
## What a stage of the season asks for: whom it is for, its rule, the kit the client lends, and the
## three seals with what they want.

const TITLE: int = 42


## The card of a stage for a map (Season). An unopened one only says how to get there.
func show_stage(stage: int, saved: Dictionary, full_game: bool) -> void:
	name = "StageCard"
	add_theme_constant_override("separation", 6)
	for old: Node in get_children():
		remove_child(old)
		old.queue_free()
	var is_open: bool = Season.is_open(saved, stage, full_game)
	var client: String = tr(StageDefs.client_key(stage))
	_line("%s - %s" % [StageCard.where(stage), client], &"SectionLabel")
	var title: Label = _line(tr(StageDefs.name_key(stage)), &"HeaderLabel")
	title.name = "StageName"
	# In one line, or the card with the longest texts is higher than a small screen.
	title.add_theme_font_size_override("font_size", TITLE)
	if not is_open:
		var key: String = "SEASON_LOCKED" if full_game else "SEASON_DEMO"
		var before: String = tr(StageDefs.name_key(maxi(stage - 1, 0)))
		_line(tr(key).format({"stage": before}), &"DimLabel").name = "Locked"
		return
	_line(tr(StageDefs.rule_key(stage)), &"").name = "Rule"
	if not StageDefs.LENT[stage].is_empty():
		var kit: String = tr(KitDefs.name_key(StageDefs.LENT[stage]))
		_line(tr("SEASON_LENT").format({"kit": kit}), &"DimLabel").name = "Lent"
	var mine: int = Season.seals(saved, stage)
	if mine & StageDefs.ARRIVED == 0 and not Harbour.has(saved, Harbour.GIFTS[stage]):
		var gift: String = tr("SEASON_GIFT").format({"gift": tr(Harbour.gift_key(stage))})
		var opens: Label = _line(gift, &"AccentLabel")
		opens.name = "Gift"
		opens.add_theme_font_size_override("font_size", ThemeBuilder.FONT_SIZE_SMALL)
	_seal(StageDefs.ARRIVED, mine, tr(StageCard.arrive_key(stage)))
	var wish: String = StageDefs.wish(stage)
	_seal(StageDefs.WISH, mine, tr("SEAL_WISH").format({"what": StageCard.wish_text(wish)}))
	_seal(
		StageDefs.FOLLY,
		mine,
		tr("SEAL_FOLLY").format({"what": tr(Folly.name_key(StageDefs.folly(stage)))})
	)


static func arrive_key(stage: int) -> String:
	if StageDefs.is_big(stage):
		return "SEAL_BIG"
	return "SEAL_ARRIVED_EASY" if StageDefs.is_easy(stage) else "SEAL_ARRIVED"


static func wish_text(id: String) -> String:
	return TranslationServer.translate(ContractDefs.description_key(id))


## "Chapter 2 - stage 4 of 12".
static func where(stage: int) -> String:
	return (
		TranslationServer
		. translate("SEASON_WHERE")
		. format(
			{
				"chapter": StageDefs.chapter(stage) + 1,
				"stage": stage + 1,
				"total": StageDefs.count(),
			}
		)
	)


func _seal(which: int, mine: int, text: String) -> void:
	var row: HBoxContainer = HBoxContainer.new()
	row.name = "Seal%d" % which
	row.add_theme_constant_override("separation", 12)
	add_child(row)
	row.add_child(WaxSeal.create(which, mine & which != 0))
	var label: Label = _label(text, &"DimLabel" if mine & which else &"")
	label.add_theme_font_size_override("font_size", ThemeBuilder.FONT_SIZE_SMALL)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(label)


func _line(text: String, variation: StringName) -> Label:
	var label: Label = _label(text, variation)
	add_child(label)
	return label


static func _label(text: String, variation: StringName) -> Label:
	var label: Label = Label.new()
	label.theme_type_variation = variation
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	return label
