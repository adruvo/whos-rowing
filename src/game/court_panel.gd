class_name CourtPanel
extends GamePanel
## The river court (docs/whose-fault.md): the pictures of the worst moments, everybody points at
## somebody, all arms at once, the bucket, and the secret letters. It runs on the captain's clock
## and is over in less than twenty seconds; CourtSim has the rules, this only shows its state.

signal continue_pressed

const WIDE: float = 1500.0
const STAGE: Vector2 = Vector2(1500.0, 320.0)
const PICTURE: Vector2 = Vector2(360.0, 270.0)
## Room below the pictures for their text and the paper.
const MARGIN: float = 96.0
const GAP: float = 34.0
## The bar of the time and later the button stand in the same place, so nothing jumps.
const FOOT: float = 84.0
const PAPER: Color = Color("fbf6e9")
const INK: Color = Color("3c3128")
const TILTS: PackedFloat32Array = [-0.032, 0.022, -0.016]

var _desk: FaultDesk
var _names: PackedStringArray = PackedStringArray()
var _hats: PackedStringArray = PackedStringArray()
var _title: Label
var _line: Label
var _top: HBoxContainer = HBoxContainer.new()
var _stage: CourtStage
var _suspects: Dictionary[int, Button] = {}
var _time: ProgressBar = ProgressBar.new()
var _go_on: Button
var _left: float = 0.0
var _whole: float = 1.0
var _shown_stage: int = -1
var _pointed: int = 0
var _mine: int = CourtSim.NOBODY
var _photos: Array[Control] = []
## What is written under a picture, and who did it: only said with the verdict.
var _inks: Dictionary[Label, int] = {}
var _next_photo: float = 0.0


func setup(state: Dictionary, desk: FaultDesk) -> void:
	name = "CourtPanel"
	_desk = desk
	_names = VoyageState.strings(state, "names")
	_hats = VoyageState.strings(state, "hats")
	panel.custom_minimum_size = Vector2(WIDE + 80.0, 0.0)
	_title = add_label("COURT_TITLE", "HeaderLabel")
	_title.name = "Title"
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_line = add_label("COURT_POINT", "DimLabel")
	_line.name = "Line"
	_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_top.name = "Pictures"
	_top.alignment = BoxContainer.ALIGNMENT_CENTER
	_top.add_theme_constant_override("separation", int(GAP))
	_top.custom_minimum_size = Vector2(0.0, PICTURE.y + MARGIN)
	column.add_child(_top)
	var court: Dictionary = VoyageState.dictionary(state, "court")
	_hang_pictures(court)
	_build_stage(court)
	_time.name = "Time"
	_time.show_percentage = false
	_time.max_value = 1.0
	_time.custom_minimum_size = Vector2(0.0, 12.0)
	_time.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var foot: PanelContainer = PanelContainer.new()
	foot.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	foot.custom_minimum_size.y = FOOT
	column.add_child(foot)
	foot.add_child(_time)
	_go_on = add_button("COURT_GO_ON", true)
	column.remove_child(_go_on)
	foot.add_child(_go_on)
	_go_on.name = "Continue"
	_go_on.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_go_on.custom_minimum_size.x = 340.0
	_go_on.pressed.connect(_on_go_on)
	_go_on.visible = false
	refresh(state)


func _ready() -> void:
	super()
	var first: Button = _suspects.values()[0]
	var slots: Array = _suspects.keys()
	var after: int = slots.find(GameSession.my_slot()) + 1
	if after < slots.size():
		first = _suspects.values()[after]
	UiOverlay.focus(first)


func who(slot: int) -> String:
	if slot == CourtSim.DUCK:
		return tr("COURT_DUCK")
	var known: String = _names[slot] if slot >= 0 and slot < _names.size() else ""
	return tr("LOBBY_ROWER") if known.is_empty() else tr(known).left(CrewTags.LONGEST)


func _hang_pictures(court: Dictionary) -> void:
	var list: Array = _list(court, "pictures")
	for index: int in mini(list.size(), CourtSim.PICTURES):
		var entry: Array = _row(list, index)
		var kind: int = clampi(_number(entry, 0), 0, Incident.IDS.size() - 1)
		var slot: int = _number(entry, 1)
		var by: int = _number(entry, 2)
		var photo: Control = _photo(kind, slot, by, _number(entry, 3))
		photo.name = "Photo%d" % index
		photo.rotation = TILTS[index]
		photo.modulate.a = 0.0
		_top.add_child(photo)
		_photos.append(photo)
	if _photos.is_empty():
		var quiet: Label = Label.new()
		quiet.name = "Quiet"
		quiet.theme_type_variation = &"BigLabel"
		quiet.text = "COURT_QUIET"
		_top.add_child(quiet)


func _photo(kind: int, slot: int, by: int, tick: int) -> Control:
	var card: PanelContainer = _paper(PICTURE.x + 36.0)
	var rows: VBoxContainer = VBoxContainer.new()
	rows.add_theme_constant_override("separation", 8)
	card.add_child(rows)
	var taken: Texture2D = _desk.booth.picture(kind, slot, by, tick) if _desk != null else null
	if taken != null:
		var view: TextureRect = TextureRect.new()
		view.texture = taken
		view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		view.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		view.custom_minimum_size = PICTURE
		view.set_meta(&"taken", true)
		rows.add_child(view)
	else:
		# Somebody who came late has no picture of it: a portrait of whoever it is about.
		var plate: PanelContainer = PanelContainer.new()
		var back: StyleBoxFlat = StyleBoxFlat.new()
		back.bg_color = Palette.BACKGROUND_GLOW
		plate.add_theme_stylebox_override("panel", back)
		var hat: String = _hats[slot] if slot >= 0 and slot < _hats.size() else ""
		plate.add_child(StagePicture.of_rower(maxi(slot, 0), hat, false, PICTURE))
		rows.add_child(plate)
	var words: Dictionary = {"name": who(slot), "by": who(by) if by >= 0 else ""}
	var ink: Label = _ink(tr(Incident.text_key(kind)).format(words), PICTURE.x)
	rows.add_child(ink)
	if by >= 0 and kind != Incident.Kind.RESCUE:
		_inks[ink] = by
	return card


func _paper(width: float) -> PanelContainer:
	var card: PanelContainer = PanelContainer.new()
	card.custom_minimum_size.x = width
	card.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = PAPER
	box.set_corner_radius_all(4)
	box.set_content_margin_all(18.0)
	box.content_margin_bottom = 10.0
	box.shadow_color = Color(0.0, 0.0, 0.0, 0.4)
	box.shadow_size = 12
	box.shadow_offset = Vector2(0.0, 5.0)
	card.add_theme_stylebox_override("panel", box)
	card.resized.connect(func() -> void: card.pivot_offset = card.size * 0.5)
	return card


func _ink(text: String, width: float) -> Label:
	var label: Label = Label.new()
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.custom_minimum_size = Vector2(width, 68.0)
	label.add_theme_color_override("font_color", INK)
	label.add_theme_constant_override("outline_size", 0)
	return label


func _build_stage(court: Dictionary) -> void:
	var suspects: PackedInt32Array = PackedInt32Array()
	var here: Array = _list(court, "away")
	for slot: int in mini(here.size(), BoatSpec.MAX_SEATS):
		if _number(here, slot) == 0:
			suspects.append(slot)
	suspects.append(CourtSim.DUCK)
	_stage = CourtStage.new(STAGE, suspects, _hats)
	column.add_child(_stage)
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 0)
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_stage.mouse_filter = Control.MOUSE_FILTER_PASS
	_stage.add_child(row)
	for slot: int in suspects:
		var button: Button = Button.new()
		button.name = "Suspect%d" % slot
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		button.accessibility_name = who(slot)
		for look: String in ["normal", "hover", "pressed", "focus", "disabled"]:
			button.add_theme_stylebox_override(look, _frame(look, slot))
		button.pressed.connect(_on_point.bind(slot))
		row.add_child(button)
		var plate: Label = Label.new()
		plate.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		plate.text = who(slot)
		plate.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
		plate.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		plate.add_theme_color_override("font_outline_color", Palette.BACKGROUND_GLOW.darkened(0.6))
		plate.add_theme_constant_override("outline_size", 12)
		plate.offset_top = -46.0
		plate.offset_bottom = -6.0
		button.add_child(plate)
		_suspects[slot] = button


func _frame(look: String, slot: int) -> StyleBoxFlat:
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.set_corner_radius_all(14)
	var tint: Color = Palette.ACCENT if slot == CourtSim.DUCK else CharacterModel.shirt_of(slot)
	box.bg_color = Color(tint, 0.1 if look == "hover" else 0.0)
	if look == "pressed":
		box.bg_color = Color(tint, 0.25)
	if look == "focus":
		box.set_border_width_all(4)
		box.border_color = Palette.TEXT
	else:
		box.border_width_bottom = 6
		box.border_color = tint
	return box


func _on_point(slot: int) -> void:
	if _shown_stage != CourtSim.Stage.POINT or _desk == null:
		return
	_mine = slot
	for suspect: int in _suspects:
		var is_it: bool = suspect == slot
		_suspects[suspect].add_theme_stylebox_override(
			"normal", _frame("pressed" if is_it else "normal", suspect)
		)
	_desk.point(slot)


func _on_go_on() -> void:
	_go_on.disabled = true
	continue_pressed.emit()


func refresh(state: Dictionary) -> void:
	var court: Dictionary = VoyageState.dictionary(state, "court")
	if court.is_empty():
		return
	var stage: int = VoyageState.number(court, "stage")
	var raw: Variant = court.get("left", 0.0)
	_left = raw if raw is float else 0.0
	if stage != _shown_stage:
		_shown_stage = stage
		_whole = maxf(_left, 0.1)
		match stage:
			CourtSim.Stage.VERDICT:
				_show_verdict(court)
			CourtSim.Stage.LETTERS:
				_show_letters(court)
	if stage == CourtSim.Stage.POINT:
		_show_pointed(court)


func _show_pointed(court: Dictionary) -> void:
	var pointed: Array = _list(court, "pointed")
	var here: int = 0
	var count: int = 0
	for slot: int in mini(pointed.size(), BoatSpec.MAX_SEATS):
		if VoyageState.is_set(court, "away", slot):
			_stage.raise(slot, false)
			continue
		here += 1
		count += _number(pointed, slot)
		_stage.raise(slot, _number(pointed, slot) == 1)
	if count > _pointed:
		Audio.play_sfx(&"place", 0.1)
	_pointed = count
	_line.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_line.text = tr("COURT_POINT")
	if count > 0 and here > 1:
		_line.text = tr("COURT_COUNT").format({"count": count, "all": here})


func _show_verdict(court: Dictionary) -> void:
	for photo: Control in _photos:
		photo.modulate.a = 1.0
	for ink: Label in _inks:
		ink.text = tr("COURT_PHOTO_BY").format({"by": who(_inks[ink])})
	_inks.clear()
	var guilty: int = VoyageState.number(court, "guilty")
	var wears: int = VoyageState.number(court, "wears")
	var points: PackedInt32Array = PackedInt32Array()
	var list: Array = _list(court, "points")
	for slot: int in mini(list.size(), BoatSpec.MAX_SEATS):
		points.append(_number(list, slot))
	_stage.accuse(points, guilty, wears)
	_title.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_title.text = tr("COURT_VERDICT").format({"name": who(guilty)})
	if guilty == CourtSim.DUCK:
		_title.text = tr("COURT_VERDICT_DUCK")
	_line.text = ""
	if wears != guilty:
		_line.text = tr("COURT_SPARED").format({"name": who(guilty), "other": who(wears)})
	elif VoyageState.flag(court, "tie"):
		_line.text = tr("COURT_TIE")
	_title.pivot_offset = _title.size * 0.5
	Juice.punch(_title, 0.25)
	Audio.play_sfx(&"crack", 0.05)
	Audio.play_sfx(&"hooray", 0.05)
	_offer_to_go_on()


func _show_letters(court: Dictionary) -> void:
	for child: Node in _top.get_children():
		_top.remove_child(child)
		child.queue_free()
	_photos.clear()
	_line.text = tr("COURT_LETTERS")
	var tickets: Array = _list(court, "tickets")
	var mine: int = _number(tickets, GameSession.my_slot())
	var is_paid: bool = VoyageState.flag(court, "paid")
	var letters: Array = _list(court, "letters")
	var count: int = mini(letters.size(), BoatSpec.MAX_SEATS)
	var wide: float = minf((WIDE - GAP * float(count - 1)) / float(maxi(count, 1)), 520.0)
	for index: int in count:
		var card: Control = _letter(_row(letters, index), wide)
		card.name = "Letter%d" % index
		card.rotation = TILTS[index % TILTS.size()]
		_top.add_child(card)
		Juice.pop(card, 0.26, 0.7)
	if not is_paid:
		_line.text = tr("COURT_NOT_PAID")
	elif mine > 0:
		_line.theme_type_variation = &"AccentLabel"
		_line.text = tr("COURT_TICKETS").format({"count": mine})
		Audio.play_sfx(&"coin", 0.05)
	Audio.play_sfx(&"plop", 0.1)
	_offer_to_go_on()


func _letter(entry: Array, wide: float) -> Control:
	var card: PanelContainer = _paper(wide)
	var rows: VBoxContainer = VBoxContainer.new()
	rows.add_theme_constant_override("separation", 10)
	card.add_child(rows)
	var slot: int = _number(entry, 0)
	var head: Label = _ink(who(slot), wide - 40.0)
	head.theme_type_variation = &"BigLabel"
	head.custom_minimum_size.y = 0.0
	rows.add_child(head)
	var strip: ColorRect = ColorRect.new()
	strip.color = CharacterModel.shirt_of(slot)
	strip.custom_minimum_size = Vector2(0.0, 6.0)
	rows.add_child(strip)
	var errand: int = clampi(_number(entry, 1), 0, ErrandDefs.count() - 1)
	rows.add_child(_ink(tr(ErrandDefs.text_key(errand)), wide - 40.0))
	var key: String = "COURT_NOT_DONE"
	var tint: Color = Color("9a5a4a")
	if _number(entry, 2) == 1:
		var seen: bool = _number(entry, 3) == 1
		key = "COURT_DONE_SEEN" if seen else "COURT_DONE_UNSEEN"
		tint = Color("2f7d4a")
	var result: Label = _ink(tr(key), wide - 40.0)
	result.theme_type_variation = &"SectionLabel"
	result.custom_minimum_size.y = 0.0
	result.add_theme_color_override("font_color", tint)
	rows.add_child(result)
	return card


## From the verdict on nobody has to answer any more, so everybody may go on. Shown once.
func _offer_to_go_on() -> void:
	for suspect: int in _suspects:
		_suspects[suspect].focus_mode = Control.FOCUS_NONE
		_suspects[suspect].disabled = true
	_time.visible = false
	_go_on.visible = true
	_go_on.disabled = false
	if _go_on.is_inside_tree():
		UiOverlay.focus(_go_on)


func _process(delta: float) -> void:
	super(delta)
	_left = maxf(_left - delta, 0.0)
	_time.value = _left / _whole
	if _next_photo >= 0.0:
		_next_photo -= delta
		if _next_photo < 0.0:
			_show_next_photo()


func _show_next_photo() -> void:
	for photo: Control in _photos:
		if photo.modulate.a > 0.0:
			continue
		photo.modulate.a = 1.0
		Audio.play_sfx(&"grab", 0.1)
		photo.pivot_offset = photo.size * 0.5
		Juice.punch(photo, 0.12)
		_next_photo = CourtSim.PER_PICTURE
		return


## The state comes over the network: a list that is none is empty.
static func _list(court: Dictionary, key: String) -> Array:
	return court[key] if court.get(key) is Array else []


static func _row(list: Array, index: int) -> Array:
	return list[index] if list[index] is Array else []


static func _number(list: Array, index: int) -> int:
	return list[index] if index >= 0 and index < list.size() and list[index] is int else 0
