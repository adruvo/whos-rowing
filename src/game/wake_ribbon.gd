class_name WakeRibbon
extends Node2D
## The wake of the boat in the map of WaterMarks: two waves that open from the bow like a V and the
## churned trail behind the stern, each in one piece along the way the boat came. It bends when the
## boat turns, and how long, wide and white it is tells how fast the crew rows.
##
## Single pieces of a wave that only happen to line up never made a clear V, and fast water carried
## them away under the boat.

## A new place of the wake every so many metres through the water, and how many are kept.
const STEP: float = 0.6
const KEEP: int = 44
## How fast the arms run aside, as a share of how fast the boat went: the opening of the V.
const OPEN: float = 0.36
## 1 / length of (1, OPEN).
const LEAN: float = 0.94089
## The arms begin this far before the middle of the boat, the trail this far behind it (m).
const BOW: float = 2.7
const STERN: float = 3.0
const BEAM: float = 0.85
## Slower than SLOW through the water leaves nothing, FAST the whole wake (m/s). A crew that
## rows well makes about 2 m/s through the water, the rest of its speed is the current.
const SLOW: float = 0.3
const FAST: float = 2.6
## The wake is worked out anew so often (s). On a faster screen it only moves with the map between
## two times: the boat gets less than a pixel of the map ahead of it.
const REDRAW: float = 0.014
## A boat that was somewhere else a frame ago was put there.
const JUMP: float = 3.0

## One item for the waves, one for the foam.
var _waves: RID
var _foam: RID
var _paints: Array[ShaderMaterial] = []

## Newest last. The place of the boat, the way it went (a unit vector), how the water runs there.
var _at: PackedVector2Array = PackedVector2Array()
var _ahead: PackedVector2Array = PackedVector2Array()
var _flow: PackedVector2Array = PackedVector2Array()
## Birth, speed through the water, power 0..1, metres since the start.
var _more: PackedVector4Array = PackedVector4Array()
var _run: float = 0.0
## When it was drawn and what was in the middle of the map then.
var _drawn_at: float = -1.0
var _drawn_middle: Vector2 = Vector2.ZERO
## What was drawn last: corners, their colors and places in the shader, and the triangles.
var _arms: PackedVector2Array = PackedVector2Array()
var _arm_uv: PackedVector2Array = PackedVector2Array()
var _arm_color: PackedColorArray = PackedColorArray()
var _arm_row: PackedInt32Array = PackedInt32Array()
var _trail: PackedVector2Array = PackedVector2Array()
var _trail_uv: PackedVector2Array = PackedVector2Array()
var _trail_color: PackedColorArray = PackedColorArray()
var _trail_row: PackedInt32Array = PackedInt32Array()
var _last: Vector2 = Vector2.INF
var _shown: bool = false


func _init() -> void:
	name = "WakeRibbon"
	_waves = _item(preload("res://src/game/wake_wave.gdshader"))
	_foam = _item(preload("res://src/game/wake_foam.gdshader"))
	_paints[1].set_shader_parameter("foam_map", Look.FOAM)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		RenderingServer.free_rid(_waves)
		RenderingServer.free_rid(_foam)


## How much wake a speed through the water makes, 0..1.
static func power_of(way: float) -> float:
	return smoothstep(SLOW, FAST, absf(way))


## How long a piece of the wake can be seen (s).
static func life_of(power: float) -> float:
	return 3.0 + 5.5 * power


## Half of the opening between the arms, so long after the boat was there.
static func opening(way: float, age: float) -> float:
	return BEAM + absf(way) * OPEN * age


func clear() -> void:
	_at.clear()
	_ahead.clear()
	_flow.clear()
	_more.clear()
	_last = Vector2.INF
	_hide()


## Whether there is anything to see.
func is_empty() -> bool:
	return _at.is_empty()


## Once per frame. at: the boat in world x and z, ahead: where it goes, way: how fast through the
## water, now: WaterShape.clock. afloat: false in the air and at the dock.
func follow(
	at: Vector2, ahead: Vector2, way: float, flow: Vector2, now: float, afloat: bool
) -> void:
	if _last != Vector2.INF and at.distance_to(_last) > JUMP:
		clear()
	var gone: float = 0.0 if _last == Vector2.INF else absf(way) * maxf(now - _born_last(now), 0.0)
	_last = at
	var power: float = power_of(way) if afloat else 0.0
	if _at.is_empty():
		if power > 0.0:
			_add(at, ahead, way, flow, now, 0.0)
	elif gone >= STEP or (power <= 0.0 and _more[-1].z > 0.0):
		_run += gone
		_add(at, ahead, way, flow, now, power)
	while not _at.is_empty() and now - _more[0].x > life_of(_more[0].z):
		_drop_first()


func _born_last(now: float) -> float:
	return now if _more.is_empty() else _more[-1].x


func _add(at: Vector2, ahead: Vector2, way: float, flow: Vector2, now: float, power: float) -> void:
	_at.append(at)
	_ahead.append(ahead * (1.0 if way >= 0.0 else -1.0))
	_flow.append(flow)
	_more.append(Vector4(now, absf(way), power, _run))
	if _at.size() > KEEP:
		_drop_first()


func _drop_first() -> void:
	_at.remove_at(0)
	_ahead.remove_at(0)
	_flow.remove_at(0)
	_more.remove_at(0)


## Draws the wake as it is now. middle: the place in the middle of the map, scale: pixels per metre,
## half: half of the map in pixels. at, ahead and way: the boat now, the wake begins at it.
func paint(
	middle: Vector2,
	scale_by: float,
	half: float,
	at: Vector2,
	ahead: Vector2,
	way: float,
	now: float
) -> void:
	if _at.size() < 2:
		_hide()
		return
	if _shown and now >= _drawn_at and now - _drawn_at < REDRAW:
		_slide((_drawn_middle - middle) * scale_by)
		return
	_drawn_at = now
	_drawn_middle = middle
	_slide(Vector2.ZERO)
	# In script, so arrays of the right size and nothing worked out twice.
	var kept: int = _at.size()
	var count: int = kept + 1
	if _arms.size() != count * 4:
		_resize(count)
	var centre: Vector2 = Vector2(half, half) - middle * scale_by
	var speed: float = absf(way)
	var along: Vector2 = ahead * (1.0 if way >= 0.0 else -1.0)
	var place: Vector2 = at
	var more: Vector4 = Vector4(now, speed, _more[-1].z, _run + speed * (now - _more[-1].x))
	# From the boat back to the oldest place.
	for index: int in range(kept, -1, -1):
		if index < kept:
			more = _more[index]
			along = _ahead[index]
			place = _at[index] + _flow[index] * (now - more.x)
		var age: float = now - more.x
		var power: float = more.z
		var part: float = clampf(age / life_of(power), 0.0, 1.0)
		var left: float = power * (1.0 - part) * (1.0 - part * 0.4)
		var right: Vector2 = Vector2(-along.y, along.x)
		var middle_of: Vector2 = centre + place * scale_by
		# Across the arms: they run aside and a little ahead.
		var out_right: Vector2 = (right + along * OPEN) * LEAN
		var out_left: Vector2 = (along * OPEN - right) * LEAN
		var wide: float = (0.9 + 0.55 * age) * (0.7 + 0.3 * power) * scale_by
		var open: float = (opening(more.y, age) - BEAM * exp(-age * 5.0)) * scale_by
		var bow: Vector2 = middle_of + along * (BOW * scale_by)
		var first: int = index * 4
		var crest: Vector2 = bow - right * open
		_arms[first] = crest - out_left * wide
		_arms[first + 1] = crest + out_left * wide
		crest = bow + right * open
		_arms[first + 2] = crest - out_right * wide
		_arms[first + 3] = crest + out_right * wide
		var color: Color = Color(left, out_left.x * 0.5 + 0.5, out_left.y * 0.5 + 0.5, part)
		_arm_color[first] = color
		_arm_color[first + 1] = color
		color = Color(left, out_right.x * 0.5 + 0.5, out_right.y * 0.5 + 0.5, part)
		_arm_color[first + 2] = color
		_arm_color[first + 3] = color
		var uv: Vector2 = Vector2(-1.0, more.w)
		_arm_uv[first] = uv
		_arm_uv[first + 2] = uv
		uv.x = 1.0
		_arm_uv[first + 1] = uv
		_arm_uv[first + 3] = uv
		first = index * 2
		var stern: Vector2 = middle_of - along * (STERN * scale_by)
		var broad: Vector2 = right * ((1.15 + (0.25 + 0.4 * power) * age) * scale_by)
		_trail[first] = stern - broad
		_trail[first + 1] = stern + broad
		color = Color(left, 0.5, 0.5, part)
		_trail_color[first] = color
		_trail_color[first + 1] = color
		# The foam shader tells the trail from the arms by the metres: they are negative.
		uv.y = -1.0 - more.w
		_trail_uv[first + 1] = uv
		uv.x = -1.0
		_trail_uv[first] = uv
	RenderingServer.canvas_item_clear(_waves)
	RenderingServer.canvas_item_clear(_foam)
	RenderingServer.canvas_item_add_triangle_array(_waves, _arm_row, _arms, _arm_color, _arm_uv)
	RenderingServer.canvas_item_add_triangle_array(_foam, _arm_row, _arms, _arm_color, _arm_uv)
	RenderingServer.canvas_item_add_triangle_array(
		_foam, _trail_row, _trail, _trail_color, _trail_uv
	)
	_shown = true


func _slide(by: Vector2) -> void:
	var moved: Transform2D = Transform2D(0.0, by)
	RenderingServer.canvas_item_set_transform(_waves, moved)
	RenderingServer.canvas_item_set_transform(_foam, moved)


## Room for so many places, and which corners make the triangles between them.
func _resize(count: int) -> void:
	_arms.resize(count * 4)
	_arm_uv.resize(count * 4)
	_trail.resize(count * 2)
	_trail_uv.resize(count * 2)
	_arm_color.resize(count * 4)
	_trail_color.resize(count * 2)
	_arm_row = _strips(count, 2)
	_trail_row = _strips(count, 1)


## strips: how many run side by side, two corners each per place.
static func _strips(count: int, strips: int) -> PackedInt32Array:
	var row: int = strips * 2
	var indices: PackedInt32Array = PackedInt32Array()
	for place: int in count - 1:
		for strip: int in strips:
			var first: int = place * row + strip * 2
			indices.append_array(
				[first, first + 1, first + row, first + 1, first + row + 1, first + row]
			)
	return indices


func _hide() -> void:
	if _shown:
		RenderingServer.canvas_item_clear(_waves)
		RenderingServer.canvas_item_clear(_foam)
		_shown = false


func _item(shader: Shader) -> RID:
	var item: RID = RenderingServer.canvas_item_create()
	RenderingServer.canvas_item_set_parent(item, get_canvas_item())
	var ink: ShaderMaterial = ShaderMaterial.new()
	ink.shader = shader
	_paints.append(ink)
	RenderingServer.canvas_item_set_material(item, ink.get_rid())
	return item
