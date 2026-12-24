extends "res://tools/playtest_base.gd"
## A crew of up to four in one window: the captain's screen, the other seats are real guests of the
## session on this machine whose oars pilots hold. For the first minutes of people who read nothing,
## for looking at a whole evening, and for measuring the sound of a full boat.
##
##   --evening=N        game minutes to play from the menu on
## Options: --crew=N (4), --rowers=beginners|friends (friends row well), --river=N --leg=N,
##   --album=N (a picture every N game seconds), --lang=sk, --speed=N,
##   --sound (records every bus into out/evening<suffix>/*.wav; speed 1, nothing on the speakers),
##   --out=SUFFIX.
## Everything that happens is printed with its second: "EVENING 12.4 BUMP 0.8".

const NAMES: PackedStringArray = ["Ann", "Bob", "Cid", "Dan"]
const BUSES: Array[StringName] = [&"Cue", &"SFX", &"Music", &"UI", &"Master"]
## Not worth a line.
const QUIET: Array[SimEvent.Type] = [SimEvent.Type.QUACK]

## The name of the folder in out/ and of the files of this run.
var _title: String = "evening"
var _minutes: float = 0.0
var _guests: Array[NetSession] = []
var _host: NetSession
var _clock: float = 0.0
var _told: Dictionary[int, bool] = {}
var _hint: String = ""
var _cue: AudioStream
var _records: Dictionary[StringName, AudioEffectRecord] = {}


func _ready() -> void:
	_minutes = maxf(argument.to_float(), 0.5)
	argument = _title
	process_priority = 1000
	super()


func _process(delta: float) -> void:
	super(delta)
	_clock += delta
	for guest: NetSession in _guests:
		guest.poll()
	if _cue != null:
		_part_the_cue()
	var game: Game = _game()
	if game == null or game.voyage == null or game.hud == null:
		return
	_tell(game)


func _run() -> void:
	var words: PackedStringArray = OS.get_cmdline_user_args()
	await _wait(1.0)
	GameSession.seed_value = 4242
	var crew_text: String = DevTools.argument(words, "--crew")
	var crew: int = clampi(crew_text.to_int(), 1, 4) if not crew_text.is_empty() else 4
	var river: int = DevTools.argument(words, "--river").to_int()
	if crew == 1:
		GameSession.start_solo(river)
	else:
		await _gather(crew, river)
	if _failed:
		return
	_clock = 0.0
	SceneRouter.go_to_game()
	await _expect_scene("Game")
	await _until(func() -> bool: return _game() != null and _game().voyage != null, 30.0)
	if _failed:
		return
	var game: Game = _game()
	var leg_text: String = DevTools.argument(words, "--leg")
	if not leg_text.is_empty():
		game.voyage.leg_index = clampi(leg_text.to_int(), 0, game.voyage.leg_total - 1)
		game.voyage.start_leg()
		game.play_leg_again()
	var friends: bool = DevTools.argument(words, "--rowers") == "friends"
	for slot: int in crew:
		var made: GDScript = AutoPilot if friends else load("res://tools/beginner_pilot.gd")
		game.pilots[slot] = made.new(slot, 7 + slot, 0.1 if friends else 0.3)
	if words.has("--sound"):
		_speed = 1.0
		_listen()
	Engine.time_scale = _speed
	await _play(game, _minutes * 60.0)
	Engine.time_scale = 1.0
	_store()


func _gather(crew: int, river: int) -> void:
	_host = NetSession.new()
	var transport: EnetTransport = EnetTransport.new("127.0.0.1", _port)
	if _host.host(transport, NAMES[0], 1) != OK:
		_fail("hosting on localhost failed")
		return
	for index: int in range(1, crew):
		var guest: NetSession = NetSession.new()
		guest.join(transport, NAMES[index], 1 + index)
		_guests.append(guest)
		await _until(
			func() -> bool:
				_host.poll()
				return guest.is_joined(),
			20.0
		)
	GameSession.start_host(_host, river)


## Panels are pressed away after a moment, as people do.
func _play(game: Game, seconds: float) -> void:
	var seen: VoyageSim.Phase = VoyageSim.Phase.LEG
	while _clock < seconds and not _failed:
		await get_tree().process_frame
		var phase: VoyageSim.Phase = game.voyage.phase
		if phase == VoyageSim.Phase.LEG:
			seen = phase
			continue
		if phase != seen:
			seen = phase
			print("EVENING %.1f PANEL %s" % [_clock, VoyageSim.Phase.keys()[phase]])
			await _wait(3.0)
			await _shot("panel")
		if phase == VoyageSim.Phase.ENDED:
			return
		for slot: int in game.voyage.player_count:
			game.voyage.set_ready(slot)
		game.publish()


func _tell(game: Game) -> void:
	for event: SimEvent in game.voyage.leg.events:
		var id: int = event.get_instance_id()
		if _told.has(id) or QUIET.has(event.type):
			continue
		_told[id] = true
		var type: String = SimEvent.Type.keys()[event.type]
		print("EVENING %.1f %s %d %.2f" % [_clock, type, event.who, event.value])
	var text: String = "%s | %s" % [game.hud.hint_id(), game.hud.get("_banner_text")]
	if text != _hint:
		_hint = text
		print("EVENING %.1f HINT %s" % [_clock, text])


## Every bus is recorded before its own volume, so the speakers can stay silent.
func _listen() -> void:
	var fresh: SettingsData = SettingsData.new()
	Settings.set_music_volume(fresh.music_volume)
	AudioServer.add_bus()
	AudioServer.set_bus_name(AudioServer.bus_count - 1, &"Cue")
	AudioServer.set_bus_send(AudioServer.bus_count - 1, &"SFX")
	# A bus can only send to one left of it.
	for bus: StringName in BUSES:
		var record: AudioEffectRecord = AudioEffectRecord.new()
		record.format = AudioStreamWAV.FORMAT_16_BITS
		AudioServer.add_bus_effect(AudioServer.get_bus_index(bus), record)
		_records[bus] = record
	AudioServer.set_bus_volume_db(0, -80.0)
	Audio.play_sfx(&"bite")
	_cue = Audio.call("_stream_of", &"bite")
	for bus: StringName in BUSES:
		_records[bus].set_recording_active(true)


## The own stroke on a bus of its own, to compare it with everything else.
func _part_the_cue() -> void:
	for child: Node in Audio.get_children():
		var player: AudioStreamPlayer = child as AudioStreamPlayer
		if player == null or player.bus == &"UI" or player.bus == &"Music":
			continue
		var wanted: StringName = &"Cue" if player.stream == _cue else &"SFX"
		if player.bus != wanted:
			player.bus = wanted


func _store() -> void:
	for bus: StringName in _records:
		_records[bus].set_recording_active(false)
		var wav: AudioStreamWAV = _records[bus].get_recording()
		if wav != null:
			wav.save_to_wav(ProjectSettings.globalize_path("%s/%s.wav" % [_out_dir, bus]))


func _finished() -> void:
	for guest: NetSession in _guests:
		guest.close()
	GameSession.leave()
