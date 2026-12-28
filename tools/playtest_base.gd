extends Node
## Shared parts of the scripted playtests (tools/autoplay.gd and tools/netplay.gd): own
## settings and save files, simulated keys, waiting, screenshots and frame times.

const LabelCheck: GDScript = preload("res://tools/label_check.gd")
## Longest wait for a scene or panel that should come, real seconds.
const PATIENCE: float = 20.0
## A frame of this many milliseconds is seen as a stutter.
const HITCH: int = 50

## Scenario name from the command line.
var argument: String = "smoke"
## Most scripts press the pay slip away and know nothing of the river court that sits before it.
var has_court: bool = false

## Name of the settings and save files, the scenario name when empty.
var profile: String = ""
## Keeps the files of an earlier run with the same profile.
var keep_files: bool = false

var _out_dir: String = ""
var _shot_index: int = 0
var _failed: bool = false
## Texts that ran out of their card, each told once.
var _cut_texts: Dictionary[String, bool] = {}
var _speed: float = 4.0
## --port, else one that nobody uses.
var _port: int = 0
var _frames: PackedFloat32Array = PackedFloat32Array()
var _measure: bool = false
var _last_usec: int = 0
## When the last picture was saved: the process stood still for it (tools skip that moment).
var _shot_msec: int = -100000
## --cheap: draws only the frames that become pictures (CI on a software renderer, where a
## drawn frame costs over half a second). Frame times then say nothing and are not reported.
var _cheap: bool = false
## --album=N: a picture every N game seconds, to read a whole session like a comic.
var _album: float = 0.0
var _album_wait: float = 1.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var arguments: PackedStringArray = OS.get_cmdline_user_args()
	var speed: String = DevTools.argument(arguments, "--speed")
	if not speed.is_empty():
		_speed = maxf(speed.to_float(), 1.0)
	var port: String = DevTools.argument(arguments, "--port")
	if not port.is_empty():
		_port = port.to_int()
	else:
		_port = EnetTransport.free_port()
	_album = DevTools.argument(arguments, "--album").to_float()
	_cheap = arguments.has("--cheap") and DisplayServer.get_name() != "headless"
	RenderingServer.render_loop_enabled = not _cheap
	_out_dir = "res://out/%s%s" % [argument, DevTools.argument(arguments, "--out")]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_out_dir))
	# Keeps Godot from importing the screenshots as project assets.
	FileAccess.open("res://out/.gdignore", FileAccess.WRITE).close()
	# Never touch the developer's real settings and save.
	var who: String = profile if not profile.is_empty() else argument
	var settings_path: String = "user://autoplay_%s_settings.cfg" % who
	var save_path: String = "user://autoplay_%s_save.json" % who
	for path: String in [settings_path, save_path, save_path + ".bak"]:
		if FileAccess.file_exists(path) and not keep_files:
			DirAccess.remove_absolute(path)
	Settings.use_path(settings_path)
	# Tools play a returning player; the first-launch questions have their own check.
	Settings.set_welcomed()
	Settings.set_whose_fault(has_court)
	var language: String = DevTools.argument(arguments, "--lang")
	Settings.set_language(language if not language.is_empty() else "en")
	Settings.set_music_volume(0.3)
	Save.use_path(save_path)
	# Local boards and achievements of earlier runs would show up as somebody's score.
	# A memory-only one keeps the developer's own file out of the screenshots and untouched.
	if Platform.backend is NullBackend:
		var memory: NullBackend = NullBackend.new()
		memory.initialize()
		Platform.backend = memory
	await _run()
	Engine.time_scale = 1.0
	_finished()
	if not _failed:
		print("AUTOPLAY OK (%s): %d screenshots in %s" % [argument, _shot_index, _out_dir])
	get_tree().quit(1 if _failed else 0)


func _process(delta: float) -> void:
	if _album > 0.0 and Engine.get_process_frames() > 30:
		_album_wait -= delta
		if _album_wait <= 0.0:
			_album_wait = _album
			_shot("t")
	var now: int = Time.get_ticks_usec()
	if _measure and _last_usec > 0:
		_frames.append(float(now - _last_usec) / 1000.0)
	_last_usec = now


## The scenario. Overridden by the tools.
func _run() -> void:
	pass


## Called after the scenario, before the game quits.
func _finished() -> void:
	pass


## A slow, uneven and lossy line when the options ask for one (--delay, --jitter, --loss),
## else null. Scaled with the game speed, so the game feels it the same at any speed.
func conditions() -> NetConditions:
	var arguments: PackedStringArray = OS.get_cmdline_user_args()
	var delay: float = DevTools.argument(arguments, "--delay").to_float()
	var jitter: float = DevTools.argument(arguments, "--jitter").to_float()
	var loss: float = DevTools.argument(arguments, "--loss").to_float()
	if delay + jitter + loss <= 0.0:
		return null
	var dice: int = DevTools.argument(arguments, "--dice").to_int()
	return NetConditions.new(
		delay / _speed, jitter / _speed, loss / 100.0, (argument.hash() + dice * 7919) & 0xFFFF
	)


func _game() -> Game:
	var scene: Node = get_tree().current_scene
	if scene is Game:
		var game: Game = scene
		return game
	return null


func _report_frames() -> void:
	if _frames.size() < 30 or _cheap:
		return
	var sorted: Array = Array(_frames)
	sorted.sort()
	var total: float = 0.0
	for value: float in _frames:
		total += value
	var p95: float = sorted[int(float(sorted.size()) * 0.95)]
	var worst: float = sorted[sorted.size() - 1]
	var hitches: int = 0
	for value: float in _frames:
		hitches += 1 if value > HITCH else 0
	print(
		(
			"FRAMES (%s, vsync on): n=%d avg=%.2f ms p95=%.2f ms max=%.2f ms, %d over %d ms"
			% [argument, _frames.size(), total / float(_frames.size()), p95, worst, hitches, HITCH]
		)
	)
	var slowest: PackedStringArray = PackedStringArray()
	for index: int in mini(5, sorted.size()):
		var value: float = sorted[sorted.size() - 1 - index]
		slowest.append("%.1f" % value)
	print("FRAMES slowest (ms): %s" % ", ".join(slowest))


## Real seconds, but never less than two frames: a slow machine draws a frame in half a
## second and what was asked for has to happen first.
func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, true, false, true).timeout
	await get_tree().process_frame
	await get_tree().process_frame


## Gives the game time to get somewhere. The caller checks the result.
func _patience(check: Callable, seconds: float = PATIENCE) -> bool:
	var deadline: int = Time.get_ticks_msec() + int(seconds * 1000.0)
	while true:
		var done: bool = check.call()
		if done:
			return true
		if Time.get_ticks_msec() > deadline:
			return false
		await get_tree().process_frame
	return false


func _find(node_name: String) -> Node:
	var scene: Node = get_tree().current_scene
	return scene.find_child(node_name, true, false) if scene != null else null


## Waits until check returns true. Fails the run after the given real seconds.
func _until(check: Callable, seconds: float) -> void:
	var deadline: int = Time.get_ticks_msec() + int(seconds * 1000.0)
	while not _failed:
		var done: bool = check.call()
		if done:
			return
		if Time.get_ticks_msec() > deadline:
			_fail("timed out waiting (%s)" % str(check))
			return
		await get_tree().process_frame


func _focus(node_name: String) -> void:
	await _patience(func() -> bool: return _find(node_name) is Control)
	var found: Node = _find(node_name)
	if found is Control:
		var control: Control = found
		control.grab_focus()
	else:
		_fail("nothing called %s to focus" % node_name)


## A part in the yard that is on the screen right now and can be paid for.
func _on_sale(id: String) -> bool:
	var found: Node = _find("Buy_" + id)
	return (
		found is Button
		and (found as Button).is_visible_in_tree()
		and not (found as Button).disabled
	)


func _key(keycode: Key) -> void:
	for pressed: bool in [true, false]:
		_press(keycode, pressed)
		await _wait(0.06)
	await _wait(0.12)


## One half of a key press, to hold keys down.
func _press(keycode: Key, pressed: bool) -> void:
	var event: InputEventKey = InputEventKey.new()
	event.keycode = keycode
	event.physical_keycode = keycode
	event.pressed = pressed
	Input.parse_input_event(event)


func _pad(button: JoyButton) -> void:
	for pressed: bool in [true, false]:
		var event: InputEventJoypadButton = InputEventJoypadButton.new()
		event.button_index = button
		event.pressed = pressed
		Input.parse_input_event(event)
		await _wait(0.06)
	await _wait(0.12)


func _shot(label: String) -> void:
	var cut: PackedStringArray = LabelCheck.call("find", get_tree().root)
	for line: String in cut:
		if not _cut_texts.has(line):
			_cut_texts[line] = true
			_fail("text runs out in %s: %s" % [label, line.right(180)])
	if DisplayServer.get_name() == "headless":
		return
	if _cheap:
		# Two drawn frames: the first one after a pause may still show the old screen.
		RenderingServer.render_loop_enabled = true
		await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var image: Image = get_viewport().get_texture().get_image()
	_shot_index += 1
	var file: String = "%s/%02d_%s.png" % [_out_dir, _shot_index, label]
	var error: Error = image.save_png(ProjectSettings.globalize_path(file))
	if error != OK:
		_fail("cannot save %s" % file)
	# Saving a picture takes longer than a frame. That is not a hitch of the game.
	_last_usec = 0
	_shot_msec = Time.get_ticks_msec()
	RenderingServer.render_loop_enabled = not _cheap


func _expect_scene(scene_name: String) -> void:
	await _patience(
		func() -> bool:
			var now: Node = get_tree().current_scene
			return now != null and now.name == scene_name and not SceneRouter.is_transitioning
	)
	var scene: Node = get_tree().current_scene
	if scene == null or scene.name != scene_name:
		_fail("expected scene %s, got %s" % [scene_name, scene.name if scene != null else "null"])


func _expect_node(node_name: String) -> void:
	await _patience(func() -> bool: return _find(node_name) != null)
	if _find(node_name) == null:
		_fail("expected node %s on screen" % node_name)
	elif node_name == "EndPanel":
		await _shut_album()


## The photo album lies on top of the end of a voyage: a picture of it, and on.
func _shut_album(press: Callable = _key.bind(KEY_ENTER)) -> void:
	await _wait(0.3)
	var page: Node = _find("AlbumPage")
	if page == null:
		return
	await _shot("album")
	await press.call()
	await _patience(func() -> bool: return _find("AlbumPage") == null)
	if _find("AlbumPage") != null:
		_fail("the photo album does not close")


func _fail(message: String) -> void:
	_failed = true
	printerr("AUTOPLAY FAIL: %s" % message)
