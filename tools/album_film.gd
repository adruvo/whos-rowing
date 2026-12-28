extends "res://tools/court_film.gd"
## A whole voyage of four with errands, every photograph of it, and the album at its end:
##   --photos=3          the stage of the season (0..), or --photos=river2 for a river without one
##   --also=sk shows the same page in a second language too
##   --lang=sk --quality=0 --by-pad (saves and closes with the buttons of a pad)
## Prints how much of the height the biggest face of every picture fills and what the frames with a
## picture cost (run it without --fixed-fps for that). Pictures in out/album<suffix>. The album is
## written once by its key; the file goes to the same folder.

var _own_frames: int = 0
var _writes: PackedInt64Array = PackedInt64Array()
var _shares: PackedFloat32Array = PackedFloat32Array()


func _folder() -> String:
	return "album"


func _run() -> void:
	var words: PackedStringArray = OS.get_cmdline_user_args()
	var what: String = DevTools.argument(words, "--photos")
	await _wait(1.0)
	var quality: String = DevTools.argument(words, "--quality")
	if not quality.is_empty():
		Settings.set_graphics(quality.to_int() + 1)
	AlbumFile.place = ProjectSettings.globalize_path(_out_dir)
	SaveProfile.record_voyage(Save.data, 640, 22, 3, 180, true, 1)
	_river = 0
	_every = 0
	GameSession.seed_value = 4242
	if what.begins_with("river"):
		_river = what.trim_prefix("river").to_int()
	else:
		GameSession.stage = what.to_int()
	await _gather(4)
	if _failed:
		return
	SceneRouter.go_to_game()
	await _expect_scene("Game")
	await _until(func() -> bool: return _game() != null and _game().voyage != null, 30.0)
	if _failed:
		return
	var game: Game = _game()
	await _until(func() -> bool: return game.voyage.fault.secret != 0, 10.0)
	game.voyage.fault.secret = 4242
	game.fault.booth.developed.connect(_keep)
	Engine.time_scale = _speed if words.has("--fast") else 1.0
	await _sail(game)
	Engine.time_scale = 1.0
	if not _failed:
		await _look_at_the_album(game)
	for task: int in _writes:
		WorkerThreadPool.wait_for_task_completion(task)
	for guest: NetSession in _guests:
		guest.close()
	_guests.clear()
	GameSession.leave()


func _keep(incident: Incident, picture: Texture2D) -> void:
	for photo: PhotoBooth.Photo in _game().fault.booth.get("_photos"):
		if photo.incident == incident:
			_shares.append(photo.face)
	_shots += 1
	var path: String = "%s/shot_%02d_%s.png" % [_out_dir, _shots, Incident.IDS[incident.kind]]
	for frame: int in 3:
		await get_tree().process_frame
	# Reading it back is work of this tool and not of the game.
	_own_frames = 2
	var image: Image = picture.get_image()
	_writes.append(WorkerThreadPool.add_task(func() -> void: image.save_png(path)))


func _sail(game: Game) -> void:
	var leg: LegSim = null
	var frames: PackedFloat32Array = PackedFloat32Array()
	var costly: PackedFloat32Array = PackedFloat32Array()
	var last: int = Time.get_ticks_usec()
	var since: int = 100
	var taken: int = 0
	while game.voyage.phase != VoyageSim.Phase.ENDED and not _failed:
		await get_tree().process_frame
		var spent: float = float(Time.get_ticks_usec() - last) / 1000.0
		last = Time.get_ticks_usec()
		if _own_frames > 0:
			_own_frames -= 1
			since += 1
			continue
		if game.voyage.leg != leg and game.voyage.phase == VoyageSim.Phase.LEG:
			leg = game.voyage.leg
			for slot: int in 4:
				var pilot: ErrandPilot = ErrandPilot.new(slot, 7 + slot, 0.1)
				pilot.take(game.voyage.fault.errands.errands[slot])
				pilot.say = func(call: int) -> void: game.voyage.hear(slot, call)
				game.pilots[slot] = pilot
		if game.voyage.phase == VoyageSim.Phase.LEG:
			since += 1
			if game.fault.booth.taken != taken:
				taken = game.fault.booth.taken
				since = 0
				# The frame of the camera and the one before it, where its place was looked for.
				costly.append(maxf(spent, frames[-1] if not frames.is_empty() else 0.0))
			elif since <= 3:
				costly[-1] = maxf(costly[-1], spent)
			if spent > 16.0:
				var after: float = float(leg.tick) / LegSim.TICKS_PER_SECOND
				print(
					(
						"ALBUM a frame of %.0f ms, %.1f s into the leg, %d after a picture"
						% [spent, after, since]
					)
				)
			frames.append(spent)
			continue
		game.voyage.fault.court = null
		for slot: int in 4:
			game.voyage.set_ready(slot)
			game.voyage.choose_contract("way1", slot)
		game.publish()
	var sorted: Array = Array(frames)
	sorted.sort()
	print(
		(
			"ALBUM frame median %.1f p99 %.1f, with a picture %s"
			% [sorted[sorted.size() / 2], sorted[int(float(sorted.size()) * 0.99)], costly]
		)
	)
	var big: int = 0
	for share: float in _shares:
		big += 1 if share > 1.0 / 3.0 else 0
	print("ALBUM %d pictures, %d with a big face %s" % [_shares.size(), big, _shares])


func _look_at_the_album(game: Game) -> void:
	await _patience(func() -> bool: return _find("EndPanel") != null)
	await _wait(1.0)
	print("ALBUM keeps %d" % game.fault.booth.album.photos.size())
	if _find("AlbumPage") == null:
		_fail("no album")
		return
	await _shot("album")
	if not DevTools.argument(OS.get_cmdline_user_args(), "--also").is_empty():
		await _again_in(game, DevTools.argument(OS.get_cmdline_user_args(), "--also"))
	var by_pad: bool = "--by-pad" in OS.get_cmdline_user_args()
	if by_pad:
		await _pad_press(JOY_BUTTON_Y)
	else:
		await _key(KEY_P)
	var page: AlbumPage = _find("AlbumPage") as AlbumPage
	# A thread writes it, in real seconds.
	await _patience(func() -> bool: return page == null or not page.saved_as.is_empty())
	await _wait(0.5)
	await _shot("album_saved")
	print("ALBUM saved as %s" % page.saved_as)
	if page.saved_as.is_empty():
		_fail("the album was not saved")
	if by_pad:
		await _pad_press(JOY_BUTTON_A)
	else:
		await _key(KEY_ENTER)
	await _wait(0.6)
	if _find("AlbumPage") != null:
		_fail("the album does not close")
	await _shot("after_the_album")


## The same page in another language: the captions are written when it opens.
func _again_in(game: Game, language: String) -> void:
	await _key(KEY_ENTER)
	await _patience(func() -> bool: return _find("AlbumPage") == null)
	Settings.set_language(language)
	await _wait(0.3)
	game.fault.show_album(_find("EndPanel") as EndPanel)
	await _patience(func() -> bool: return _find("AlbumPage") != null)
	await _wait(1.0)
	await _shot("album_%s" % language)


## One press of a pad, as a player on the couch does it.
func _pad_press(button: JoyButton) -> void:
	for pressed: bool in [true, false]:
		var event: InputEventJoypadButton = InputEventJoypadButton.new()
		event.button_index = button
		event.pressed = pressed
		event.pressure = 1.0 if pressed else 0.0
		Input.parse_input_event(event)
		await _wait(0.08)
	await _wait(0.12)
