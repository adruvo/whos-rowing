extends "res://tools/playtest_base.gd"
## Scripted tours of the parts a returning player sees, with screenshots in out/<tour>/.
##
##   --tour=progress   menu with the daily river and the logbook, the voyage screen, the
##                     washtub and the barge on a wild river, a whole daily river to its end
##
## Run: tools\tour.cmd [WxH] [tour]
## Exit code 0 means every step saw what it expected.

const SEED: int = 4242


func _run() -> void:
	await _progress()


## The reasons to come back, as a player who finished a few voyages sees them.
func _progress() -> void:
	await _wait(1.0)
	SaveProfile.record_voyage(Save.data, 1180, 40, 6, 420, true, 5)
	SaveProfile.record_voyage(Save.data, 640, 22, 3, 180, true, 1)
	SaveProfile.add_stats(
		Save.data,
		{"legs_delivered": 9, "crabs": 31, "best_streak": 11, "falls": 4, "won_mellow": 1}
	)
	Save.save_game()
	SceneRouter.go_to_menu()
	await _wait(1.4)
	await _expect_scene("MainMenu")
	await _shot("menu")
	await _focus("Play")
	await _key(KEY_ENTER)
	await _wait(0.5)
	await _expect_node("VoyageScreen")
	await _shot("voyage_screen")
	await _focus("Boat")
	await _key(KEY_RIGHT)
	await _focus("Difficulty")
	await _key(KEY_RIGHT)
	await _wait(0.3)
	await _shot("voyage_tub_wild")
	await _focus("River")
	for step: int in 3:
		await _key(KEY_RIGHT)
	await _wait(0.3)
	await _shot("voyage_daily")
	await _key(KEY_ESCAPE)
	await _wait(0.5)
	await _focus("Daily")
	await _key(KEY_ENTER)
	await _wait(0.6)
	await _expect_node("DailyScreen")
	await _shot("daily")
	await _key(KEY_ESCAPE)
	await _wait(0.5)
	await _focus("Logbook")
	await _key(KEY_ENTER)
	await _wait(0.6)
	await _expect_node("LogbookScreen")
	await _shot("logbook")
	for step: int in 12:
		await _key(KEY_DOWN)
	await _wait(0.4)
	await _shot("logbook_scrolled")
	await _key(KEY_ESCAPE)
	await _wait(0.5)
	if _failed:
		return
	for hull: int in [1, 2]:
		GameSession.seed_value = SEED + hull
		GameSession.start_solo(2)
		GameSession.choose(hull, DifficultyDefs.Level.WILD if hull == 2 else 1)
		SceneRouter.go_to_game()
		await _wait(1.5)
		await _expect_scene("Game")
		var game: Game = _game()
		if game == null:
			return
		await _shot("dock_%s" % HullDefs.id_at(hull))
		game.pilots[0] = AutoPilot.new(0, 7, 0.08)
		var leg: LegSim = game.voyage.leg
		Engine.time_scale = _speed
		await _until(func() -> bool: return leg.progress() > 0.12 or leg.is_done(), 100.0)
		Engine.time_scale = 1.0
		await _wait(0.6)
		await _shot("river_%s" % HullDefs.id_at(hull))
	# A whole daily river, each leg cut short at the finish line.
	var today: int = DailyDefs.day_of(int(Time.get_unix_time_from_system()))
	GameSession.start_solo(0)
	GameSession.choose(0, 1, today)
	SceneRouter.go_to_game()
	await _wait(1.5)
	var daily: Game = _game()
	if daily == null:
		return
	await _shot("daily_dock")
	daily.pilots[0] = AutoPilot.new(0, 7, 0.08)
	while not _failed and daily.voyage.phase != VoyageSim.Phase.ENDED:
		var now: LegSim = daily.voyage.leg
		Engine.time_scale = _speed
		await _until(func() -> bool: return now.phase == LegSim.Phase.RIVER, 100.0)
		Engine.time_scale = 1.0
		now.boat.position = Vector2(
			now.river.center_at(now.river.finish_y() - 6.0), now.river.finish_y() - 6.0
		)
		now.boat.heading = 0.0
		now.boat.velocity = Vector2(0.0, 4.0)
		await _until(func() -> bool: return daily.voyage.phase != VoyageSim.Phase.LEG, 20.0)
		await _wait(0.8)
		if daily.voyage.phase == VoyageSim.Phase.RESULT:
			daily.command_ready()
			await _wait(0.6)
			daily.command_ready()
			await _wait(1.0)
	await _wait(1.2)
	await _expect_node("EndPanel")
	await _shot("daily_end")
