extends "res://tools/playtest_base.gd"
## A whole voyage of four legs, alone with a duck, from the first press in the menu to the end
## panel and back: every panel by keys, a contract and as many parts as the coins buy in every
## boatyard. Prints how long each leg, dock and panel took.
##
##   --voyage=0         on this river (from 0)
##   --sloppy=N         how careless the rower is in percent, 12 without it
##   --clumsy           a rower who hammers the button; losing the boat is fine then
##   --album=N          a picture every N game seconds, to read the evening like a comic
## Run: godot --path . --resolution 1280x800 -- --voyage=2 --speed=3
## Exit code 0 means the voyage came to its end and nothing was missing on the way.

const SEED: int = 777
## Longest wait for something in the voyage, real seconds.
const LONG: float = 900.0
const DOCK_MOST: float = 30.0


func _run() -> void:
	await _wait(1.0)
	await _expect_scene("MainMenu")
	var river: int = clampi(argument.to_int(), 0, RiverDefs.count() - 1)
	GameSession.seed_value = SEED + river
	if river == 0:
		await _focus("Play")
		await _key(KEY_ENTER)
	else:
		GameSession.start_solo(river)
		SceneRouter.go_to_game()
	await _wait(1.0)
	await _expect_scene("Game")
	if _failed:
		return
	var game: Game = _game()
	var words: PackedStringArray = OS.get_cmdline_user_args()
	var sloppy: String = DevTools.argument(words, "--sloppy")
	var clumsy: bool = not DevTools.argument(words, "--clumsy").is_empty()
	game.pilots[0] = AutoPilot.new(0, SEED, sloppy.to_float() / 100.0 if sloppy != "" else 0.12)
	if clumsy:
		game.pilots[0].style = AutoPilot.Style.MASH
	var legs: int = 0
	while not _failed:
		await _row(game, legs)
		legs += 1
		if game.voyage.phase == VoyageSim.Phase.ENDED or _failed:
			break
		await _yard(game, legs)
	if _failed:
		return
	await _expect_node("EndPanel")
	await _wait(1.0)
	await _shot("end")
	var voyage: VoyageSim = game.voyage
	print(
		(
			"VOYAGE river %d: %d of %d legs, won %s, earned %d, contracts %d"
			% [river, legs, voyage.leg_total, voyage.won, voyage.earned, voyage.contracts_done]
		)
	)
	if not clumsy and (not voyage.won or legs != RiverDefs.LEGS_PER_RIVER):
		_fail("a careful rower should bring the boat home after four legs")
	await _focus("Menu")
	await _key(KEY_ENTER)
	await _wait(1.5)
	await _expect_scene("MainMenu")
	var again: Control = _find("Continue")
	if again != null and again.is_visible_in_tree():
		_fail("a finished voyage should not be offered again")
	await _shot("menu_after")


func _row(game: Game, index: int) -> void:
	var leg: LegSim = game.voyage.leg
	Engine.time_scale = _speed
	await _until(func() -> bool: return leg.phase != LegSim.Phase.DOCK, LONG)
	var dock: float = float(leg.tick) / float(LegSim.TICKS_PER_SECOND)
	if dock > DOCK_MOST:
		_fail("the dock of leg %d took %.0f s" % [index + 1, dock])
	await _until(func() -> bool: return leg.is_done(), LONG)
	Engine.time_scale = 1.0
	await _until(func() -> bool: return game.current_panel() != null, PATIENCE)
	await _wait(1.2)
	await _shot("leg%d_paid" % (index + 1))
	print(
		(
			"VOYAGE leg %d: dock %.0f s, river %.0f s, %d of %d crates, %d ducklings, %d bumps, hull %d"
			% [
				index + 1,
				dock,
				float(leg.river_ticks) / float(LegSim.TICKS_PER_SECOND),
				leg.result().delivered,
				leg.cargo.crates.size(),
				Ducklings.count(leg.ducklings),
				leg.bumps,
				roundi(leg.boat.hull)
			]
		)
	)


func _yard(game: Game, index: int) -> void:
	await _expect_node("ResultPanel")
	await _key(KEY_ENTER)
	await _wait(0.8)
	await _expect_node("ShopPanel")
	if _failed:
		return
	var voyage: VoyageSim = game.voyage
	if not voyage.offers.is_empty():
		game.command_contract(voyage.offers[index % voyage.offers.size()])
		await _wait(0.4)
	var bought: PackedStringArray = PackedStringArray()
	for button: Node in _find("ShopPanel").find_children("Buy_*", "Button", true, false):
		var id: String = String(button.name).trim_prefix("Buy_")
		if bought.size() < 3 and voyage.blocked_reason(id).is_empty():
			await _focus(String(button.name))
			await _key(KEY_ENTER)
			await _wait(0.2)
			bought.append(id)
	await _shot("leg%d_yard" % index)
	print("VOYAGE yard %d: contract %s, bought %s" % [index, voyage.contract, ", ".join(bought)])
	await _focus("Continue")
	await _key(KEY_ENTER)
	await _wait(1.0)
	if voyage.phase != VoyageSim.Phase.LEG:
		_fail("the boatyard should let the crew go")
