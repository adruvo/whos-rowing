class_name CrewTags
extends Control
## Who is who in a crew: a name over every head in the color of the oar, "YOU" over the
## own one. All names show at the dock and for the first strokes. Later only the own
## arrow stays, and the name of whoever fell into the water. Also draws the arrow of the
## dock guide.

const NAMES_SECONDS: float = 14.0
const FONT_SIZE: int = 30
const HEIGHT: float = 46.0
const LONGEST: int = 14

var _world: WorldView
var _snapshot: LegSnapshot
var _slot: int = 0
var _names: PackedStringArray = PackedStringArray()
var _full: float = 1.0


func _init() -> void:
	name = "CrewTags"
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func setup(world: WorldView) -> void:
	_world = world


func update(
	snapshot: LegSnapshot, slot: int, names: PackedStringArray, river_seconds: float
) -> void:
	_snapshot = snapshot
	_slot = slot
	_names = names
	_full = clampf(NAMES_SECONDS - river_seconds, 0.0, 1.0)
	queue_redraw()


func _draw() -> void:
	if _snapshot == null:
		return
	_draw_guide()
	if _names.size() < 2:
		return
	for who: int in mini(_names.size(), _snapshot.player_state.size()):
		var state: int = _snapshot.player_state[who]
		if state == CrewMember.State.AWAY:
			continue
		var point: Vector2 = _snapshot.player_world(who)
		if not _world.is_visible_point(point):
			continue
		var swims: bool = state == CrewMember.State.SWIMMING
		var lift: float = 1.5 if swims else 2.75
		if _snapshot.player_held[who] >= 0:
			lift += 0.9
		_draw_tag(who, _world.project(point, lift), 1.0 if swims else _full)


## A fat arrow that hops over the next crate, the place for it, or the own seat.
func _draw_guide() -> void:
	var at: Vector2 = DockGuide.target(_snapshot, _slot)
	if not at.is_finite():
		return
	var now: float = float(Time.get_ticks_msec()) / 1000.0
	var hop: float = 0.0 if Juice.reduced_motion else absf(sin(now * 4.0)) * 22.0
	var lift: float = 1.3 if at.x < -BoatSpec.HALF_WIDTH else 0.4
	var tip: Vector2 = _world.project(_snapshot.local_to_world(at), lift) - Vector2(0.0, hop)
	draw_colored_polygon(_arrow(tip + Vector2(0.0, 11.0), 1.28), Palette.BACKGROUND_DEEP)
	draw_colored_polygon(_arrow(tip, 1.0), Palette.ACCENT)


static func _arrow(tip: Vector2, scaled: float) -> PackedVector2Array:
	var points: PackedVector2Array = [
		Vector2(0.0, 0.0),
		Vector2(-34.0, -36.0),
		Vector2(-14.0, -36.0),
		Vector2(-14.0, -76.0),
		Vector2(14.0, -76.0),
		Vector2(14.0, -36.0),
		Vector2(34.0, -36.0),
	]
	for index: int in points.size():
		points[index] = tip + points[index] * scaled
	return points


func _draw_tag(who: int, at: Vector2, full: float) -> void:
	var mine: bool = who == _slot
	var color: Color = CharacterModel.shirt_of(who)
	if mine:
		# Big enough to find the own rower among four at a glance, long after the names.
		var now: float = float(Time.get_ticks_msec()) / 1000.0
		var hop: float = 0.0 if Juice.reduced_motion else absf(sin(now * 3.0)) * 8.0
		var top: Vector2 = at - Vector2(0.0, hop)
		var tip: PackedVector2Array = [
			top + Vector2(-26.0, -32.0), top + Vector2(26.0, -32.0), top + Vector2(0.0, 2.0)
		]
		var rim: PackedVector2Array = [
			top + Vector2(-35.0, -37.0), top + Vector2(35.0, -37.0), top + Vector2(0.0, 11.0)
		]
		var shade: PackedVector2Array = [
			top + Vector2(-35.0, -31.0), top + Vector2(35.0, -31.0), top + Vector2(0.0, 17.0)
		]
		draw_colored_polygon(shade, Color(Palette.BACKGROUND_DEEP, 0.6))
		draw_colored_polygon(rim, Palette.TEXT)
		draw_colored_polygon(tip, color)
	if full <= 0.0:
		return
	var font: Font = get_theme_font(&"font", &"BigLabel")
	var text: String = tr("TAG_YOU") if mine else _names[who].left(LONGEST)
	var wide: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x
	var plate: Rect2 = Rect2(
		at + Vector2(-wide * 0.5 - 18.0, -HEIGHT - (22.0 if mine else 0.0)),
		Vector2(wide + 36.0, HEIGHT)
	)
	if mine:
		plate.position.y -= 14.0
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = Color(color if mine else Palette.BACKGROUND_DEEP, 0.92 * full)
	box.border_color = Color(Palette.TEXT if mine else color, full)
	box.set_border_width_all(4)
	box.set_corner_radius_all(16)
	draw_style_box(box, plate)
	draw_string(
		font,
		plate.position + Vector2(18.0, HEIGHT * 0.5 + 11.0),
		text,
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		FONT_SIZE,
		Color(Palette.TEXT, full)
	)
