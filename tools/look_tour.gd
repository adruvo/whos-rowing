extends "res://tools/playtest_base.gd"
## The look of every river at fixed moments, so two builds can be compared picture by picture,
## and frame sequences of strokes, splashes and water.
##
##   --look=all             every river
##   --look=0,4             some rivers (RiverDefs index)
##   --look=seq             only the sequences
##   --look=wonders         what every leg is remembered for (LegWonders); --rivers=0,3 --legs=1,2
##   --look=deeds           what waits for the whole crew (Deeds); --rivers=0,3 --legs=1,2
##   --look=panels          result, boatyard and end panel
##   --look=crew            the crew up close: a stroke in six pictures, every mood, wet and cold
##   --quality=0            low graphics (builds that have the setting)
##
## Run: tools\look.cmd [WxH] [what] [--out=SUFFIX]
## Pictures in out/look_<what><suffix>. Exit code 0 means every moment was reached.

const SEED: int = 4242
## Leg and meters before the thing itself, per kind of moment.
const SEQUENCE_FRAMES: int = 10
const SEQUENCE_STEP: float = 0.1

var _what: String = ""


func _ready() -> void:
	_what = argument
	argument = "look_" + argument.replace(",", "")
	await super()


func _run() -> void:
	await _wait(1.5)
	var quality: String = DevTools.argument(OS.get_cmdline_user_args(), "--quality")
	if not quality.is_empty() and Settings.has_method("set_graphics"):
		Settings.call("set_graphics", quality.to_int() + 1)
	if _what == "seq":
		await _sequences()
		return
	if _what == "crew":
		await _crew()
		return
	if _what == "wonders":
		await _wonders()
		return
	if _what == "deeds":
		await _deeds()
		return
	if _what == "panels":
		await _panels()
		return
	var rivers: PackedInt32Array = PackedInt32Array()
	if _what == "all":
		rivers = PackedInt32Array(range(RiverDefs.count()))
	else:
		for part: String in _what.split(","):
			rivers.append(part.to_int())
	for river: int in rivers:
		await _river_moments(river)
		if _failed:
			return


## The dock, two moments of the second leg, then what the last leg is known for.
func _river_moments(river: int) -> void:
	await _open(river, 1)
	if _failed:
		return
	await _wait(0.6)
	await _shot("river%d_a_dock" % river)
	for part: float in [0.12, 0.45]:
		await _reach(_leg().river.length * part)
		await _shot("river%d_b_%d" % [river, roundi(part * 100.0)])
	await _open(river, 3)
	if _failed:
		return
	var data: River = _leg().river
	var stops: Dictionary[String, float] = {"mid": data.length * 0.3, "late": data.length * 0.72}
	if ResourceLoader.exists("res://src/game/bank_life.gd"):
		var life: GDScript = load("res://src/game/bank_life.gd")
		var place: Vector2 = life.call("landmark_place", data)
		stops["mark"] = place.y - 42.0
	if not data.bridges.is_empty():
		stops["bridge"] = data.bridges[0] - 16.0
	if not data.falls.is_empty():
		stops["fall"] = data.falls[0] - 13.0
		stops["pool"] = data.falls[0] + 9.0
	if not data.whirls.is_empty():
		stops["whirl"] = data.whirls[0].y - 7.0
	if not data.floe_gates.is_empty():
		stops["floe"] = data.floe_gates[0].x - 12.0
	if not data.fogs.is_empty():
		stops["fog"] = data.fogs[0].x + 25.0
	var narrow: float = data.length * 0.15
	while narrow < data.length and RiverScenery.gorge(data, narrow + 12.0) < 0.95:
		narrow += 2.0
	if narrow < data.length:
		stops["gorge"] = narrow
	var names: Array[String] = stops.keys()
	names.sort_custom(func(a: String, b: String) -> bool: return stops[a] < stops[b])
	for stop: String in names:
		await _reach(stops[stop])
		await _shot("river%d_c_%s" % [river, stop])


## Every leg: the wonder ahead, right before it, and from below or behind it.
func _wonders() -> void:
	var list: String = DevTools.argument(OS.get_cmdline_user_args(), "--rivers")
	var rivers: PackedInt32Array = PackedInt32Array(range(RiverDefs.count()))
	if not list.is_empty():
		rivers = PackedInt32Array()
		for part: String in list.split(","):
			rivers.append(part.to_int())
	var legs: String = DevTools.argument(OS.get_cmdline_user_args(), "--legs")
	for river: int in rivers:
		for leg: int in RiverDefs.LEGS_PER_RIVER:
			if not legs.is_empty() and not legs.contains(str(leg)):
				continue
			await _open(river, leg)
			if _failed:
				return
			var at: float = LegWonders.place(_leg().river)
			for before: float in [50.0, 34.0, 18.0, -4.0]:
				await _reach(at - before)
				await _shot(
					"w%d%d_%s_%d" % [river, leg, LegWonders.of(river, leg), roundi(50.0 - before)]
				)


## Every leg with something for the whole crew: ahead, in the middle of it, and right after.
func _deeds() -> void:
	var words: PackedStringArray = OS.get_cmdline_user_args()
	var rivers: String = DevTools.argument(words, "--rivers")
	var legs: String = DevTools.argument(words, "--legs")
	for river: int in RiverDefs.count():
		for leg_number: int in RiverDefs.LEGS_PER_RIVER:
			var is_wanted: bool = rivers.is_empty() or rivers.contains(str(river))
			if not is_wanted or not (legs.is_empty() or legs.contains(str(leg_number))):
				continue
			await _open(river, leg_number)
			if _failed:
				return
			var leg: LegSim = _leg()
			for index: int in leg.river.deeds.size():
				var tag: String = "d%d%d%d" % [river, leg_number, index]
				await _reach(leg.river.deeds[index].z - 13.0)
				await _shot(tag + "_a")
				await _reach(leg.river.deeds[index].z - 6.0)
				await _shot(tag + "_b")
				var over: Callable = func() -> bool:
					return DeedSim.is_over(leg.deeds.packed(), index) or leg.is_done()
				if Deeds.kind_of(leg.river.deeds[index]) == Deeds.Kind.BRINK:
					await _until(func() -> bool: return leg.deeds.hanging or leg.is_done(), 40.0)
					await _wait(1.0)
					await _shot(tag + "_hang")
				await _until(over, 40.0)
				await _wait(0.5)
				await _shot(tag + "_c")


## Rowing in calm water and in rapids, a crate and a person in the water, the pool of a fall.
func _sequences() -> void:
	await _open(0, 1)
	await _reach(40.0)
	await _frames_of("row")
	var game: Game = _game()
	game.world.splash(_leg().boat.to_world(Vector2(2.6, 1.0)), 1.3)
	await _frames_of("splash")
	await _open(3, 3)
	await _reach(_leg().river.falls[0] - 1.0)
	await _frames_of("fall", 16)


func _frames_of(label: String, count: int = SEQUENCE_FRAMES) -> void:
	var ticks: int = _leg().tick
	for frame: int in count:
		await _shot("%s_%02d" % [label, frame])
		ticks += roundi(SEQUENCE_STEP * float(LegSim.TICKS_PER_SECOND))
		var wanted: int = ticks
		await _until(func() -> bool: return _leg().tick >= wanted, 20.0)


func _crew() -> void:
	var stage: Node3D = (load("res://tools/crew_stage.gd") as GDScript).new()
	get_tree().root.add_child(stage)
	get_tree().unload_current_scene()
	await stage.call("walk", _wait, _shot)
	stage.queue_free()


func _panels() -> void:
	await _open(0, 1)
	var game: Game = _game()
	Engine.time_scale = _speed
	await _until(func() -> bool: return game.voyage.phase != VoyageSim.Phase.LEG, 300.0)
	Engine.time_scale = 1.0
	await _wait(4.0)
	await _expect_node("ResultPanel")
	await _shot("result")
	await _key(KEY_ENTER)
	await _wait(1.0)
	await _expect_node("ShopPanel")
	await _shot("yard")
	await _focus("More")
	await _key(KEY_ENTER)
	await _wait(0.5)
	await _shot("yard_all")
	await _focus("Continue")
	await _key(KEY_ENTER)
	await _wait(1.5)
	Engine.time_scale = _speed
	await _until(func() -> bool: return game.voyage.phase != VoyageSim.Phase.LEG, 300.0)
	game.voyage.leg_index = game.voyage.leg_total - 1
	Engine.time_scale = 1.0


func _leg() -> LegSim:
	return _game().voyage.leg


func _open(river: int, leg_number: int) -> void:
	GameSession.seed_value = SEED
	GameSession.start_solo(river)
	SceneRouter.go_to_game()
	await _wait(1.5)
	# A starved PC takes longer to load the scene.
	await _until(
		func() -> bool:
			var opened: Game = get_tree().current_scene as Game
			return opened != null and opened.voyage != null,
		30.0
	)
	var game: Game = _game()
	game.voyage.leg_index = leg_number
	game.voyage.start_leg()
	game.play_leg_again()
	# At once: ice gates go by the tick, a leg that is built sooner would be another run.
	game.pilots[0] = AutoPilot.new(0, 7, 0.08)
	await _wait(0.5)
	await _until(func() -> bool: return not game.world.is_loading(), 20.0)


## Fast to a little before a place on the river, then at normal speed up to it.
func _reach(y: float) -> void:
	var leg: LegSim = _leg()
	Engine.time_scale = _speed
	await _until(func() -> bool: return leg.boat.position.y > y - 6.0 or leg.is_done(), 200.0)
	Engine.time_scale = 1.0
	await _until(func() -> bool: return leg.boat.position.y >= y or leg.is_done(), 60.0)
