extends "res://tools/crew_evening.gd"
## One meeting with somebody who makes trouble (docs/trouble.md), four players in one window, as
## frames: from the moment they come to the moment they are gone.
##
##   --meet=goose           TroubleDefs id, or two with a + for a pair
## Options: --river=N (2) --leg=N (2), --twist=N (0), --mood=N (TroubleRecord.Mood, 0: first time),
##   --rowers=well|crates|never (well), --crew=N (4), --every=N (3 frames), --at=N (m, 62),
##   --stage=ID (StageDefs: the last leg of it with its big one, and the panels after it),
##   --visitors, --visitors=moose,bear: every visitor of the open river (VisitorDefs), three frames
##   each,
##   --quality=N (the graphics level), --caught (they row into the net beside its gap).
## Run with --fixed-fps 30, so every frame is the same time however slow the PC is.

const ANSWERS: PackedStringArray = ["well", "crates", "never"]
## Pictures go on so long after the last word (s).
const AFTER: float = 4.0


func _init() -> void:
	_title = "trouble"


func _run() -> void:
	var words: PackedStringArray = OS.get_cmdline_user_args()
	await _wait(1.0)
	if words.has("--quality"):
		Settings.set_graphics(DevTools.argument(words, "--quality").to_int() + 1)
	GameSession.seed_value = 4242
	var on: int = StageDefs.index_of(DevTools.argument(words, "--stage"))
	var crew: int = clampi(_number(words, "--crew", 4), 1, 4)
	var river: int = _number(words, "--river", 2)
	if crew == 1:
		GameSession.start_solo(river)
	else:
		await _gather(crew, river)
	if _failed:
		return
	if on >= 0:
		GameSession.choose(0, 1, -1, KitDefs.FIRST, on)
	SceneRouter.go_to_game()
	await _expect_scene("Game")
	await _until(func() -> bool: return _game() != null and _game().voyage != null, 30.0)
	if _failed:
		return
	var game: Game = _game()
	var voyage: VoyageSim = game.voyage
	var visitors: String = DevTools.argument(words, "--visitors")
	if not visitors.is_empty():
		await _film_visitors(game, visitors.trim_prefix("1"), crew)
		return
	var stage: String = DevTools.argument(words, "--stage")
	if stage.is_empty():
		voyage.leg_index = clampi(_number(words, "--leg", 2), 0, voyage.leg_total - 1)
		voyage.start_leg()
	else:
		voyage.contract = ""
		voyage.leg_index = voyage.leg_total - 1
		voyage.start_leg()
	var leg: LegSim = voyage.leg
	if stage.is_empty():
		leg.river.troubles = _wanted(leg, words)
	leg.troubles.memory.fill(_number(words, "--mood", 0))
	game.play_leg_again()
	var said: String = DevTools.argument(words, "--rowers")
	for slot: int in crew:
		var pilot: AutoPilot = AutoPilot.new(slot, 7 + slot, 0.1)
		pilot.trouble.answer = maxi(ANSWERS.find(said), 0) as TroublePilot.Answer
		game.pilots[slot] = pilot
	await _until(func() -> bool: return not game.world.is_loading(), 20.0)
	if not stage.is_empty():
		await _film_stage(game, leg, _number(words, "--every", 60))
		return
	await _film(game, leg, _number(words, "--every", 3))


## some: their ids, "" for all of them.
func _film_visitors(game: Game, some: String, crew: int) -> void:
	var voyage: VoyageSim = game.voyage
	for who: int in VisitorDefs.count():
		if not some.is_empty() and not VisitorDefs.IDS[who] in some.split(","):
			continue
		voyage.leg_index = who % 3
		voyage.river_index = who % 4
		var place: Vector2i = Vector2i(voyage.river_index, voyage.leg_index)
		var code: int = MixCode.make(place, StageDefs.Rule.FRAGILE, 0, -1, 0, 4)
		voyage.stage = MixCode.with_visitor(code, who)
		voyage.start_leg()
		var leg: LegSim = voyage.leg
		var spot: Vector4 = Vector4.ZERO
		for one: Vector4 in leg.river.troubles:
			spot = one if roundi(one.x) == TroubleDefs.Kind.VISITOR else spot
		leg.river.troubles = PackedVector4Array([spot])
		game.play_leg_again()
		for slot: int in crew:
			var pilot: AutoPilot = AutoPilot.new(slot, 7 + slot, 0.1)
			pilot.trouble.answer = TroublePilot.Answer.WELL
			game.pilots[slot] = pilot
		await _until(func() -> bool: return not game.world.is_loading(), 20.0)
		await _until(func() -> bool: return leg.phase == LegSim.Phase.RIVER, 60.0)
		leg.boat.put_at(leg.river, Vector2(leg.river.lane_x_at(spot.z - 34.0), spot.z - 34.0))
		var here: Callable = func() -> bool:
			return (
				not leg.troubles.active.is_empty()
				and leg.troubles.active[0].now.phase == TroubleRecord.Phase.HERE
			)
		await _until(here, 40.0)
		await _wait(0.5)
		await _shot(VisitorDefs.IDS[who])
		await _wait(0.9)
		await _shot(VisitorDefs.IDS[who])
		await _until(func() -> bool: return not leg.troubles.diary.is_empty(), 25.0)
		await _wait(0.8)
		await _shot(VisitorDefs.IDS[who])
		print("VISITOR %s ended %s" % [VisitorDefs.IDS[who], leg.troubles.diary])


## The whole last leg of a stage of the season, a frame now and then and one shortly after every
## event of its big one. --from=N, --to=N: only between these places (m).
func _film_stage(game: Game, leg: LegSim, every: int) -> void:
	var words: PackedStringArray = OS.get_cmdline_user_args()
	var from: float = float(_number(words, "--from", 0))
	var to: float = float(_number(words, "--to", 9999))
	var frame: int = 0
	var soon: int = -1
	while (
		not leg.is_done() and leg.boat.position.y < to and game.voyage.phase == VoyageSim.Phase.LEG
	):
		await get_tree().process_frame
		frame += 1
		soon -= 1
		if leg.boat.position.y < from:
			continue
		for event: SimEvent in leg.events:
			if event.type == SimEvent.Type.TROUBLE and soon < 0:
				soon = 14
		if soon == 0 or frame % every == 0:
			await _shot("f")
	for panel: int in 4:
		if game.voyage == null or leg.boat.position.y < leg.river.finish_y() - 1.0:
			break
		await _wait(3.0)
		await _shot("panel")
		if game.voyage.phase == VoyageSim.Phase.ENDED:
			break
		await _key(KEY_ENTER)
	print("STAGE FILM %d frames, diary %s" % [frame, leg.troubles.diary])


func _film(game: Game, leg: LegSim, every: int) -> void:
	var from: float = leg.river.troubles[0].z - 6.0
	if TroubleDefs.HAS_PLACE[roundi(leg.river.troubles[0].x)] == 1:
		from -= 40.0
	await _until(func() -> bool: return leg.boat.position.y >= from or leg.is_done(), 300.0)
	if OS.get_cmdline_user_args().has("--caught"):
		var record: TroubleRecord = TroubleRecord.new()
		record.twist = roundi(leg.river.troubles[0].y)
		record.place.y = leg.river.troubles[0].z
		record.way = TroubleNet.gap(leg.river, record, record.place.y)
		for tick: int in 2000:
			await get_tree().process_frame
			if leg.boat.position.y > record.place.y - 9.0:
				break
		leg.boat.position.x = TroubleNet.gap_x(leg.river, record) - record.side() * 4.6
	var kinds: int = leg.river.troubles.size()
	var frame: int = 0
	var after: float = AFTER
	while not leg.is_done() and after > 0.0 and game.voyage.phase == VoyageSim.Phase.LEG:
		await get_tree().process_frame
		if frame % every == 0:
			await _shot("f")
		frame += 1
		if leg.troubles.diary.size() >= kinds:
			after -= 1.0 / 30.0
	print("TROUBLE FILM %d frames, diary %s" % [frame, leg.troubles.diary])


func _wanted(leg: LegSim, words: PackedStringArray) -> PackedVector4Array:
	var list: PackedVector4Array = PackedVector4Array()
	var at: float = float(_number(words, "--at", 62))
	var twist: float = float(_number(words, "--twist", 0))
	for id: String in DevTools.argument(words, "--meet").split("+"):
		var kind: int = maxi(TroubleDefs.IDS.find(id), 1)
		list.append(Vector4(float(kind), twist, at, 0.0 if list.is_empty() else 1.0))
		if TroubleDefs.HAS_PLACE[kind] == 1:
			TroubleDealer.clear(leg.river, at)
		at += TroubleDealer.PAIR_AHEAD
	return list


func _number(words: PackedStringArray, what: String, usual: int) -> int:
	var text: String = DevTools.argument(words, what)
	return text.to_int() if not text.is_empty() else usual
