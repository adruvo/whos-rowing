extends "res://tools/look_tour.gd"
## The funny moments as they come up in play, as frame sequences: a bad crew rows, and every
## time something happens that should make people laugh, the next second and a half is taken.
##
##   --moments=0            the last leg of a river (RiverDefs index), or "0,3,5"
##   --moments=0 --leg=1    another leg
##   --moments=0 --close    only rocks missed by a hand: the boat is put before them
##   --moments=0 --scenes   every kind of scene on the banks, the boat rows past it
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
	var close: bool = not DevTools.argument(OS.get_cmdline_user_args(), "--close").is_empty()
	for part: String in _what.split(","):
		if close:
			await _scrape(part.to_int(), leg_text.to_int() if not leg_text.is_empty() else 3)
			continue
		if not DevTools.argument(OS.get_cmdline_user_args(), "--scenes").is_empty():
			await _pass_scenes(part.to_int(), leg_text.to_int() if not leg_text.is_empty() else 3)
			continue
		await _watch(part.to_int(), leg_text.to_int() if not leg_text.is_empty() else 3)


func _watch(river: int, leg_number: int) -> void:
	await _open(river, leg_number)
	var game: Game = _game()
	var spy: Spy = Spy.new(game.world, game.hud)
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


## Puts the boat before a rock it will just miss, a few times, and films the way past it.
func _scrape(river: int, leg_number: int) -> void:
	await _open(river, leg_number)
	var game: Game = _game()
	var spy: Spy = Spy.new(game.world, game.hud)
	spy.calls = game.calls
	game.set("_feedback", spy)
	var leg: LegSim = _leg()
	Engine.time_scale = 4.0
	await _until(func() -> bool: return leg.phase == LegSim.Phase.RIVER, 200.0)
	Engine.time_scale = 1.0
	var turn: int = 0
	var last: float = 0.0
	for rock: Vector3 in leg.river.rocks:
		var side: float = signf(leg.river.lane_x_at(rock.y) - rock.x)
		var x: float = rock.x + side * (rock.z + BoatSim.HULL_RADIUS + 0.32)
		var free: bool = (
			absf(x - leg.river.center_at(rock.y)) < leg.river.half_width_at(rock.y) - 2.5
		)
		for other: Vector3 in leg.river.rocks:
			var apart: float = (
				Vector2(other.x - x, maxf(absf(other.y - rock.y + 3.0) - 9.0, 0.0)).length()
			)
			free = free and (other == rock or apart > other.z + BoatSim.HULL_RADIUS + 0.9)
		if not free or rock.y < last + 40.0 or leg.river.fog_at(rock.y) >= 0:
			continue
		last = rock.y
		var until: int = leg.tick + 8 * LegSim.TICKS_PER_SECOND
		Engine.time_scale = 4.0
		await _until(func() -> bool: return leg.tick >= until, 60.0)
		Engine.time_scale = 1.0
		var way: Vector2 = leg.river.tangent_at(rock.y)
		leg.boat.position = Vector2(x, rock.y) - way * 4.0
		leg.boat.heading = atan2(way.x, way.y)
		leg.boat.velocity = way * 5.0
		leg.boat.turn_rate = 0.0
		spy.found = ""
		var late: int = leg.tick + 3 * LegSim.TICKS_PER_SECOND
		await _until(func() -> bool: return spy.found == "close" or leg.tick >= late, 60.0)
		if spy.found != "close":
			continue
		await _frames_named("r%d_close%d" % [river, turn])
		turn += 1
		if turn >= 3:
			break
	print("MOMENTS river %d: %d close" % [river, turn])


## Rows past one scene of each kind.
func _pass_scenes(river: int, leg_number: int) -> void:
	await _open(river, leg_number)
	var leg: LegSim = _leg()
	Engine.time_scale = 4.0
	await _until(func() -> bool: return leg.phase == LegSim.Phase.RIVER, 200.0)
	Engine.time_scale = 1.0
	var seen: Array[int] = []
	for act: Vector3 in ActPlan.of(leg.river):
		var kind: int = roundi(act.x)
		if seen.has(kind) or act.y < leg.boat.position.y:
			continue
		seen.append(kind)
		var from: float = act.y - 17.0
		var way: Vector2 = leg.river.tangent_at(from)
		var beside: float = act.z * leg.river.half_width_at(from) * 0.35
		leg.boat.position = Vector2(leg.river.center_at(from) + beside, from)
		leg.boat.heading = atan2(way.x, way.y)
		leg.boat.velocity = way * 4.0
		leg.boat.turn_rate = 0.0
		var until: int = leg.tick + roundi(0.8 * LegSim.TICKS_PER_SECOND)
		await _until(func() -> bool: return leg.tick >= until, 20.0)
		var label: String = ActPlan.Kind.keys()[kind]
		for frame: int in FRAMES:
			await _shot("r%d_%s_%02d" % [river, label.to_lower(), frame])
			var next: int = leg.tick + roundi(0.45 * LegSim.TICKS_PER_SECOND)
			await _until(func() -> bool: return leg.tick >= next or leg.is_done(), 10.0)
	print("MOMENTS river %d: %d scenes" % [river, seen.size()])


func _frames_named(label: String) -> void:
	for frame: int in FRAMES:
		await _shot("%s_%02d" % [label, frame])
		var until: int = _leg().tick + roundi(STEP * float(LegSim.TICKS_PER_SECOND))
		await _until(func() -> bool: return _leg().tick >= until or _leg().is_done(), 10.0)


## Hears every event the game shows.
class Spy:
	extends GameFeedback

	var found: String = ""

	func watch(river: River, snapshot: LegSnapshot, delta: float) -> bool:
		var close: bool = super(river, snapshot, delta)
		if close and found.is_empty():
			found = "close"
		return close

	func handle(event: SimEvent, snapshot: LegSnapshot) -> void:
		super(event, snapshot)
		if not found.is_empty() or not WANTED.has(event.type):
			return
		if event.type == SimEvent.Type.BUMP and event.value < 1.6:
			return
		found = WANTED[event.type]
