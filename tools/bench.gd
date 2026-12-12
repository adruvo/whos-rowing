extends Node
## Performance bench: spawns N pooled sprites, moves them every frame and prints frame
## times and Performance monitors. Copy this pattern to measure a real game's hot path.
##
## Run: tools\bench.cmd 5000          (or: godot --path . -- --bench=5000)
## Works with --headless too (then only script time is measured, nothing is drawn).

const WARMUP_FRAMES: int = 60
const MEASURED_FRAMES: int = 300
const RECYCLED_PER_FRAME: int = 20

## Object count from --bench=N.
var argument: String = "2000"

var _pool: ObjectPool
var _layer: Node2D
var _live: Array[Sprite2D] = []
var _velocity: PackedVector2Array = PackedVector2Array()
var _frame: int = 0
var _frame_usec: PackedInt64Array = PackedInt64Array()
var _last_usec: int = 0
var _texture: GradientTexture2D
var _rng: SimRng = SimRng.new(42)
var _bounds: Vector2 = Vector2(1920.0, 1080.0)


func _ready() -> void:
	var count: int = maxi(argument.to_int(), 1)
	var scene: Node = get_tree().current_scene
	if scene is CanvasItem:
		var canvas: CanvasItem = scene
		canvas.visible = false
	if scene != null:
		scene.process_mode = Node.PROCESS_MODE_DISABLED
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	_texture = GradientTexture2D.new()
	_texture.gradient = Gradient.new()
	_texture.width = 16
	_texture.height = 16
	_layer = Node2D.new()
	add_child(_layer)
	_pool = ObjectPool.new(_create_sprite, _reset_sprite, count)
	_pool.prewarm(count)
	for index: int in count:
		_spawn()
	_last_usec = Time.get_ticks_usec()


func _process(delta: float) -> void:
	for index: int in _live.size():
		var sprite: Sprite2D = _live[index]
		var position: Vector2 = sprite.position + _velocity[index] * delta
		if position.x < 0.0 or position.x > _bounds.x:
			_velocity[index].x = -_velocity[index].x
		if position.y < 0.0 or position.y > _bounds.y:
			_velocity[index].y = -_velocity[index].y
		sprite.position = position
	# Release and acquire a few each frame, the way bullets or particles would.
	for index: int in mini(RECYCLED_PER_FRAME, _live.size()):
		_pool.release(_live[index])
		var sprite: Sprite2D = _pool.acquire()
		sprite.visible = true
		_live[index] = sprite

	var now: int = Time.get_ticks_usec()
	_frame += 1
	if _frame > WARMUP_FRAMES:
		_frame_usec.append(now - _last_usec)
	_last_usec = now
	if _frame >= WARMUP_FRAMES + MEASURED_FRAMES:
		_report()
		get_tree().quit(0)


func _create_sprite() -> Sprite2D:
	var sprite: Sprite2D = Sprite2D.new()
	sprite.texture = _texture
	sprite.visible = false
	_layer.add_child(sprite)
	return sprite


func _reset_sprite(sprite: Sprite2D) -> void:
	sprite.visible = false


func _spawn() -> void:
	var sprite: Sprite2D = _pool.acquire()
	sprite.visible = true
	sprite.position = Vector2(_rng.range_float(0.0, _bounds.x), _rng.range_float(0.0, _bounds.y))
	_live.append(sprite)
	_velocity.append(Vector2.RIGHT.rotated(_rng.range_float(0.0, TAU)) * 240.0)


func _report() -> void:
	var sorted: Array = Array(_frame_usec)
	sorted.sort()
	var total: int = 0
	for value: int in _frame_usec:
		total += value
	var average_ms: float = float(total) / float(_frame_usec.size()) / 1000.0
	var p95: int = sorted[int(float(sorted.size()) * 0.95)]
	var worst: int = sorted[sorted.size() - 1]
	print("BENCH objects=%d frames=%d" % [_live.size(), _frame_usec.size()])
	print("BENCH frame ms: avg=%.3f p95=%.3f max=%.3f" % [average_ms, p95 / 1000.0, worst / 1000.0])
	print("BENCH avg fps: %.1f" % (1000.0 / maxf(average_ms, 0.001)))
	print(
		(
			"BENCH monitors: process_ms=%.3f nodes=%d draw_calls=%d static_mem_mb=%.1f"
			% [
				Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0,
				int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
				int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
				Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0,
			]
		)
	)
	print("BENCH pool: created=%d idle=%d" % [_pool.total_created, _pool.idle_count()])
