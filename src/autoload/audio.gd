extends Node
## Plays sounds through pooled players on the SFX and UI buses; music is a MusicPlayer.
## Buttons get hover and click sounds automatically. No game rules here.

const SFX_PLAYERS: int = 12
const UI_PLAYERS: int = 4
const BED_SILENT_DB: float = -60.0
## Loud sounds that push the music down: how far (0..1) and for how many seconds.
const DUCKS: Dictionary[StringName, Vector2] = {
	&"splash_huge": Vector2(0.6, 0.7),
	&"scream": Vector2(0.5, 0.6),
	&"hooray": Vector2(0.4, 0.5),
	&"fanfare": Vector2(0.6, 0.8),
	&"sad": Vector2(0.6, 0.7),
	&"honk": Vector2(0.35, 0.3),
}

var music: MusicPlayer = MusicPlayer.new()

var _streams: Dictionary[StringName, AudioStream] = {}
var _sfx_players: Array[AudioStreamPlayer] = []
var _ui_players: Array[AudioStreamPlayer] = []
var _next_sfx: int = 0
var _next_ui: int = 0
var _ui_quiet_until_msec: int = 0
var _calm_bed: AudioStreamPlayer
var _wild_bed: AudioStreamPlayer


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ensure_bus(&"Music")
	_ensure_bus(&"SFX")
	_ensure_bus(&"UI")
	_ensure_bus(&"Voice")
	for index: int in SFX_PLAYERS:
		_sfx_players.append(_make_player(&"SFX"))
	for index: int in UI_PLAYERS:
		_ui_players.append(_make_player(&"UI"))
	music.name = "Music"
	add_child(music)
	# Without a sound device (servers, CI) nobody hears it, so nothing is rendered.
	if AudioServer.get_driver_name() != "Dummy":
		music.setup(MusicBook.themes())
	# Placeholder sounds generated in code. Register real streams over the same names.
	register(&"ui_hover", SfxSynth.hover())
	register(&"ui_click", SfxSynth.click())
	register(&"ui_confirm", SfxSynth.confirm())
	register(&"ui_back", SfxSynth.back())
	register(&"ui_error", SfxSynth.error())
	register(&"pickup", SfxSynth.pickup())
	var river: Dictionary[StringName, AudioStreamWAV] = RiverSynth.sounds()
	for sound: StringName in river:
		register(sound, river[sound])
	_calm_bed = _make_player(&"SFX")
	_wild_bed = _make_player(&"SFX")
	var game: Dictionary[StringName, AudioStream] = SfxSynth.game_sounds()
	for sound: StringName in game:
		register(sound, game[sound])
	get_tree().node_added.connect(_on_node_added)


func register(sound: StringName, stream: AudioStream) -> void:
	_streams[sound] = stream


func has_sound(sound: StringName) -> bool:
	return _streams.has(sound)


func play_sfx(sound: StringName, pitch_variation: float = 0.0) -> void:
	_next_sfx = _play(_sfx_players, _next_sfx, sound, pitch_variation)
	if DUCKS.has(sound):
		music.duck(DUCKS[sound].x, DUCKS[sound].y)


## Plays a sound at a fixed pitch, so voices can be told apart.
func play_pitched(sound: StringName, pitch: float) -> void:
	var player: AudioStreamPlayer = _sfx_players[_next_sfx]
	_next_sfx = _play(_sfx_players, _next_sfx, sound, 0.0)
	player.pitch_scale = pitch


func play_ui(sound: StringName) -> void:
	if Time.get_ticks_msec() < _ui_quiet_until_msec:
		return
	_next_ui = _play(_ui_players, _next_ui, sound, 0.0)


## Silences UI sounds briefly, used when a screen moves focus by itself.
func quiet_ui(seconds: float = 0.15) -> void:
	_ui_quiet_until_msec = Time.get_ticks_msec() + int(seconds * 1000.0)


## The drum of an oar stroke, on the next line of the music's grid. side 0 left, 1 right.
func stroke(side: int) -> void:
	music.hit(MusicBook.STROKES[clampi(side, 0, 1)], MusicBook.STROKE_GRID)


## The sound of the river under everything else. wild 0 is calm water, 1 a waterfall.
## Call every frame; the beds start on the first call.
## Makes one missing river bed (a few dozen milliseconds each), so a scene can spread the
## work over frames before the first set_river. True when both are there.
func prepare_river() -> bool:
	if _calm_bed.stream == null:
		_calm_bed.stream = RiverSynth.river_bed(0.0)
		return false
	if _wild_bed.stream == null:
		_wild_bed.stream = RiverSynth.river_bed(1.0)
	return true


func set_river(wild: float, delta: float) -> void:
	while not prepare_river():
		pass
	for bed: AudioStreamPlayer in [_calm_bed, _wild_bed]:
		if not bed.playing:
			bed.volume_db = BED_SILENT_DB
			bed.play()
	var part: float = clampf(wild, 0.0, 1.0)
	var pace: float = minf(delta * 2.5, 1.0)
	_set_bed(_calm_bed, lerpf(0.34, 0.16, part), pace)
	_set_bed(_wild_bed, part * part * 0.62, pace)


func stop_river() -> void:
	_calm_bed.stop()
	_wild_bed.stop()


## Loudness of the calm and the wild river bed, 0..1.
func river_levels() -> Vector2:
	if not _calm_bed.playing:
		return Vector2.ZERO
	return Vector2(db_to_linear(_calm_bed.volume_db), db_to_linear(_wild_bed.volume_db))


static func _set_bed(bed: AudioStreamPlayer, level: float, pace: float) -> void:
	var now: float = db_to_linear(bed.volume_db)
	bed.volume_db = maxf(linear_to_db(lerpf(now, level, pace)), BED_SILENT_DB)


func _play(
	players: Array[AudioStreamPlayer], next: int, sound: StringName, pitch_variation: float
) -> int:
	if not _streams.has(sound):
		push_warning("Unknown sound: %s" % sound)
		return next
	var player: AudioStreamPlayer = players[next]
	player.stream = _streams[sound]
	player.pitch_scale = 1.0 + randf_range(-pitch_variation, pitch_variation)
	player.play()
	return (next + 1) % players.size()


func _make_player(bus: StringName) -> AudioStreamPlayer:
	var player: AudioStreamPlayer = AudioStreamPlayer.new()
	player.bus = bus
	add_child(player)
	return player


func _ensure_bus(bus: StringName) -> void:
	if AudioServer.get_bus_index(bus) >= 0:
		return
	AudioServer.add_bus()
	var index: int = AudioServer.bus_count - 1
	AudioServer.set_bus_name(index, bus)
	AudioServer.set_bus_send(index, &"Master")


func _on_node_added(node: Node) -> void:
	if node is BaseButton:
		var button: BaseButton = node
		# A button that moves to another parent enters the tree again.
		if button.pressed.is_connected(play_ui.bind(&"ui_click")):
			return
		button.focus_entered.connect(play_ui.bind(&"ui_hover"))
		button.mouse_entered.connect(play_ui.bind(&"ui_hover"))
		button.pressed.connect(play_ui.bind(&"ui_click"))
