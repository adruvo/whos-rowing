extends Node
## Finds frames that take too long the first time something is drawn: menu, the last leg of a
## river with everything on it (falls, landings, people in the water), the pay slip. Every
## frame over LIMIT is printed with the shaders and pipelines compiled in it, and the load times.
##
## Run: tools\hitches.cmd [river] [WxH] [--quality=0]
## --start stops when the menu river is there, --build when the first leg is.
## A machine that never saw the game: start it with APPDATA set to an empty folder, so there
## is no shader cache. The graphics driver may still keep its own.

const LIMIT_MSEC: float = 50.0
const SEED: int = 4242

## River from --hitches=N.
var argument: String = "3"

var _where: String = "start"
var _last_usec: int = 0
var _compiled: PackedInt64Array = PackedInt64Array()
var _long: int = 0
var _worst: float = 0.0
var _watching: bool = false
## Every frame while the leg is built (ms).
var _loading: PackedFloat32Array = PackedFloat32Array()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Settings.use_path("user://bench_settings.cfg")
	Save.use_path("user://bench_save.json")
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 120
	Settings.data.welcomed = true
	var quality: String = DevTools.argument(OS.get_cmdline_user_args(), "--quality")
	if not quality.is_empty():
		Settings.set_graphics(quality.to_int() + 1)
	_run()


func _run() -> void:
	await get_tree().process_frame
	print("HITCH menu scene after %d ms" % Time.get_ticks_msec())
	_watching = true
	_where = "menu, covered"
	var backdrop: Node = get_tree().current_scene.get_node_or_null("Backdrop")
	while backdrop is MenuBackdrop and (backdrop as MenuBackdrop).is_covered():
		await get_tree().process_frame
	print("HITCH menu river shown after %d ms" % Time.get_ticks_msec())
	for mark: String in BootClock.report():
		print("HITCH start: " + mark)
	_where = "menu"
	if OS.get_cmdline_user_args().has("--start"):
		get_tree().quit(0)
		return
	await get_tree().create_timer(3.0).timeout
	var river: int = clampi(argument.to_int(), 0, RiverDefs.count() - 1)
	var voyage: VoyageSim = VoyageSim.create(river, 2, SEED)
	voyage.leg_index = RiverDefs.leg_count(river) - 2
	voyage.phase = VoyageSim.Phase.SHOP
	GameSession.seed_value = SEED
	GameSession.start_solo(river, voyage.to_dict())
	var started: int = Time.get_ticks_msec()
	_where = "loading"
	SceneRouter.go_to_game()
	while not get_tree().current_scene is Game:
		await get_tree().process_frame
	var game: Game = get_tree().current_scene as Game
	while game.world.is_loading():
		await get_tree().process_frame
	game.command_ready()
	while game.curtain.is_down() or game.voyage.phase != VoyageSim.Phase.LEG:
		await get_tree().process_frame
	print("HITCH river %d shown %d ms after the click" % [river, Time.get_ticks_msec() - started])
	var slow: int = 0
	var longest: float = 0.0
	for spent: float in _loading:
		slow += 1 if spent > 25.0 else 0
		longest = maxf(longest, spent)
	print(
		(
			"HITCH leg built in %d frames, %d over 25 ms, the longest %.0f ms"
			% [_loading.size(), slow, longest]
		)
	)
	if OS.get_cmdline_user_args().has("--build"):
		get_tree().quit(0)
		return
	_where = "dock"
	game.pilots[0] = AutoPilot.new(0, 7, 0.1)
	Engine.time_scale = 2.0
	while game.voyage.phase == VoyageSim.Phase.LEG:
		var leg: LegSim = game.voyage.leg
		_where = "%s at %d m" % [LegSim.Phase.find_key(leg.phase), roundi(leg.boat.position.y)]
		await get_tree().process_frame
	Engine.time_scale = 1.0
	_where = "result"
	await get_tree().create_timer(4.0).timeout
	_watching = false
	print("HITCH done: %d frames over %.0f ms, the longest %.0f ms" % [_long, LIMIT_MSEC, _worst])
	get_tree().quit(0)


func _process(_delta: float) -> void:
	var now: int = Time.get_ticks_usec()
	var msec: float = float(now - _last_usec) / 1000.0
	_last_usec = now
	if _where == "loading":
		_loading.append(msec)
	var counts: PackedInt64Array = [
		_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_CANVAS),
		_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_MESH),
		_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SURFACE),
		_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_DRAW),
		_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SPECIALIZATION)
	]
	if _watching and msec > LIMIT_MSEC and not _compiled.is_empty():
		_long += 1
		_worst = maxf(_worst, msec)
		var fresh: PackedInt64Array = PackedInt64Array()
		for index: int in counts.size():
			fresh.append(counts[index] - _compiled[index])
		print(
			(
				"HITCH %.0f ms, %s, pipelines canvas %d mesh %d surface %d draw %d special %d"
				% [msec, _where, fresh[0], fresh[1], fresh[2], fresh[3], fresh[4]]
			)
		)
	_compiled = counts


func _info(what: RenderingServer.RenderingInfo) -> int:
	return RenderingServer.get_rendering_info(what)
