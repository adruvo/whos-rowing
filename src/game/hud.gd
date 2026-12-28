class_name Hud
extends Control
## Heads-up display of a leg: coins, crates aboard, river progress, hull, the local oar,
## crew sync, contextual input hints, the dock countdown and floating pop texts.

## The widest the dock and hint line gets before it breaks into lines (base 1920x1080).
const BANNER_WIDTH: float = 760.0
## The key of the texts that a waterfall itself shows (hold_pops).
const FALLS: String = "falls"

## Contract of the leg (ContractDefs id), "" for none.
var contract: String = ""
## The stage of the season, for the line of its big one (SeasonNews).
var stage: int = StageDefs.NONE
var level: int = DifficultyDefs.Level.NORMAL
## The key over the own head (TroubleCue): no text covers it either.
var cue_cap: Control

var _coins: Label
var _crates: Label
var _title: Label
var _progress: MeterBar
var _hull: MeterBar
var _hull_label: Label
var _water: MeterBar
var _water_panel: PanelContainer
var _contract: Label
var _big_line: Label
var _contract_state: int = -1
var _contract_shown: String = ""
var _sync: MeterBar
var _streak: Label
var _ring: OarRing
var _card: LegCard
var _hints: HintBar
var _hint_id: String = ""
var _rest: HintRest = HintRest.new()
var _banner: Label
var _banner_plate: PanelContainer
var _banner_text: String = ""
var _banner_age: float = 0.0
var _board: PopBoard = PopBoard.new()
var _pops: Dictionary[PopBoard.Pop, Label] = {}
var _free_pops: Array[Label] = []
var _pop_tweens: Dictionary[Label, Tween] = {}
var _shown_coins: int = -1
## Texts that wait until a waterfall is over.
var _holding: bool = false
var _held: Array[Callable] = []
## Hints and rhythm: they make room for a waterfall too.
var _bottom: Control


func _ready() -> void:
	name = "Hud"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var margin: MarginContainer = MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side: String in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 44)
	margin.add_theme_constant_override("margin_top", 30)
	margin.add_theme_constant_override("margin_bottom", 30)
	add_child(margin)
	var top: HBoxContainer = HBoxContainer.new()
	top.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(top)
	_build_left(top)
	_build_center(top)
	_build_right(top)
	_build_bottom(margin)
	_ring = OarRing.new()
	_ring.visible = false
	add_child(_ring)
	_card = LegCard.new()
	add_child(_card)
	# On a plate like the other panels: the fog behind it is nearly as light as the text.
	_banner_plate = _panel(self)
	_banner_plate.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_banner_plate.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_banner_plate.visible = false
	_banner_plate.resized.connect(
		func() -> void:
			_banner_plate.pivot_offset = _banner_plate.size * 0.5
			_place_card()
	)
	_banner_plate.visibility_changed.connect(_place_card)
	_big_line.visibility_changed.connect(_place_card)
	_banner = _label("BigLabel", "")
	_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner_plate.add_child(_banner)
	for index: int in PopBoard.MAX_SHOWN + 1:
		var pop: Label = _label("PopLabel", "")
		pop.visible = false
		pop.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		add_child(pop)
		_free_pops.append(pop)


## What changes between the legs as well: coins, the wish, and the lifebuoys of the open river.
func read(state: Dictionary) -> void:
	set_coins(VoyageState.number(state, "coins"))
	contract = VoyageState.text(state, "contract")
	if OpenNews.is_open(state):
		_title.text = "%s  -  %s" % [OpenNews.title(state), OpenNews.buoys(state)]


## Which stage or river this is, and the leg of it.
func show_voyage(state: Dictionary) -> void:
	var leg: Vector2i = VoyageState.leg_of(state)
	set_title(VoyageState.title_key(state), leg.x - 1, leg.y)
	read(state)
	stage = VoyageState.stage(state)
	level = VoyageState.number(state, "difficulty")


## leg counts from 0. The numbers of a guest come from the network, so they are kept in range.
func set_title(river_key: String, leg: int, legs: int) -> void:
	var total: int = maxi(legs, 1)
	_title.text = "%s  %d/%d" % [tr(river_key), clampi(leg + 1, 1, total), total]


## The name of the leg, big over the river for a moment.
func announce_leg(name_key: String) -> void:
	_card.announce(tr(name_key), _title.text)


func card() -> LegCard:
	return _card


func title_text() -> String:
	return _title.text


## Marks on the river bar (0..1) for bridges and waterfalls.
func set_marks(marks: PackedFloat32Array) -> void:
	_progress.marks = marks
	_progress.queue_redraw()


func set_coins(coins: int) -> void:
	if coins == _shown_coins:
		return
	var first: bool = _shown_coins < 0
	_shown_coins = coins
	_coins.text = str(coins)
	if not first:
		_coins.pivot_offset = _coins.size * 0.5
		Juice.punch(_coins, 0.3)


## Per frame values from the blended snapshot.
func update_leg(snapshot: LegSnapshot, progress: float, my_seat: int) -> void:
	var aboard: int = snapshot.aboard_count()
	var total: int = (
		snapshot.loaded if snapshot.phase != LegSim.Phase.DOCK else snapshot.crate_zone.size()
	)
	var crates_text: String = "%d/%d" % [aboard, total]
	if _crates.text != crates_text:
		_crates.text = crates_text
		_crates.pivot_offset = _crates.size * 0.5
		Juice.punch(_crates, 0.25)
	_progress.value = progress
	var hull: float = snapshot.hull / maxf(snapshot.hull_max, 1.0)
	_hull.value = hull
	_hull.fill = Palette.positive() if hull > 0.4 else Palette.negative()
	_hull_label.text = str(roundi(snapshot.hull))
	_water.value = snapshot.water
	_water.fill = Palette.WATER if snapshot.water < 0.6 else Palette.negative()
	_water_panel.visible = snapshot.water > 0.02
	_show_contract(snapshot.contract)
	_big_line.text = SeasonNews.river_line(snapshot, stage, level)
	_big_line.visible = not _big_line.text.is_empty()
	_sync.value = snapshot.sync_meter
	_streak.text = "x%d" % snapshot.streak if snapshot.streak > 1 else ""
	var seated: bool = my_seat >= 0 and my_seat < snapshot.oar_phase.size()
	_ring.visible = seated and snapshot.phase != LegSim.Phase.DONE and snapshot.air_ticks == 0
	_ring.visible = _ring.visible and not _holding
	if snapshot.phase == LegSim.Phase.DONE:
		_card.leave()
	if seated:
		_ring.side = BoatSpec.seat_side(my_seat)
		_ring.phase = snapshot.oar_phase[my_seat]
		_ring.progress = snapshot.oar_progress[my_seat]
		_ring.direction = snapshot.oar_direction[my_seat]


## Where the own oar is on the screen: the button that moves it floats there.
func place_ring(at: Vector2, crew: Rect2 = Rect2()) -> void:
	_ring.place(at, size, crew)


## The own blade bites.
func kick_ring() -> void:
	_ring.kick()


func ring() -> OarRing:
	return _ring


func _show_contract(now: int) -> void:
	if now == _contract_state and contract == _contract_shown:
		return
	_contract_state = now
	_contract_shown = contract
	_contract.visible = now != Contract.State.NONE and not contract.is_empty()
	var failed: bool = now == Contract.State.FAILED
	var open_key: String = "CONTRACT_OPEN" if stage < 0 else "CONTRACT_WISH"
	var lost_key: String = "CONTRACT_FAILED" if stage < 0 else "CONTRACT_WISH_LOST"
	_contract.text = tr(lost_key if failed else open_key).format(
		{"name": tr(ContractDefs.name_key(contract))}
	)
	_contract.theme_type_variation = &"DimLabel" if failed else &"AccentLabel"


## Shows input hints. id names the set so the bar is only rebuilt when it changes.
func set_hints(id: String, actions: Array[StringName], labels: Array[String]) -> void:
	if id == _hint_id:
		return
	_hint_id = id
	_hints.set_hints(actions, labels)
	# In a small window the last keys go before the row pushes the bars off the screen.
	for count: int in range(actions.size() - 1, 1, -1):
		if _bottom.get_combined_minimum_size().x <= _room():
			break
		_hints.set_hints(actions.slice(0, count), labels.slice(0, count))
	# No empty plate when there is nothing to press (a panel is open).
	var plate: Control = _hints.get_parent() as Control
	plate.visible = not actions.is_empty()


func _room() -> float:
	var margin: MarginContainer = _bottom.get_parent() as MarginContainer
	var sides: int = margin.get_theme_constant(&"margin_left")
	sides += margin.get_theme_constant(&"margin_right")
	return get_viewport_rect().size.x - float(sides)


func hint_id() -> String:
	return _hint_id


## The keys leave when they have been read (HintRest).
func rest_hints(leg: int, docked: bool, idle: bool) -> void:
	var plate: Control = _hints.get_parent() as Control
	plate.modulate.a = _rest.advance(_hint_id, leg, docked, idle, get_process_delta_time())


## Big line under the top bar, for the dock countdown. "" hides it. seconds above 0: it
## leaves by itself after that time, until the text changes.
func set_banner(text: String, seconds: float = 0.0) -> void:
	if text == _banner_text:
		if seconds > 0.0:
			_banner_age += get_process_delta_time()
			_banner_plate.modulate.a = clampf((seconds - _banner_age) * 2.0, 0.0, 1.0)
		return
	_banner_age = 0.0
	_banner_plate.modulate.a = 1.0
	var appear: bool = _banner_text.is_empty()
	_banner_text = text
	_banner.text = text
	_fit_banner()
	# No width of its own: it grows from the middle to what the new text needs.
	_banner_plate.offset_left = 0.0
	_banner_plate.offset_right = 0.0
	_banner_plate.visible = not text.is_empty()
	if appear and _banner_plate.visible:
		Juice.pop(_banner_plate, 0.2)


## A long line breaks into two or more even lines no wider than BANNER_WIDTH, so the eye
## does not travel across the whole screen.
func _fit_banner() -> void:
	var font: Font = _banner.get_theme_font("font")
	var font_size: int = _banner.get_theme_font_size("font_size")
	var wide: float = font.get_string_size(_banner_text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	if wide <= BANNER_WIDTH:
		_banner.autowrap_mode = TextServer.AUTOWRAP_OFF
		_banner.custom_minimum_size.x = 0.0
		return
	var lines: float = ceilf(wide / BANNER_WIDTH)
	_banner.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	# A little slack: words do not break exactly where the even share ends.
	_banner.custom_minimum_size.x = minf(wide / lines + float(font_size) * 2.0, BANNER_WIDTH)


## Width of the banner text, for tests.
func banner_width() -> float:
	return _banner.size.x


func banner_rect() -> Rect2:
	return _banner_plate.get_global_rect()


## Below the river bar, however many lines that has.
func _place_card() -> void:
	var high: float = 214.0 if _big_line.visible and _contract.visible else 176.0
	if not is_equal_approx(_banner_plate.offset_top, high):
		_banner_plate.offset_top = high
		# As high as its lines and no higher.
		_banner_plate.offset_bottom = high
	_card.make_room(_banner_plate.position.y + _banner_plate.size.y if has_banner() else 0.0)


func has_banner() -> bool:
	return _banner_plate.visible and _banner_plate.modulate.a > 0.0


func banner_text() -> String:
	return _banner_text


## Floating text at a screen position that pops up, drifts and fades. The same text
## again while the first is still there counts up instead: "CRACK! x3". key groups texts
## that replace each other, by default the text itself.
func pop(text: String, at: Vector2, color: Color = Palette.ACCENT, key: String = "") -> void:
	if _holding and key != FALLS:
		if _held.size() < PopBoard.MAX_SHOWN:
			_held.append(pop.bind(text, at, color, key))
		return
	var now: int = Time.get_ticks_msec()
	_board.expire(now)
	var group: String = text if key.is_empty() else key
	var shown: PopBoard.Pop = _board.find(group)
	if shown != null and _pops.has(shown):
		_board.repeat(shown, now)
		var old: Label = _pops[shown]
		old.text = "%s x%d" % [text, shown.count] if key.is_empty() else text
		old.reset_size()
		old.position.x = shown.rect.get_center().x - old.size.x * 0.5
		_animate_pop(old, false)
		return
	if _free_pops.is_empty():
		_retire_pops()
	var label: Label = _free_pops.pop_back()
	label.text = text
	label.reset_size()
	# Below the river bar and the line of the contract.
	var area: Rect2 = Rect2(20.0, 166.0, size.x - 40.0, size.y - 336.0)
	# Room for the counter, so a growing text does not run into its neighbour.
	var room: Vector2 = label.size + Vector2(64.0, 0.0)
	_board.lines.clear()
	for line: Control in [_banner_plate, _card, cue_cap]:
		if line != null and line.is_visible_in_tree():
			_board.lines.append(line.get_global_rect())
	var place: PopBoard.Pop = _board.add(group, at, room, area, now)
	_retire_pops()
	_pops[place] = label
	label.position = place.rect.get_center() - label.size * 0.5
	label.modulate = Color(color, 1.0)
	label.visible = true
	_animate_pop(label, true)


## The part of the screen with the crew, which the floating texts leave free.
func keep_clear(crew: Rect2) -> void:
	_board.keep_clear = crew


## Keeps the hints and the floating texts back, and shows the first few of those when it is over:
## at a waterfall the picture says enough. Texts with the key FALLS come through.
func hold_pops(active: bool) -> void:
	if active == _holding:
		return
	_holding = active
	create_tween().tween_property(_bottom, "modulate:a", 0.0 if active else 1.0, 0.3)
	if active:
		clear_pops()
		return
	var held: Array[Callable] = _held.duplicate()
	_held.clear()
	for show_text: Callable in held:
		show_text.call()


## Wipes all floating texts, for a moment that needs the whole picture.
func clear_pops() -> void:
	_board.pops.clear()
	_retire_pops()


## Takes back the labels of texts the board has dropped.
func _retire_pops() -> void:
	for pop: PopBoard.Pop in _pops.keys():
		if _board.pops.has(pop):
			continue
		var label: Label = _pops[pop]
		_pops.erase(pop)
		if _pop_tweens.has(label):
			_pop_tweens[label].kill()
		label.hide()
		_free_pops.append(label)


func _animate_pop(label: Label, fresh: bool) -> void:
	if _pop_tweens.has(label):
		_pop_tweens[label].kill()
	label.pivot_offset = label.size * 0.5
	label.modulate.a = 1.0
	var tween: Tween = label.create_tween()
	_pop_tweens[label] = tween
	if not Juice.reduced_motion:
		label.scale = Vector2.ONE * (0.4 if fresh else 1.12)
		(
			tween
			. tween_property(label, "scale", Vector2.ONE, 0.18)
			. set_trans(Tween.TRANS_BACK)
			. set_ease(Tween.EASE_OUT)
		)
	tween.tween_interval(0.65)
	tween.tween_property(label, "modulate:a", 0.0, 0.25)
	tween.tween_callback(label.hide)


func _build_left(top: HBoxContainer) -> void:
	var panel: PanelContainer = _panel(top)
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	panel.add_child(row)
	row.add_child(coin_chip(Palette.ACCENT))
	_coins = _label("ScoreLabel", "0")
	_coins.custom_minimum_size = Vector2(90.0, 0.0)
	row.add_child(_coins)
	var gap: Control = Control.new()
	gap.custom_minimum_size = Vector2(18.0, 0.0)
	row.add_child(gap)
	var box: Label = _label("SectionLabel", "HUD_CRATES")
	box.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_INHERIT
	row.add_child(box)
	_crates = _label("ScoreLabel", "0/0")
	row.add_child(_crates)


func _build_center(top: HBoxContainer) -> void:
	var holder: VBoxContainer = VBoxContainer.new()
	holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	holder.alignment = BoxContainer.ALIGNMENT_BEGIN
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(holder)
	var panel: PanelContainer = _panel(holder)
	panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	panel.add_child(column)
	_title = _label("SectionLabel", "")
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_title)
	_progress = MeterBar.new()
	_progress.custom_minimum_size = Vector2(520.0, 22.0)
	_progress.fill = Palette.WATER
	_progress.knob = true
	column.add_child(_progress)
	_contract = _label("AccentLabel", "")
	_contract.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_contract.visible = false
	column.add_child(_contract)
	_big_line = _label("AccentLabel", "")
	_big_line.name = "BigLine"
	_big_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_big_line.visible = false
	column.add_child(_big_line)


func _build_right(top: HBoxContainer) -> void:
	var side: VBoxContainer = VBoxContainer.new()
	side.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(side)
	var panel: PanelContainer = _panel(side)
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	panel.add_child(row)
	var caption: Label = _label("SectionLabel", "HUD_HULL")
	caption.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_INHERIT
	row.add_child(caption)
	_hull = MeterBar.new()
	_hull.custom_minimum_size = Vector2(200.0, 26.0)
	_hull.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_hull)
	_hull_label = _label("BigLabel", "100")
	_hull_label.custom_minimum_size = Vector2(70.0, 0.0)
	row.add_child(_hull_label)
	_water_panel = _panel(side)
	_water_panel.size_flags_horizontal = Control.SIZE_SHRINK_END
	var wet: HBoxContainer = HBoxContainer.new()
	wet.add_theme_constant_override("separation", 14)
	_water_panel.add_child(wet)
	var wet_caption: Label = _label("SectionLabel", "HUD_WATER")
	wet_caption.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_INHERIT
	wet.add_child(wet_caption)
	_water = MeterBar.new()
	_water.custom_minimum_size = Vector2(160.0, 22.0)
	_water.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	wet.add_child(_water)


func _build_bottom(margin: MarginContainer) -> void:
	var bottom: HBoxContainer = HBoxContainer.new()
	bottom.size_flags_vertical = Control.SIZE_SHRINK_END
	bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(bottom)
	_bottom = bottom
	var hint_panel: PanelContainer = _panel(bottom)
	hint_panel.size_flags_vertical = Control.SIZE_SHRINK_END
	_hints = HintBar.new()
	hint_panel.add_child(_hints)
	var spacer: Control = Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom.add_child(spacer)
	var oar_panel: PanelContainer = _panel(bottom)
	oar_panel.size_flags_vertical = Control.SIZE_SHRINK_END
	var column: VBoxContainer = VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 4)
	oar_panel.add_child(column)
	var caption_row: HBoxContainer = HBoxContainer.new()
	column.add_child(caption_row)
	var caption: Label = _label("SectionLabel", "HUD_SYNC")
	caption.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_INHERIT
	caption_row.add_child(caption)
	_streak = _label("AccentLabel", "")
	caption_row.add_child(_streak)
	_sync = MeterBar.new()
	_sync.custom_minimum_size = Vector2(230.0, 24.0)
	_sync.fill = Palette.ACCENT
	column.add_child(_sync)


func _panel(parent: Control) -> PanelContainer:
	var panel: PanelContainer = PanelContainer.new()
	panel.theme_type_variation = &"HudPanel"
	panel.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(panel)
	return panel


func _label(variation: String, text: String) -> Label:
	var label: Label = Label.new()
	label.theme_type_variation = variation
	label.text = text
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return label


## A round token beside a number: gold for coins.
static func coin_chip(color: Color) -> Control:
	var chip: Panel = Panel.new()
	chip.custom_minimum_size = Vector2(44.0, 44.0)
	chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = color
	box.set_corner_radius_all(22)
	box.border_color = Color("d9952a")
	box.set_border_width_all(5)
	chip.add_theme_stylebox_override("panel", box)
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return chip
