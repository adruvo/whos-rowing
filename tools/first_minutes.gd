extends "res://tools/playtest_base.gd"
## Somebody who read nothing: looks around, loads a little and rows badly, voyage after
## voyage for a number of game minutes. The pictures show what a new player gets to see.
##
##   --first=N          game minutes to play
## Options: --album=N (a picture every N game seconds), --lang=sk, --speed=N, --out=SUFFIX.
##
## Run: tools\first_minutes.cmd [WxH] [language] [minutes]

var _minutes: float = 0.0


func _ready() -> void:
	_minutes = argument.to_float()
	argument = "first"
	super()


func _run() -> void:
	await _wait(1.5)
	await _shot("menu")
	await _focus("Friends")
	await _key(KEY_ENTER)
	await _wait(0.8)
	await _shot("crew")
	await _key(KEY_ESCAPE)
	await _wait(0.6)
	GameSession.seed_value = 4242
	await _focus("Play")
	# The cut into the game counts too: the first river is built there.
	_measure = true
	await _key(KEY_ENTER)
	await _wait(1.2)
	await _expect_scene("Game")
	if _failed:
		return
	await _wait(5.0)
	var game: Game = _game()
	var until: float = maxf(_minutes, 1.0) * 60.0
	var played: float = 0.0
	var seen: int = VoyageSim.Phase.LEG
	game.pilots[0] = _novice(0)
	Engine.time_scale = _speed
	while played < until and not _failed:
		await get_tree().process_frame
		played += get_process_delta_time()
		var phase: VoyageSim.Phase = game.voyage.phase
		if phase == seen:
			continue
		seen = phase
		Engine.time_scale = 1.0
		var label: String = VoyageSim.Phase.keys()[phase]
		if phase == VoyageSim.Phase.RESULT or phase == VoyageSim.Phase.ENDED:
			# The moment at the finish (or of going down) before the panel opens.
			await _wait(0.7)
			await _shot(label.to_lower() + "_arrival")
			await _wait(1.1)
		else:
			await _wait(1.8)
		await _shot(label.to_lower())
		if phase == VoyageSim.Phase.RESULT or phase == VoyageSim.Phase.SHOP:
			await _key(KEY_ENTER)
		elif phase == VoyageSim.Phase.ENDED:
			await _shut_album()
			await _focus("Again")
			await _key(KEY_ENTER)
			await _wait(0.5)
			await _shot("again")
		Engine.time_scale = _speed
	_measure = false
	_report_frames()


## Rows like a person on the first evening.
func _novice(slot: int) -> AutoPilot:
	var pilot: AutoPilot = AutoPilot.new(slot, 7, 0.3)
	pilot.style = AutoPilot.Style.CHAOS
	return pilot
