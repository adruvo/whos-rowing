extends Node
## Performance bench of the real game: the last leg of the hardest river (longest, most
## rocks and scenery) with a full boat, driven by the AutoPilot, vsync off. Prints frame
## times, Performance monitors and the cost of one sim tick.
##
## Run: tools\bench.cmd [frames] [WxH] [--river=N] [--quality=0]
## (or: godot --path . -- --bench=600)
## --census lists what the triangles are spent on, by kind of thing in front of the camera.
## Works with --headless too (then only script time is measured, nothing is drawn).

const WARMUP_FRAMES: int = 90
const SEED: int = 4242
const SIM_TICKS: int = 3000

## Measured frame count from --bench=N.
var argument: String = "600"

var _frames_wanted: int = 600
var _frame: int = -1
var _frame_usec: PackedInt64Array = PackedInt64Array()
var _last_usec: int = 0
var _label: String = ""
var _gpu_msec: float = 0.0
var _cpu_msec: float = 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_frames_wanted = maxi(argument.to_int(), 60)
	Settings.use_path("user://bench_settings.cfg")
	Save.use_path("user://bench_save.json")
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	# A late voyage: every add-on bought, so the boat has the most seats and parts.
	var arguments: PackedStringArray = OS.get_cmdline_user_args()
	var river_text: String = DevTools.argument(arguments, "--river")
	var river: int = RiverDefs.count() - 1
	if not river_text.is_empty():
		river = clampi(river_text.to_int(), 0, RiverDefs.count() - 1)
	# --quality=0 to 2: the graphics setting. Older builds do not have it.
	var quality: String = DevTools.argument(arguments, "--quality")
	if not quality.is_empty() and Settings.has_method("set_graphics"):
		Settings.call("set_graphics", quality.to_int() + 1)
	_label = "river %d quality %s" % [river, quality if not quality.is_empty() else "default"]
	var voyage: VoyageSim = VoyageSim.create(river, 4, SEED)
	voyage.leg_index = RiverDefs.leg_count(river) - 2
	for id: String in ShopCatalog.IDS:
		voyage.upgrades[id] = ShopCatalog.max_level(id)
	voyage.phase = VoyageSim.Phase.SHOP
	GameSession.seed_value = SEED
	GameSession.start_solo(river, voyage.to_dict())
	SceneRouter.go_to_game()
	await get_tree().create_timer(1.5).timeout
	var game: Game = get_tree().current_scene as Game
	if game == null:
		printerr("BENCH FAIL: the game scene did not open")
		get_tree().quit(1)
		return
	game.command_ready()
	game.pilots[0] = AutoPilot.new(0, 7, 0.1)
	# Skip the loading at the dock, then measure in the river.
	Engine.time_scale = 6.0
	while game.voyage.leg.phase == LegSim.Phase.DOCK or game.voyage.leg.progress() < 0.25:
		await get_tree().process_frame
	Engine.time_scale = 1.0
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	_frame = 0
	_last_usec = Time.get_ticks_usec()


func _process(_delta: float) -> void:
	if _frame < 0:
		return
	var now: int = Time.get_ticks_usec()
	_frame += 1
	if _frame > WARMUP_FRAMES:
		_frame_usec.append(now - _last_usec)
		var view: RID = get_viewport().get_viewport_rid()
		_gpu_msec += RenderingServer.viewport_get_measured_render_time_gpu(view)
		_cpu_msec += RenderingServer.viewport_get_measured_render_time_cpu(view)
	_last_usec = now
	if _frame >= WARMUP_FRAMES + _frames_wanted:
		_frame = -1
		_report()
		get_tree().quit(0)


func _report() -> void:
	var sorted: Array = Array(_frame_usec)
	sorted.sort()
	var total: int = 0
	for value: int in _frame_usec:
		total += value
	var average_ms: float = float(total) / float(_frame_usec.size()) / 1000.0
	var p95: int = sorted[int(float(sorted.size()) * 0.95)]
	var worst: int = sorted[sorted.size() - 1]
	var size: Vector2i = get_window().size
	print(
		(
			"BENCH %s %s frames=%d window=%dx%d vsync off"
			% [
				_label,
				RenderingServer.get_current_rendering_method(),
				_frame_usec.size(),
				size.x,
				size.y
			]
		)
	)
	print("BENCH frame ms: avg=%.3f p95=%.3f max=%.3f" % [average_ms, p95 / 1000.0, worst / 1000.0])
	print(
		(
			"BENCH drawing: gpu_ms=%.3f cpu_ms=%.3f"
			% [_gpu_msec / float(_frame_usec.size()), _cpu_msec / float(_frame_usec.size())]
		)
	)
	print("BENCH avg fps: %.1f" % (1000.0 / maxf(average_ms, 0.001)))
	print(
		(
			"BENCH monitors: process_ms=%.3f nodes=%d draw_calls=%d static_mem_mb=%.1f"
			% [
				Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0,
				int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
				int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
				Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0
			]
		)
	)
	print(
		(
			"BENCH scene: triangles=%d objects=%d video_mb=%.0f textures_mb=%.0f buffers_mb=%.0f"
			% [
				int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)),
				int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)),
				Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0,
				Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0,
				Performance.get_monitor(Performance.RENDER_BUFFER_MEM_USED) / 1048576.0
			]
		)
	)
	var view: RID = get_viewport().get_viewport_rid()
	var kind: RenderingServer.ViewportRenderInfo = (
		RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME
	)
	print(
		(
			"BENCH triangles: picture %d, shadows %d"
			% [
				RenderingServer.viewport_get_render_info(
					view, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, kind
				),
				RenderingServer.viewport_get_render_info(
					view, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW, kind
				)
			]
		)
	)
	if OS.get_cmdline_user_args().has("--census"):
		_census()
	print("BENCH sim: %.1f us per tick (4 seats, 30 ticks per second)" % _sim_cost())


## Triangles by kind: everything that stands at least partly in front of the camera, near
## enough to be drawn.
func _census() -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	var walls: Array[Plane] = camera.get_frustum()
	var sums: Dictionary[String, int] = {}
	var counts: Dictionary[String, int] = {}
	for found: Node in get_tree().root.find_children("*", "GeometryInstance3D", true, false):
		var node: GeometryInstance3D = found
		if not node.is_visible_in_tree():
			continue
		var box: AABB = node.global_transform * node.get_aabb()
		var away: float = camera.global_position.distance_to(box.get_center())
		if node.visibility_range_end > 0.0 and away > node.visibility_range_end:
			continue
		if away < node.visibility_range_begin:
			continue
		if walls.any(
			func(wall: Plane) -> bool: return wall.is_point_over(box.get_support(-wall.normal))
		):
			continue
		var triangles: int = 0
		if node is MultiMeshInstance3D:
			var crowd: MultiMesh = (node as MultiMeshInstance3D).multimesh
			if crowd != null and crowd.mesh != null:
				triangles = _triangles(crowd.mesh) * crowd.instance_count
		elif node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
			triangles = _triangles((node as MeshInstance3D).mesh)
		var script: Script = node.get_parent().get_script()
		var home: String = script.resource_path.get_file() if script != null else "-"
		var label: String = "%s %s" % [home, String(node.name).rstrip("0123456789 ")]
		if node.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			label += ", throws a shadow"
		sums[label] = sums.get(label, 0) + triangles
		counts[label] = counts.get(label, 0) + 1
	var labels: Array[String] = sums.keys()
	labels.sort_custom(func(a: String, b: String) -> bool: return sums[a] > sums[b])
	for label: String in labels.slice(0, 24):
		print("BENCH census: %7d in %3d  %s" % [sums[label], counts[label], label])


func _triangles(mesh: Mesh) -> int:
	var sum: int = 0
	for surface: int in mesh.get_surface_count():
		if mesh is ArrayMesh:
			var made: ArrayMesh = mesh
			var corners: int = made.surface_get_array_index_len(surface)
			sum += (corners if corners > 0 else made.surface_get_array_len(surface)) / 3
	return sum


## Average cost of one VoyageSim step, measured outside the scene.
func _sim_cost() -> float:
	var voyage: VoyageSim = VoyageSim.create(RiverDefs.count() - 1, 4, SEED)
	var pilots: Array[AutoPilot] = []
	var inputs: Array[PlayerInput] = []
	for slot: int in 4:
		pilots.append(AutoPilot.new(slot, 7 + slot, 0.1))
		inputs.append(PlayerInput.new())
	var started: int = Time.get_ticks_usec()
	var ticks: int = 0
	while ticks < SIM_TICKS and voyage.phase == VoyageSim.Phase.LEG:
		for slot: int in 4:
			inputs[slot] = pilots[slot].step(voyage.leg)
		voyage.step(inputs)
		ticks += 1
	return float(Time.get_ticks_usec() - started) / float(maxi(ticks, 1))
