extends "res://tools/playtest_base.gd"
## Four players in one boat with secret errands, and the river court after the leg, on the captain's
## screen. The other three are real guests of a session on this machine; bots hold the oars, do what
## their letters say and point at somebody.
##
##   --court=0              the river
##   --leg=2                the leg (1)
##   --errands=head,hat,ear,toss   who gets what, by slot, "" for nothing; as drawn without it. toss
##                         is no errand, only somebody who throws whoever stands about
##   --crew=4 --every=3     players, and a picture every so many frames (0 for only the court)
##   --from=2600           no pictures of the way before that frame
##   --quality=0
## Run with --fixed-fps 30 for a film. Pictures in out/court<suffix>, every photograph as it was
## taken in shot_<number>_<river>_<what>.png.


## Throws a friend who stands in the way, every now and then.
class Thrower:
	extends ErrandPilot

	func step(leg: LegSim) -> PlayerInput:
		var friend: int = _friend_in(leg, CrewMember.State.STANDING)
		if leg.phase != LegSim.Phase.RIVER or friend < 0 or leg.tick % 900 > 450:
			return super(leg)
		input.row = 0.0
		input.back = 0.0
		input.move = Vector2.ZERO
		var me: CrewMember = leg.crew.members[slot]
		if me.state == CrewMember.State.SEATED:
			_press_interact(leg)
		elif me.state == CrewMember.State.STANDING:
			_go_to_friend(leg, me, friend)
		return input


const NAMES: PackedStringArray = ["Ann", "Bob", "Cid", "Dan"]
const HATS: PackedInt32Array = [1, 5, 7, 12]

var _river: int = 0
var _guests: Array[NetSession] = []
var _host: NetSession
var _letters: Dictionary[int, PackedByteArray] = {}
var _every: int = 3
var _from: int = 0
var _frame: int = 0
var _shots: int = 0
var _spoiled: int = 0


func _ready() -> void:
	_river = argument.to_int()
	argument = _folder()
	has_court = true
	process_priority = 1000
	super()


## Where the pictures go.
func _folder() -> String:
	return "court"


func _process(delta: float) -> void:
	super(delta)
	for guest: NetSession in _guests:
		guest.poll()


func _run() -> void:
	var words: PackedStringArray = OS.get_cmdline_user_args()
	await _wait(1.0)
	var quality: String = DevTools.argument(words, "--quality")
	if not quality.is_empty():
		Settings.set_graphics(quality.to_int() + 1)
	var every: String = DevTools.argument(words, "--every")
	_every = every.to_int() if not every.is_empty() else 3
	_from = DevTools.argument(words, "--from").to_int()
	GameSession.seed_value = 4242
	var crew_text: String = DevTools.argument(words, "--crew")
	var crew: int = clampi(crew_text.to_int(), 1, 4) if not crew_text.is_empty() else 4
	if crew == 1:
		GameSession.start_solo(_river)
	else:
		await _gather(crew)
	if _failed:
		return
	SceneRouter.go_to_game()
	await _expect_scene("Game")
	await _until(func() -> bool: return _game() != null and _game().voyage != null, 30.0)
	if _failed:
		return
	var game: Game = _game()
	await _until(func() -> bool: return game.voyage.fault.secret != 0, 10.0)
	game.voyage.fault.secret = 4242
	game.voyage.leg_index = maxi(DevTools.argument(words, "--leg").to_int(), 1)
	game.voyage.start_leg()
	var wanted: String = DevTools.argument(words, "--errands")
	if not wanted.is_empty():
		var ids: PackedStringArray = wanted.split(",")
		for slot: int in mini(ids.size(), crew):
			game.voyage.fault.errands.give(slot, ErrandDefs.IDS.find(ids[slot]))
	game.play_leg_again()
	for slot: int in crew:
		var throws: bool = "toss" in wanted and wanted.split(",").find("toss") == slot
		var pilot: ErrandPilot = ErrandPilot.new(slot, 7 + slot, 0.1)
		if throws:
			pilot = Thrower.new(slot, 7 + slot, 0.1)
		pilot.take(game.voyage.fault.errands.errands[slot])
		pilot.say = func(call: int) -> void: game.voyage.hear(slot, call)
		game.pilots[slot] = pilot
	game.fault.booth.developed.connect(_keep)
	game.fault.booth.spoiled.connect(
		func(incident: Incident) -> void:
			_spoiled += 1
			print("COURT no picture of %s" % Incident.IDS[incident.kind])
	)
	await _film_leg(game)
	print("COURT %d photographs, %d not taken" % [_shots, _spoiled])
	await _film_court(game)


## Every photograph, in the order they were taken.
func _keep(incident: Incident, picture: Texture2D) -> void:
	_shots += 1
	var path: String = (
		"%s/shot_%02d_%d_%s.png" % [_out_dir, _shots, _river, Incident.IDS[incident.kind]]
	)
	for frame: int in 3:
		await get_tree().process_frame
	picture.get_image().save_png(path)


func _gather(crew: int) -> void:
	_host = NetSession.new()
	var transport: EnetTransport = EnetTransport.new("127.0.0.1", _port)
	if _host.host(transport, NAMES[0], HATS[0]) != OK:
		_fail("hosting on localhost failed")
		return
	for index: int in range(1, crew):
		var guest: NetSession = NetSession.new()
		guest.letter_received.connect(func(bytes: PackedByteArray) -> void: _letters[index] = bytes)
		guest.join(transport, NAMES[index], HATS[index])
		_guests.append(guest)
		await _until(
			func() -> bool:
				_host.poll()
				return guest.is_joined(),
			20.0
		)
	GameSession.start_host(_host, _river)


func _next() -> void:
	await get_tree().process_frame
	_frame += 1
	if _every > 0 and _frame >= _from and _frame % _every == 0:
		await _shot("f_%05d" % _frame)


## Reads the own letter once at the beginning, as a player would.
func _film_leg(game: Game) -> void:
	var note: ErrandNote = game.fault.note
	await _until(func() -> bool: return note.visible, 20.0)
	for frame: int in 130:
		if frame == 25:
			Input.action_press(&"letter")
		elif frame == 100:
			await _shot("letter_open")
			Input.action_release(&"letter")
		await _next()
	print("COURT letter: %s" % note.shown_text())
	var told: Dictionary[int, bool] = {}
	# What a photograph costs: the longer of the two frames around it, against the usual frame.
	var frames: PackedFloat32Array = PackedFloat32Array()
	var photo_frames: PackedFloat32Array = PackedFloat32Array()
	var taken: int = 0
	while game.voyage.phase == VoyageSim.Phase.LEG and not _failed:
		var before: int = Time.get_ticks_usec()
		await _next()
		var spent: float = float(Time.get_ticks_usec() - before) / 1000.0
		if game.fault.booth.taken != taken:
			taken = game.fault.booth.taken
			photo_frames.append(maxf(spent, frames[-1] if not frames.is_empty() else 0.0))
		frames.append(spent)
		for slot: int in game.pilots:
			var pilot: ErrandPilot = game.pilots[slot]
			pilot.is_done = game.voyage.fault.errands.is_done(slot)
			if pilot.is_done and not told.has(slot):
				told[slot] = true
				print("COURT slot %d did %s" % [slot, ErrandDefs.IDS[pilot.errand]])
	if _every == 0:
		frames.sort()
		print("COURT frame %.1f ms, with a photo %s" % [frames[frames.size() / 2], photo_frames])
	for slot: int in _letters:
		var letter: SecretLetter = SecretLetter.read(_letters[slot])
		print("COURT guest %d reads errand %d, done %s" % [slot, letter.errand, letter.is_done])


func _film_court(game: Game) -> void:
	if not game.voyage.fault.is_sitting():
		_fail("no court after this leg")
		return
	var album: Dictionary[String, Texture2D] = game.fault.booth.all_taken()
	for id: String in album:
		album[id].get_image().save_png("%s/photo_%d_%s.png" % [_out_dir, _river, id])
	var dice: SimRng = SimRng.new(77 + _river)
	var clock: float = 0.0
	var stage: int = -1
	while game.voyage.fault.is_sitting() and not _failed:
		await _next()
		clock += 1.0 / 30.0
		var court: CourtSim = game.voyage.fault.court
		for slot: int in game.voyage.player_count:
			if court.points[slot] == CourtSim.NOBODY and clock > 4.0 + 0.9 * float(slot):
				var at: int = ErrandPilot.suspect_of(court.to_state(), slot, dice)
				if slot == 0:
					game.fault.point(at)
				else:
					_guests[slot - 1].send_command(NetSession.Command.POINT, str(at))
		if int(court.stage) != stage:
			stage = court.stage
			print("COURT stage %d after %.1f s" % [stage, clock])
			for wait: int in 40:
				await _next()
				clock += 1.0 / 30.0
			await _shot("stage_%d" % stage)
	await _wait(0.8)
	await _shot("after")
	print("COURT %.1f s, bucket %d" % [clock, game.voyage.fault.bucket])
	for guest: NetSession in _guests:
		guest.close()
	_guests.clear()
	GameSession.leave()
