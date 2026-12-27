extends "res://tools/crew_evening.gd"
## One arm of an island, or one pier, with four players in one window, as frames: from the sign to
## the end of the island (docs/forks.md).
##
##   --fork=mill            RiverFork.IDS, or pier for the mail river
## Options: --river=N, --leg=N (searched for when left out), --crew=N (4), --every=N (3 frames),
##   --quality=N (the graphics level), --taste=nobody (into the signpost).
## Run with --fixed-fps 30, so every frame is the same time however slow the PC is.

const BEFORE: float = 50.0
const BEFORE_PIER: float = 34.0


func _init() -> void:
	_title = "fork"


func _run() -> void:
	var words: PackedStringArray = OS.get_cmdline_user_args()
	await _wait(1.0)
	if not DevTools.argument(words, "--quality").is_empty():
		Settings.set_graphics(DevTools.argument(words, "--quality").to_int() + 1)
	var wanted: String = DevTools.argument(words, "--fork")
	var arm: RiverFork.Arm = maxi(RiverFork.IDS.find(wanted), 0) as RiverFork.Arm
	var crew: int = clampi(_number(words, "--crew", 4), 1, 4)
	var place: Vector2i = _search(words, arm)
	GameSession.seed_value = 4242
	if crew == 1:
		GameSession.start_solo(place.x)
	else:
		await _gather(crew, place.x)
	if _failed:
		return
	SceneRouter.go_to_game()
	await _expect_scene("Game")
	await _until(func() -> bool: return _game() != null and _game().voyage != null, 30.0)
	if _failed:
		return
	var game: Game = _game()
	game.voyage.leg_index = place.y
	game.voyage.start_leg()
	var leg: LegSim = game.voyage.leg
	game.play_leg_again()
	var side: int = _side(leg.river, arm)
	for slot: int in crew:
		var pilot: AutoPilot = AutoPilot.new(slot, 7 + slot, 0.08)
		pilot.arms.taste = ArmPilot.Taste.LEFT if side < 0 else ArmPilot.Taste.RIGHT
		if DevTools.argument(words, "--taste") == "nobody":
			pilot.arms.taste = ArmPilot.Taste.NOBODY
		game.pilots[slot] = pilot
	await _until(func() -> bool: return not game.world.is_loading(), 20.0)
	var from: float = leg.river.piers[0].y - BEFORE_PIER if side == 0 else 0.0
	var to: float = leg.river.finish_y() - 6.0 if side == 0 else 0.0
	for fork: RiverFork in leg.river.forks:
		if side != 0 and fork.side_of(arm) != 0:
			from = fork.start - BEFORE
			to = fork.end + 8.0
			break
	print("FORK FILM river %d leg %d, %.0f to %.0f" % [place.x, place.y, from, to])
	await _film(leg, from, to, _number(words, "--every", 3))


func _film(leg: LegSim, from: float, to: float, every: int) -> void:
	await _until(func() -> bool: return leg.boat.position.y >= from or leg.is_done(), 400.0)
	var frame: int = 0
	while not leg.is_done() and leg.boat.position.y < to:
		await get_tree().process_frame
		if frame % every == 0:
			await _shot("f")
		frame += 1
	print("FORK FILM %d frames, arms %s, mail %d" % [frame, leg.arms.taken, leg.mail.earned])


## River and leg with this arm on the seed of the film.
func _search(words: PackedStringArray, arm: RiverFork.Arm) -> Vector2i:
	var river: int = _number(words, "--river", -1)
	var leg: int = _number(words, "--leg", -1)
	if arm == RiverFork.Arm.NONE:
		river = RiverDefs.index_of(RiverDefs.MAIL_RIVER) if river < 0 else river
		return Vector2i(river, 0 if leg < 0 else leg)
	for one: int in RiverDefs.count():
		for part: int in RiverDefs.LEGS_PER_RIVER:
			if (river >= 0 and one != river) or (leg >= 0 and part != leg):
				continue
			for number: int in RiverDefs.fork_count(one, part):
				var pair: Vector2i = ForkGen.arms_of(one, part, number, 4242)
				if pair.x == arm or pair.y == arm:
					return Vector2i(one, part)
	return Vector2i(0, 1)


static func _side(river: River, arm: RiverFork.Arm) -> int:
	for fork: RiverFork in river.forks:
		if fork.side_of(arm) != 0:
			return fork.side_of(arm)
	return 0


func _number(words: PackedStringArray, what: String, usual: int) -> int:
	var text: String = DevTools.argument(words, what)
	return text.to_int() if not text.is_empty() else usual
