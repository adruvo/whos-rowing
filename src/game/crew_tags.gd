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
## Between two plates that would cover each other.
const GAP: float = 6.0

var cue: TroubleCue = TroubleCue.new()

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
	add_child(cue)


func setup(world: WorldView) -> void:
	_world = world


func update(
	snapshot: LegSnapshot, slot: int, names: PackedStringArray, river_seconds: float
) -> void:
	_snapshot = snapshot
	_slot = slot
	_names = names
	_full = clampf(NAMES_SECONDS - river_seconds, 0.0, 1.0)
	cue.update(snapshot, slot, _world, get_process_delta_time())
	queue_redraw()


func _draw() -> void:
	if _snapshot == null:
		return
	_draw_guide()
	if _names.size() < 2:
		return
	var whose: PackedInt32Array = PackedInt32Array()
	var points: PackedVector2Array = PackedVector2Array()
	var fulls: PackedFloat32Array = PackedFloat32Array()
	var plates: Array[Rect2] = []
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
		var at: Vector2 = _world.project(point, lift)
		whose.append(who)
		points.append(at)
		fulls.append(1.0 if swims else _full)
		plates.append(_plate(who, at))
	# Four heads are close together, so are their names: they step aside for each other.
	plates = spread(plates)
	for index: int in whose.size():
		if whose[index] == _slot:
			_draw_arrow(points[index], CharacterModel.shirt_of(_slot))
		if fulls[index] > 0.0:
			_draw_plate(whose[index], plates[index], fulls[index])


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


## The same plates, moved sideways until none covers another.
static func spread(plates: Array[Rect2]) -> Array[Rect2]:
	var moved: Array[Rect2] = plates.duplicate()
	for attempt: int in 6:
		var clear: bool = true
		for a: int in moved.size():
			for b: int in range(a + 1, moved.size()):
				var both: Rect2 = moved[a].intersection(moved[b])
				if both.size.x <= 0.0 or both.size.y <= 0.0:
					continue
				clear = false
				var left: float = moved[a].get_center().x - moved[b].get_center().x
				var push: float = (both.size.x * 0.5 + GAP * 0.5) * (1.0 if left > 0.0 else -1.0)
				moved[a].position.x += push
				moved[b].position.x -= push
		if clear:
			break
	return moved


## Big enough to find the own rower among four at a glance, long after the names.
func _draw_arrow(at: Vector2, color: Color) -> void:
	# Behind the camera a point lies so far out that the three corners are one.
	if not get_viewport_rect().grow(200.0).has_point(at):
		return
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


func _text_of(who: int) -> String:
	return tr("TAG_YOU") if who == _slot else _names[who].left(LONGEST)


func _plate(who: int, at: Vector2) -> Rect2:
	var mine: bool = who == _slot
	var font: Font = get_theme_font(&"font", &"BigLabel")
	var text: String = _text_of(who)
	var wide: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x
	var plate: Rect2 = Rect2(
		at + Vector2(-wide * 0.5 - 18.0, -HEIGHT - (22.0 if mine else 0.0)),
		Vector2(wide + 36.0, HEIGHT)
	)
	if mine:
		plate.position.y -= 14.0
	return plate


func _draw_plate(who: int, plate: Rect2, full: float) -> void:
	var mine: bool = who == _slot
	var color: Color = CharacterModel.shirt_of(who)
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = Color(color if mine else Palette.BACKGROUND_DEEP, 0.92 * full)
	box.border_color = Color(Palette.TEXT if mine else color, full)
	box.set_border_width_all(4)
	box.set_corner_radius_all(16)
	draw_style_box(box, plate)
	draw_string(
		get_theme_font(&"font", &"BigLabel"),
		plate.position + Vector2(18.0, HEIGHT * 0.5 + 11.0),
		_text_of(who),
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		FONT_SIZE,
		Color(Palette.TEXT, full)
	)
