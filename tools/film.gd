extends "res://tools/look_tour.gd"
## Films a rough leg and writes down what the camera does on every frame, to judge by eye and by
## numbers whether the picture stands still. A crew that rows badly takes the last leg.
##
##   --film=3               the river (RiverDefs index)
##   --leg=3                the leg, the last one by default
##   --from=120 --to=260    only this stretch (m), all of it by default
##   --every=3              a picture every so many frames, 0 for none
##   --calm                 the crew rows well
##   --fall=0               only the first (second...) waterfall of the leg, from the calm before to
##                          the pool, whatever --from and --to say
##   --wonder               only the one thing the leg is remembered for
##
##   --bridge               only under the first bridge of the leg
## Run with --fixed-fps 30, so every frame is the same time however slow the PC is.
## Pictures and camera.csv in out/film_<river><suffix>.

var _csv: PackedStringArray = PackedStringArray()
var _spy: Spy


func _ready() -> void:
	_what = argument
	await super()


func _run() -> void:
	await _wait(1.5)
	var words: PackedStringArray = OS.get_cmdline_user_args()
	var quality: String = DevTools.argument(words, "--quality")
	if not quality.is_empty():
		Settings.set_graphics(quality.to_int() + 1)
	var leg_text: String = DevTools.argument(words, "--leg")
	var river: int = _what.to_int()
	await _open(river, leg_text.to_int() if not leg_text.is_empty() else 3)
	var from: float = DevTools.argument(words, "--from").to_float()
	var to: float = DevTools.argument(words, "--to").to_float()
	var every_text: String = DevTools.argument(words, "--every")
	var every: int = every_text.to_int() if not every_text.is_empty() else 3
	var game: Game = _game()
	_spy = Spy.new(game.world, game.hud)
	_spy.calls = game.calls
	game.set("_feedback", _spy)
	var pilot: AutoPilot = AutoPilot.new(0, 11 + river, 0.3)
	if DevTools.argument(words, "--calm").is_empty():
		pilot.style = AutoPilot.Style.CHAOS
	game.pilots[0] = pilot
	var leg: LegSim = _leg()
	var fall_text: String = DevTools.argument(words, "--fall")
	if not fall_text.is_empty():
		var fall_y: float = leg.river.falls[fall_text.to_int()]
		from = fall_y - 30.0
		to = fall_y + 24.0
	if words.has("--wonder"):
		from = LegWonders.place(leg.river) - 48.0
		to = LegWonders.place(leg.river) + 10.0
	if words.has("--bridge") and not leg.river.bridges.is_empty():
		from = leg.river.bridges[0] - 12.0
		to = leg.river.bridges[0] + 16.0
	_csv.append("time,y,x,cam_x,cam_y,cam_z,pitch,yaw,roll,fov,horizon,boat_sx,boat_sy,events")
	await _until(func() -> bool: return leg.boat.position.y >= from and leg.phase == 1, 200.0)
	var frame: int = 0
	while not leg.is_done() and (to <= 0.0 or leg.boat.position.y < to):
		await get_tree().process_frame
		_note(game, leg, frame)
		if every > 0 and frame % every == 0:
			await _shot("f_%05d" % frame)
		frame += 1
	var file: FileAccess = FileAccess.open(_folder().path_join("camera.csv"), FileAccess.WRITE)
	file.store_string("\n".join(_csv))
	print("FILM river %d: %d frames" % [river, frame])


func _folder() -> String:
	return ProjectSettings.globalize_path(_out_dir)


func _note(game: Game, leg: LegSim, frame: int) -> void:
	var camera: Camera3D = game.world.camera
	var at: Vector3 = camera.global_position
	var way: Vector3 = -camera.global_basis.z
	var level: Vector3 = Vector3(way.x, 0.0, way.z).normalized()
	var horizon: float = camera.unproject_position(at + level * 4000.0).y
	var boat: Vector2 = camera.unproject_position(game.world.boat_root.global_position)
	var turn: Vector3 = camera.global_rotation
	_csv.append(
		(
			"%.3f,%.2f,%.2f,%.4f,%.4f,%.4f,%.5f,%.5f,%.5f,%.2f,%.2f,%.1f,%.1f,%s"
			% [
				float(frame) / 30.0,
				leg.boat.position.y,
				leg.boat.position.x,
				at.x,
				at.y,
				at.z,
				turn.x,
				turn.y,
				turn.z,
				camera.fov,
				horizon,
				boat.x,
				boat.y,
				" ".join(_spy.heard)
			]
		)
	)
	_spy.heard.clear()


## Hears every event the game shows.
class Spy:
	extends GameFeedback

	const NAMES: Dictionary[int, String] = {
		SimEvent.Type.BUMP: "bump",
		SimEvent.Type.SPLASH: "splash",
		SimEvent.Type.CRATE_OVERBOARD: "cargo",
		SimEvent.Type.FALLS: "falls",
		SimEvent.Type.LAND: "land",
		SimEvent.Type.TIP: "tip",
	}
	var heard: PackedStringArray = PackedStringArray()

	func handle(event: SimEvent, snapshot: LegSnapshot) -> void:
		super(event, snapshot)
		if NAMES.has(event.type):
			heard.append("%s%.1f" % [NAMES[event.type], event.value])
