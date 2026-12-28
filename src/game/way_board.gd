class_name WayBoard
extends Button
## One of the two signposts at a crossroads of the open river: a painted board that points its way,
## with a picture of who waits there, the risk and the reward in a few words, and the names of all
## who point at it.

const EXTENT: Vector2 = Vector2(800.0, 604.0)
const PICTURE: Vector2 = Vector2(664.0, 304.0)
## How far the tip of the board sticks out, and the room of the post under it.
const TIP: float = 78.0
const POST: float = 56.0
const WOOD: Color = Color("e9c98f")
const EDGE: Color = Color("8a5a34")
const INK: Color = Color("3c2a1c")
const FAINT: Color = Color("6b4d33")
const DANGER: Color = Color("a8321c")
const GAIN: Color = Color("20683c")

## True for the board that points to the left.
var is_left: bool = true

var _hands: HBoxContainer = HBoxContainer.new()
var _leads: bool = false


## kit: which kit grows if the prize is a step of one (OpenWater.next_kit), step: the one it gets.
func setup(code: int, index: int, kit: String = "", step: int = 0) -> void:
	name = "Way%d" % index
	is_left = index == 0
	custom_minimum_size = EXTENT
	pivot_offset = EXTENT * 0.5
	for look: String in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
		add_theme_stylebox_override(look, StyleBoxEmpty.new())
	for change: Signal in [mouse_entered, mouse_exited, focus_entered, focus_exited]:
		change.connect(queue_redraw)
	accessibility_name = big_text(code)
	var column: VBoxContainer = VBoxContainer.new()
	column.name = "Column"
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation", 0)
	column.size = Vector2(PICTURE.x, EXTENT.y - POST - 40.0)
	column.position = Vector2(EXTENT.x - PICTURE.x - 30.0 if is_left else 30.0, 24.0)
	add_child(column)
	var frame: PanelContainer = PanelContainer.new()
	frame.name = "Frame"
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.custom_minimum_size = PICTURE
	var border: StyleBoxFlat = StyleBoxFlat.new()
	border.bg_color = EDGE
	border.set_corner_radius_all(6)
	border.set_content_margin_all(5.0)
	frame.add_theme_stylebox_override("panel", border)
	column.add_child(frame)
	_line(column, "Big", &"BigLabel", big_text(code), INK)
	_line(
		column, "Where", &"", tr(LegWonders.name_key(MixCode.river(code), MixCode.leg(code))), FAINT
	)
	_line(column, "Rule", &"", "%s %s" % [tr("WAY_RISK"), rule_text(code)], DANGER)
	var guests: String = pair_text(code)
	if MixCode.visitor(code) >= 0:
		guests = tr("WAY_VISITOR")
	if not guests.is_empty():
		_line(column, "Pair", &"DimLabel", guests, DANGER)
	_line(column, "Prize", &"", prize_line(code, kit, step), GAIN)
	_hands.name = "Hands"
	_hands.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hands.alignment = BoxContainer.ALIGNMENT_CENTER
	_hands.add_theme_constant_override("separation", 6)
	_hands.position = Vector2(0.0, EXTENT.y - POST - 14.0)
	_hands.size = Vector2(EXTENT.x, 48.0)
	add_child(_hands)


## The picture is a whole stage: made after the page is open, one per frame.
func show_picture(code: int) -> void:
	var frame: Node = find_child("Frame", true, false)
	if frame.get_child_count() == 0:
		frame.add_child(WayPicture.of_way(code, PICTURE - Vector2(10.0, 10.0)))


## slots: who points here. leads: the crew goes this way if nothing changes.
func set_hands(slots: PackedInt32Array, names: PackedStringArray, leads: bool) -> void:
	if slots.size() > _hands.get_child_count():
		Juice.punch(self, 0.03, 0.2)
	for old: Node in _hands.get_children():
		_hands.remove_child(old)
		old.queue_free()
	for slot: int in slots:
		var chip: Label = Label.new()
		chip.name = "Hand%d" % slot
		# Four long names side by side.
		chip.theme_type_variation = &"SectionLabel" if slots.size() > 2 else &""
		chip.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		var known: String = names[slot] if slot < names.size() else ""
		chip.text = tr("LOBBY_ROWER" if known.is_empty() else known).left(CrewTags.LONGEST)
		chip.add_theme_color_override("font_color", Color.WHITE)
		chip.add_theme_color_override("font_outline_color", INK)
		chip.add_theme_constant_override("outline_size", 8)
		var back: StyleBoxFlat = StyleBoxFlat.new()
		back.bg_color = CharacterModel.shirt_of(slot)
		back.set_corner_radius_all(10)
		back.set_border_width_all(3)
		back.border_color = INK
		back.content_margin_left = 14.0
		back.content_margin_right = 14.0
		chip.add_theme_stylebox_override("normal", back)
		_hands.add_child(chip)
	_leads = leads
	queue_redraw()


func leads() -> bool:
	return _leads


func hand_count() -> int:
	return _hands.get_child_count()


func _draw() -> void:
	var post: Color = EDGE.darkened(0.12)
	var middle: float = EXTENT.x * 0.5
	draw_rect(Rect2(middle - 24.0, EXTENT.y - POST - 6.0, 48.0, POST + 90.0), post)
	draw_rect(Rect2(middle - 24.0, EXTENT.y - POST - 6.0, 14.0, POST + 90.0), post.lightened(0.12))
	var is_lit: bool = has_focus() or is_hovered()
	draw_colored_polygon(_shape(0.0, Vector2(0.0, 9.0)), Color(0.0, 0.0, 0.0, 0.35))
	var rim: Color = Color("2f9e5b") if _leads else EDGE
	draw_colored_polygon(_shape(0.0), Palette.TEXT if is_lit else rim)
	draw_colored_polygon(_shape(6.0), rim)
	draw_colored_polygon(_shape(13.0), WOOD.lightened(0.12) if is_lit else WOOD)


## The board with its tip, so much smaller on every side.
func _shape(inset: float, off: Vector2 = Vector2.ZERO) -> PackedVector2Array:
	var low: float = EXTENT.y - POST - inset
	var far: float = EXTENT.x - inset
	var points: PackedVector2Array = [
		Vector2(TIP, inset),
		Vector2(far, inset),
		Vector2(far, low),
		Vector2(TIP, low),
		Vector2(inset * 1.4, (EXTENT.y - POST) * 0.5),
	]
	for index: int in points.size():
		if not is_left:
			points[index].x = EXTENT.x - points[index].x
		points[index] += off
	return points


func _line(parent: Control, id: String, look: StringName, text: String, tint: Color) -> void:
	var label: Label = Label.new()
	label.name = id
	label.theme_type_variation = look
	label.text = text
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_color_override("font_color", tint)
	label.add_theme_constant_override("outline_size", 0)
	parent.add_child(label)


## Who waits there.
static func big_text(code: int) -> String:
	var big: int = MixCode.big(code)
	if big == TroubleDefs.Kind.NONE:
		return TranslationServer.translate("WAY_QUIET")
	return TranslationServer.translate("WAY_BIG_" + TroubleDefs.IDS[big].to_upper())


## What the client asks for, in two or three words.
static func rule_text(code: int) -> String:
	return TranslationServer.translate(StageDefs.name_key(MixCode.rule(code)) + "_RISK")


## The name of a guest as a word and not as a shout.
static func _calm(kind: int) -> String:
	var shout: String = TranslationServer.translate(TroubleDefs.name_key(kind))
	return shout.trim_suffix("!").capitalize().replace(" A ", " a ")


## The two guests that come together, "" for whoever the river brings.
static func pair_text(code: int) -> String:
	if MixCode.pair_index(code) < 0:
		return ""
	var both: Vector2i = DailyDefs.PAIRS[MixCode.pair_index(code)]
	var names: Dictionary = {"first": _calm(both.x), "second": _calm(both.y)}
	return TranslationServer.translate("WAY_PAIR").format(names)


static func prize_line(code: int, kit: String, step: int) -> String:
	if MixCode.prize(code) == MixCode.Prize.NONE:
		return TranslationServer.translate("WAY_NO_PRIZE")
	return (
		"%s %s"
		% [TranslationServer.translate("WAY_REWARD"), prize_text(MixCode.prize(code), kit, step)]
	)


## A step of a kit is said as the thing that comes aboard.
static func prize_text(prize: int, kit: String, step: int) -> String:
	if prize == MixCode.Prize.KIT and not kit.is_empty():
		var part: String = TranslationServer.translate(KitDefs.step_key(kit, step) + "_PART")
		return TranslationServer.translate("PRIZE_KIT").format({"part": part})
	if prize == MixCode.Prize.KIT:
		prize = MixCode.Prize.HULL
	var keys: PackedStringArray = ["", "PRIZE_COINS", "", "PRIZE_HULL", "PRIZE_BUOY"]
	return TranslationServer.translate(keys[prize]).format({"coins": OpenRun.COINS})
