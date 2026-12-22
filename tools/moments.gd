extends "res://tools/look_tour.gd"
## The funny moments as they come up in play, as frame sequences: a bad crew rows, and every
## time something happens that should make people laugh, the next second and a half is taken.
##
##   --moments=0            the last leg of a river (RiverDefs index), or "0,3,5"
##   --moments=0 --leg=1    another leg
##
## Pictures in out/look_<rivers><suffix>: river, moment, turn, frame.

const FRAMES: int = 9
const STEP: float = 0.16
## Sequences of the same kind per river, and rivers rowed again at most this often.
const TURNS: int = 2

const WANTED: Dictionary[int, String] = {
	SimEvent.Type.BUMP: "bump",
	SimEvent.Type.SPLASH: "overboard",
	SimEvent.Type.CRATE_OVERBOARD: "cargo",
	SimEvent.Type.LAND: "landing",
	SimEvent.Type.BONK: "bonk",
	SimEvent.Type.CRATE_BLAST: "blast",
	SimEvent.Type.TIP: "tip",
	SimEvent.Type.CRAB: "crab",
	SimEvent.Type.SUNK: "sunk",
}


func _run() -> void:
	await _wait(1.5)
	var quality: String = DevTools.argument(OS.get_cmdline_user_args(), "--quality")
	if not quality.is_empty():
		Settings.set_graphics(quality.to_int() + 1)
	var leg_text: String = DevTools.argument(OS.get_cmdline_user_args(), "--leg")
	for part: String in _what.split(","):
		await _watch(part.to_int(), leg_text.to_int() if not leg_text.is_empty() else 3)


func _watch(river: int, leg_number: int) -> void:
	await _open(river, leg_number)
	var game: Game = _game()
	var spy: Spy = Spy.new(game.world, game.hud)
	spy.allow_hit_stop = true
	spy.calls = game.calls
	game.set("_feedback", spy)
	# Rows out of time and holds the wrong course: things happen.
	var pilot: AutoPilot = AutoPilot.new(0, 11 + river, 0.35)
	pilot.style = AutoPilot.Style.CHAOS
	game.pilots[0] = pilot
	var turns: Dictionary[String, int] = {}
	var leg: LegSim = _leg()
	Engine.time_scale = 2.0
	while not leg.is_done():
		await get_tree().process_frame
		if spy.found.is_empty():
			continue
		var name_of: String = spy.found
		spy.found = ""
		var turn: int = turns.get(name_of, 0)
		if turn >= TURNS:
			continue
		turns[name_of] = turn + 1
		Engine.time_scale = 1.0
		await _frames_named("r%d_%s%d" % [river, name_of, turn])
		spy.found = ""
		Engine.time_scale = 2.0
	Engine.time_scale = 1.0
	print("MOMENTS river %d: %s" % [river, turns])


func _frames_named(label: String) -> void:
	for frame: int in FRAMES:
		await _shot("%s_%02d" % [label, frame])
		var until: int = _leg().tick + roundi(STEP * float(LegSim.TICKS_PER_SECOND))
		await _until(func() -> bool: return _leg().tick >= until or _leg().is_done(), 10.0)


## Hears every event the game shows.
class Spy:
	extends GameFeedback

	var found: String = ""

	func handle(event: SimEvent, snapshot: LegSnapshot) -> void:
		super(event, snapshot)
		if not found.is_empty() or not WANTED.has(event.type):
			return
		if event.type == SimEvent.Type.BUMP and event.value < 1.6:
			return
		found = WANTED[event.type]
