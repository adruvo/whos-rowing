class_name WaterMarks
extends SubViewport
## What the boat, the oars and everything that falls in do to the surface: a map of the water around
## the boat, seen from above, that water.gdshader reads. Red is how much air is in the water
## (foam), green and blue which way it leans, so waves of the wake bend the light like all the
## others. Nothing white is laid on top of the water any more.
##
## Every mark is set once and moves by itself in its shader (marks_wave, marks_foam). One draw
## call for all waves and one for all foam.

enum Kind { CREST, RING, WHIRL }

## The map covers so much river (m) and is so sharp (pixels).
const METRES: float = 40.0
const PIXELS: int = 640
const PIXELS_LOW: int = 384
## The boat lies this far behind the middle (m): most of the picture is ahead of it.
const AHEAD: float = 8.0
const WAVES: int = 220
const PATCHES: int = 300
## How far off the edge of the map a mark may still matter (m).
const MARGIN: float = 4.0

var _waves: MultiMesh
var _patches: MultiMesh
var _next_wave: int = 0
var _next_patch: int = 0
var _busy_until: float = -1.0
var _middle: Vector2 = Vector2.ZERO
var _wake: WakeRibbon


func _init() -> void:
	var across: int = PIXELS_LOW if Look.is_low() else PIXELS
	size = Vector2i(across, across)
	disable_3d = true
	transparent_bg = false
	gui_disable_input = true
	render_target_update_mode = SubViewport.UPDATE_ONCE
	render_target_clear_mode = SubViewport.CLEAR_MODE_ALWAYS
	var still: ColorRect = ColorRect.new()
	still.color = Color(0.0, 0.5, 0.5)
	still.size = Vector2(size)
	add_child(still)
	_wake = WakeRibbon.new()
	add_child(_wake)
	_waves = _crowd(WAVES, preload("res://src/game/marks_wave.gdshader"))
	_patches = _crowd(PATCHES, preload("res://src/game/marks_foam.gdshader"))
	clear()


func clear() -> void:
	_busy_until = -1.0
	_wake.clear()
	var gone: Transform2D = Transform2D(Vector2(-1000.0, 0.01), Vector2.ZERO, Vector2.ZERO)
	for crowd: MultiMesh in [_waves, _patches]:
		for index: int in crowd.instance_count:
			crowd.set_instance_transform_2d(index, gone)
	render_target_update_mode = SubViewport.UPDATE_ONCE


## The map moves with the boat, in whole pixels or everything in it would shimmer. Call once per
## frame. at: the boat, in world x and z.
func follow(at: Vector2) -> void:
	var step: float = METRES / float(size.x)
	_middle = (at + Vector2(0.0, -AHEAD)).snapped(Vector2(step, step))
	RenderingServer.global_shader_parameter_set(
		"marks_place", Vector4(_middle.x, _middle.y, METRES, float(size.x))
	)
	var is_busy: bool = WaterShape.clock < _busy_until + 0.1 or not _wake.is_empty()
	render_target_update_mode = (
		SubViewport.UPDATE_ALWAYS if is_busy else SubViewport.UPDATE_DISABLED
	)


## The wake of the boat, once per frame after follow. ahead: where the bow points, way: how fast the
## boat goes that way through the water, flow: how the water runs.
func wake(at: Vector2, ahead: Vector2, way: float, flow: Vector2, afloat: bool) -> void:
	_wake.follow(at, ahead, way, flow, WaterShape.clock, afloat)
	_wake.paint(
		_middle, float(size.x) / METRES, float(size.x) * 0.5, at, ahead, way, WaterShape.clock
	)


## Whether a mark at this place would be on the map.
func has(at: Vector2) -> bool:
	var off: Vector2 = (at - _middle).abs()
	return maxf(off.x, off.y) < METRES * 0.5 + MARGIN


## A short piece of a wave that travels along way (a unit vector). length: half of it (m), wide:
## from the crest to the trough. drift: how fast it goes (m/s).
func crest(
	at: Vector2,
	way: Vector2,
	drift: Vector2,
	length: float,
	wide: float,
	strength: float,
	life: float
) -> void:
	_wave(at, drift, life, Color(Kind.CREST, length, randf()), Color(wide, strength, way.x, way.y))


## A circle that runs outward at speed m/s.
func ring(
	at: Vector2, drift: Vector2, speed: float, wide: float, strength: float, life: float
) -> void:
	_wave(at, drift, life, Color(Kind.RING, speed, randf()), Color(wide, strength, 0.0, 0.0))


## The water an oar let go of turns for a while. turn: how fast, the sign says which way.
func whirl(
	at: Vector2, drift: Vector2, turn: float, wide: float, strength: float, life: float
) -> void:
	_wave(at, drift, life, Color(Kind.WHIRL, turn, randf()), Color(wide, strength, 0.0, 0.0))


## Air in the water. along: the way the patch is long in, as long as it is longer than wide.
func foam(
	at: Vector2,
	drift: Vector2,
	wide: float,
	much: float,
	life: float,
	along: Vector2 = Vector2.RIGHT
) -> void:
	if not has(at):
		return
	_patches.set_instance_transform_2d(
		_next_patch, Transform2D(Vector2(WaterShape.clock, life), drift, at)
	)
	_patches.set_instance_color(_next_patch, Color(randf(), 0.0, 0.0))
	_patches.set_instance_custom_data(_next_patch, Color(wide, much, along.x, along.y))
	_next_patch = (_next_patch + 1) % PATCHES
	_busy_until = maxf(_busy_until, WaterShape.clock + life)


func _wave(at: Vector2, drift: Vector2, life: float, color: Color, custom: Color) -> void:
	if not has(at):
		return
	_waves.set_instance_transform_2d(
		_next_wave, Transform2D(Vector2(WaterShape.clock, life), drift, at)
	)
	_waves.set_instance_color(_next_wave, color)
	_waves.set_instance_custom_data(_next_wave, custom)
	_next_wave = (_next_wave + 1) % WAVES
	_busy_until = maxf(_busy_until, WaterShape.clock + life)


func _crowd(count: int, shader: Shader) -> MultiMesh:
	var quad: QuadMesh = QuadMesh.new()
	var crowd: MultiMesh = MultiMesh.new()
	crowd.transform_format = MultiMesh.TRANSFORM_2D
	crowd.use_colors = true
	crowd.use_custom_data = true
	crowd.mesh = quad
	crowd.instance_count = count
	var paint: ShaderMaterial = ShaderMaterial.new()
	paint.shader = shader
	var node: MultiMeshInstance2D = MultiMeshInstance2D.new()
	node.multimesh = crowd
	node.material = paint
	# The places are metres of the river, the shader brings them to the map: the engine must not
	# leave the marks out because their numbers lie outside of it.
	RenderingServer.canvas_item_set_custom_rect(
		node.get_canvas_item(), true, Rect2(-1.0e5, -1.0e5, 2.0e5, 2.0e5)
	)
	add_child(node)
	return crowd
