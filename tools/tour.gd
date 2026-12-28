extends "res://tools/playtest_base.gd"
## Scripted tours of the parts a returning player sees, with screenshots in out/<tour>/.
##
##   --tour=season     the map of the season at its beginning, in the middle and at its end,
##                     then the harbour with everybody in it
##   --tour=open       the open river: the menu, a crossroads, a lost stretch, the end
##   --tour=late       a veteran: logbook, paints, settings, the last legs of Icebell Inlet
##                     and Corkscrew Run on wild with a contract, pause and the end panels
##   --tour=demo       the demo (start with --demo) to its end panel, wishlist, menu after
##   --tour=progress   menu with the daily river and the logbook, the voyage screen, the
##                     washtub and the barge on a wild river, the racing shell on Icebell
##                     Inlet and the raft on Corkscrew Run with every add-on, a paint and a
##                     pennant, a whole daily river to its end
##
## Run: tools\tour.cmd [WxH] [tour]
## Exit code 0 means every step saw what it expected.

const SEED: int = 4242
## Hull, river and how far down the river the screenshot is taken.
const HULL_RUNS: PackedVector3Array = [
	Vector3(1.0, 2.0, 0.12), Vector3(2.0, 2.0, 0.12), Vector3(3.0, 4.0, 0.2), Vector3(4.0, 5.0, 0.3)
]
const ALL_ADD_ONS: Dictionary = {
	"racer": 3,
	"fisher": 3,
	"icebreaker": 3,
	"circus": 3,
	"smuggler": 3,
	"tinker": 3,
}


func _run() -> void:
	if argument == "season":
		await _season()
	elif argument == "voice":
		await _voice()
	elif argument == "open":
		await _open_river()
	elif argument == "late":
		await _late()
	elif argument == "demo":
		await _demo()
	else:
		await _progress()


## The question about the microphone, at the first start and in the first lobby, with a microphone
## that hums.
func _voice() -> void:
	await _wait(1.0)
	VoiceAsk.stand_in = Hum.new()
	Settings.data.voice_asked = false
	Settings.data.voice_mode = SettingsData.VoiceMode.OFF
	var menu: Control = get_tree().current_scene
	for screen: MenuModal in [WelcomeScreen.new(), VoiceScreen.new()] as Array[MenuModal]:
		menu.add_child(screen)
		await _wait(0.5)
		await _shot(screen.name.to_snake_case())
		var ask: VoiceAsk = screen.find_child("VoiceAsk", true, false)
		ask.cycle.step(1)
		await _wait(0.4)
		await _shot(screen.name.to_snake_case() + "_yes")
		screen.queue_free()
		Settings.set_voice_mode(SettingsData.VoiceMode.OFF)
		await _wait(0.3)
	VoiceAsk.stand_in = null


class Hum:
	extends PlatformVoice

	func is_available() -> bool:
		return true

	func decode(_data: PackedByteArray) -> PackedFloat32Array:
		return PackedFloat32Array([0.2])


## The open river from the menu to its end, the legs ended by hand.
func _open_river() -> void:
	await _wait(1.0)
	SaveProfile.record_voyage(Save.data, 640, 22, 3, 180, true, 1)
	for stage: int in 4:
		SaveProfile.add_seals(Save.data, stage, StageDefs.ARRIVED)
	SaveProfile.add_open(Save.data, 3, -1, PackedInt32Array())
	await _focus("Play")
	await _key(KEY_ENTER)
	await _wait(0.6)
	await _expect_node("VoyageScreen")
	var screen: VoyageScreen = _find("VoyageScreen") as VoyageScreen
	screen.choice.pick_open()
	await _wait(0.4)
	await _shot("menu")
	GameSession.seed_value = SEED
	await _focus("CastOff")
	await _key(KEY_ENTER)
	await _wait(1.5)
	await _expect_scene("Game")
	var game: Game = _game()
	await _shot("dock")
	for outcome: int in [0, 0, 1, 1, 1]:
		var leg: LegSim = game.voyage.leg
		leg.outcome = LegResult.Outcome.SUNK if outcome == 1 else LegResult.Outcome.DELIVERED
		if outcome == 0:
			for crate: CrateState in leg.cargo.crates:
				leg.cargo.place_on_deck(crate, CargoSim.deck_slot(crate.id % 6))
			var big: int = MixCode.big(game.voyage.stage)
			leg.troubles.diary = PackedInt32Array([big * 16 + TroubleRecord.Phase.BEATEN])
		leg.phase = LegSim.Phase.DONE
		await _wait(5.0)
		await _shot("slip")
		if game.voyage.phase == VoyageSim.Phase.ENDED:
			break
		await _key(KEY_ENTER)
		await _wait(1.5)
		await _shot("yard")
		await _focus("Continue")
		await _key(KEY_ENTER)
		await _wait(1.2)
		await _shot("crossroads")
		await _focus("Way1")
		await _key(KEY_ENTER)
		await _wait(0.3)
		await _shot("picked")
		await _wait(2.5)


## The map of the season: at the beginning, in the middle with a closed stage picked, and done.
func _season() -> void:
	await _wait(1.0)
	# Who has never rowed goes to the river at once.
	SaveProfile.record_voyage(Save.data, 640, 22, 3, 180, true, 1)
	var steps: PackedInt32Array = [0, 5, 12]
	for step: int in steps:
		for stage: int in step:
			var seals: int = 7 if stage % 2 == 0 or step == 12 else StageDefs.ARRIVED
			SaveProfile.add_seals(Save.data, stage, seals)
		await _focus("Play")
		await _key(KEY_ENTER)
		await _wait(0.6)
		await _expect_node("VoyageScreen")
		await _shot("map_%d" % step)
		if step == 5:
			await _focus("Stage9")
			await _wait(0.2)
			await _key(KEY_ENTER)
			await _wait(0.4)
			await _shot("map_closed")
		await _key(KEY_ESCAPE)
		await _wait(0.5)
	await _harbour()


## Everybody who was served stands behind the dock, and Auntie's pennant flies.
func _harbour() -> void:
	SaveProfile.add_stats(Save.data, {"auntie": 1})
	SaveProfile.set_pennant(Save.data, "auntie")
	GameSession.seed_value = SEED
	GameSession.start_solo(0)
	SceneRouter.go_to_game()
	await _wait(1.5)
	await _expect_scene("Game")
	var game: Game = _game()
	if game == null:
		return
	await _shot("harbour_dock")
	game.pilots[0] = AutoPilot.new(0, 7, 0.08)
	var leg: LegSim = game.voyage.leg
	Engine.time_scale = _speed
	for far: float in [4.0, 12.0, 20.0]:
		var at: float = River.DOCK_Y + far
		await _until(func() -> bool: return leg.boat.position.y > at or leg.is_done(), 100.0)
		await _shot("harbour_%d" % roundi(far))
	Engine.time_scale = 1.0


## A veteran: half of the logbook, every river open. The logbook to its end, the voyage and
## settings screens, then the last legs of Icebell Inlet and Corkscrew Run on wild and high water
## with a late contract taken in the yard between them, and the end of the river.
func _late() -> void:
	await _wait(1.0)
	var veteran: Dictionary = {}
	for index: int in AchievementDefs.count():
		var id: String = AchievementDefs.IDS[index]
		var goal: int = AchievementDefs.goal(id)
		var value: int = goal if index % 2 == 0 else goal / 2
		var stat: String = AchievementDefs.stat(id)
		veteran[stat] = maxi(Loose.number(veteran, stat), value)
	veteran["tide"] = 2
	SaveProfile.add_stats(Save.data, veteran)
	for voyage: int in 6:
		SaveProfile.record_voyage(Save.data, 1480, 40, 1, 420, true, 5)
	Save.save_game()
	SceneRouter.go_to_menu()
	await _wait(1.4)
	await _expect_scene("MainMenu")
	await _shot("menu")
	await _focus("Logbook")
	await _key(KEY_ENTER)
	await _wait(0.6)
	await _expect_node("LogbookScreen")
	await _shot("logbook")
	for step: int in 40:
		await _key(KEY_DOWN)
	await _wait(0.4)
	await _shot("logbook_end")
	await _key(KEY_ESCAPE)
	await _wait(0.5)
	await _focus("Play")
	await _key(KEY_ENTER)
	await _wait(0.5)
	await _expect_node("VoyageScreen")
	await _focus("Paint")
	await _key(KEY_RIGHT)
	await _wait(0.3)
	await _shot("voyage_looks")
	await _focus("Difficulty")
	await _key(KEY_LEFT)
	await _key(KEY_LEFT)
	await _wait(0.3)
	await _shot("voyage_tide")
	await _key(KEY_ESCAPE)
	await _wait(0.5)
	await _focus("Settings")
	await _key(KEY_ENTER)
	await _wait(0.5)
	await _expect_node("SettingsScreen")
	await _shot("settings")
	for step: int in 30:
		await _key(KEY_DOWN)
	await _wait(0.4)
	await _shot("settings_end")
	await _key(KEY_ESCAPE)
	await _wait(0.5)
	for river: int in [4, 5]:
		# The second one on high water: the hull leaks, and a win opens the next step.
		await _late_river(river, DifficultyDefs.Level.WILD if river == 4 else 5)
		if _failed:
			return


## Legs three and four of a river on wild, a contract between them, the end panel.
func _late_river(river: int, level: int) -> void:
	GameSession.seed_value = SEED + river
	GameSession.start_solo(river)
	GameSession.choose(0, level)
	SceneRouter.go_to_game()
	await _wait(1.5)
	await _expect_scene("Game")
	var game: Game = _game()
	if game == null:
		return
	game.voyage.leg_index = 2
	game.voyage.start_leg()
	game.play_leg_again()
	await _wait(0.5)
	game.pilots[0] = AutoPilot.new(0, 7, 0.08)
	var tag: String = RiverDefs.IDS[river]
	await _row_leg(game, "%s_leg3" % tag)
	if _failed:
		return
	await _expect_node("ResultPanel")
	await _shot("%s_result" % tag)
	await _key(KEY_ENTER)
	await _wait(0.7)
	await _expect_node("ShopPanel")
	await _shot("%s_yard" % tag)
	if not game.voyage.offers.is_empty():
		await _focus("Contract_" + game.voyage.offers[0])
		await _key(KEY_ENTER)
		await _wait(0.3)
		await _shot("%s_contract" % tag)
	await _focus("Continue")
	await _key(KEY_ENTER)
	await _wait(1.0)
	await _key(KEY_ESCAPE)
	await _wait(0.5)
	await _expect_node("PauseMenu")
	await _shot("%s_pause" % tag)
	await _key(KEY_ESCAPE)
	await _wait(0.4)
	await _row_leg(game, "%s_leg4" % tag)
	await _wait(1.6)
	await _expect_node("EndPanel")
	await _shot("%s_end" % tag)


## Rows a leg with the pilot and takes a picture at the dock and three on the river.
func _row_leg(game: Game, tag: String) -> void:
	var leg: LegSim = game.voyage.leg
	Engine.time_scale = _speed
	await _until(func() -> bool: return leg.cargo.aboard_count() >= 2 or leg.is_done(), 100.0)
	Engine.time_scale = 1.0
	await _wait(0.4)
	await _shot("%s_dock" % tag)
	for target: float in [0.2, 0.55, 0.85]:
		Engine.time_scale = _speed
		await _until(func() -> bool: return leg.progress() >= target or leg.is_done(), 300.0)
		Engine.time_scale = 1.0
		if leg.is_done():
			break
		await _wait(0.6)
		await _shot("%s_%d" % [tag, roundi(target * 100.0)])
	Engine.time_scale = _speed
	await _until(func() -> bool: return game.voyage.phase != VoyageSim.Phase.LEG, 300.0)
	Engine.time_scale = 1.0
	await _wait(2.0)


## The demo from the first press to its end panel, the wishlist button and the menu after.
func _demo() -> void:
	await _wait(1.2)
	await _expect_scene("MainMenu")
	await _shot("menu")
	await _focus("Play")
	await _key(KEY_ENTER)
	await _wait(1.4)
	await _expect_scene("Game")
	var game: Game = _game()
	if game == null:
		return
	game.pilots[0] = AutoPilot.new(0, 7, 0.08)
	await _row_leg(game, "demo_leg1")
	await _expect_node("ResultPanel")
	await _shot("demo_result")
	await _key(KEY_ENTER)
	await _wait(0.7)
	await _expect_node("ShopPanel")
	await _shot("demo_yard")
	await _focus("Continue")
	await _key(KEY_ENTER)
	await _wait(1.0)
	await _row_leg(game, "demo_leg2")
	await _wait(1.6)
	await _expect_node("EndPanel")
	await _shot("demo_end")
	var wishlist: Node = _find("Wishlist")
	if wishlist != null:
		await _focus("Wishlist")
		await _key(KEY_ENTER)
		await _wait(0.4)
		await _shot("demo_wishlist")
	await _focus("Menu")
	await _key(KEY_ENTER)
	await _wait(1.4)
	await _expect_scene("MainMenu")
	await _shot("demo_menu_after")
	await _focus("Play")
	await _key(KEY_ENTER)
	await _wait(0.6)
	await _shot("demo_voyage_screen")
	await _key(KEY_ESCAPE)
	await _wait(0.4)
	await _focus("Logbook")
	await _key(KEY_ENTER)
	await _wait(0.6)
	await _shot("demo_logbook")
	# The entries of the full game stand last and say so.
	for step: int in 40:
		await _key(KEY_DOWN)
	await _wait(0.4)
	await _shot("demo_logbook_end")


## The reasons to come back, as a player who finished a few voyages sees them.
func _progress() -> void:
	await _wait(1.0)
	SaveProfile.record_voyage(Save.data, 1180, 40, 6, 420, true, 5)
	SaveProfile.record_voyage(Save.data, 640, 22, 3, 180, true, 1)
	(
		SaveProfile
		. add_stats(
			Save.data,
			{
				"legs_delivered": 22,
				"crabs": 31,
				"best_streak": 11,
				"falls": 4,
				"won_mellow": 1,
				"delivered_fish": 6,
				"synced_strokes": 640,
			}
		)
	)
	Save.save_game()
	# The first start asks for language, size, motion, flashes and colors once.
	Settings.data.welcomed = false
	SceneRouter.go_to_menu()
	await _wait(1.4)
	await _expect_scene("MainMenu")
	await _expect_node("WelcomeScreen")
	await _shot("welcome")
	await _focus("Go")
	await _key(KEY_ENTER)
	await _wait(0.5)
	await _shot("menu")
	await _focus("Credits")
	await _key(KEY_ENTER)
	await _wait(0.6)
	await _expect_node("CreditsScreen")
	await _shot("credits")
	await _key(KEY_ESCAPE)
	await _wait(0.5)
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
	await _focus("Kind")
	await _key(KEY_RIGHT)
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
	for run: Vector3 in HULL_RUNS:
		var hull: int = roundi(run.x)
		GameSession.seed_value = SEED + hull
		GameSession.start_solo(roundi(run.y))
		GameSession.choose(hull, DifficultyDefs.Level.WILD if hull == 2 else 1)
		var dressed: bool = hull >= 3
		SaveProfile.set_paint(Save.data, "sunset" if dressed else "classic")
		SaveProfile.set_pennant(Save.data, "stripes" if dressed else "none")
		SceneRouter.go_to_game()
		await _wait(1.5)
		await _expect_scene("Game")
		var game: Game = _game()
		if game == null:
			return
		if dressed:
			# Only the model: the leg keeps the spec it was built with.
			game.voyage.upgrades = ALL_ADD_ONS.duplicate()
			game.publish()
			await _wait(0.4)
		await _shot("dock_%s" % HullDefs.id_at(hull))
		game.pilots[0] = AutoPilot.new(0, 7, 0.08)
		var leg: LegSim = game.voyage.leg
		var far: float = run.z
		Engine.time_scale = _speed
		await _until(func() -> bool: return leg.progress() > far or leg.is_done(), 100.0)
		Engine.time_scale = 1.0
		await _wait(0.6)
		await _shot("river_%s" % HullDefs.id_at(hull))
		var hazard: float = _first_hazard(leg.river)
		if hazard > 0.0 and not leg.is_done():
			leg.boat.position = Vector2(leg.river.lane_x_at(hazard), hazard)
			leg.boat.velocity = Vector2(0.0, 1.0)
			await _wait(2.0)
			await _shot("hazard_%s" % HullDefs.id_at(hull))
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


## Where the boat waits in front of the first floe door or next to the first whirlpool, 0 for
## a river without them.
static func _first_hazard(river: River) -> float:
	if not river.floe_gates.is_empty():
		return river.floe_gates[0].x - 13.0
	if not river.whirls.is_empty():
		return river.whirls[0].y - 6.0
	return 0.0
