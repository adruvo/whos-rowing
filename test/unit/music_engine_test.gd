extends GdUnitTestSuite
## The music module in src/music: notation, voices, rendering, cache and player. Copied
## together with the module, so nothing here knows the game.

const RATE: int = MusicVoices.RATE

var _dir: String


func before() -> void:
	_dir = create_temp_dir("music")


func after_test() -> void:
	get_tree().paused = false


func _theme(id: StringName = &"tiny", loops: bool = true) -> MusicTheme:
	var theme: MusicTheme = MusicTheme.create(id, 48, MusicTheme.MAJOR)
	theme.tempo(120.0, 2.0)
	theme.steps_per_bar = 4
	theme.bar_count = 2
	theme.chords = [0, 4]
	theme.loops = loops
	theme.layer_fade = 0.5
	var low: MusicPart = MusicPart.of(&"bass", 0, 0.5, ["0 - 2 ."]).chordal()
	var tune: MusicPart = MusicPart.of(&"pluck", 1, 0.5, ["0! . 2 4?", "1+4 -*"])
	theme.layers = [MusicLayer.of(&"low", [low], false), MusicLayer.of(&"tune", [tune], true, 0.0)]
	return theme


func _player(themes: Array[MusicTheme], folder: String) -> MusicPlayer:
	var player: MusicPlayer = auto_free(MusicPlayer.new())
	player.cache.dir = _dir.path_join(folder)
	player.setup(themes)
	add_child(player)
	return player


func _wait_for(player: MusicPlayer, id: StringName) -> void:
	for frame: int in 2000:
		if player.is_ready_to_play(id):
			return
		await get_tree().create_timer(0.02).timeout


func _joined(streams: Array[AudioStreamWAV]) -> PackedByteArray:
	var bytes: PackedByteArray = PackedByteArray()
	for stream: AudioStreamWAV in streams:
		bytes.append_array(stream.data)
	return bytes


func test_bars_are_read_as_notes_rests_and_holds() -> void:
	var theme: MusicTheme = _theme()
	assert_array(theme.problems()).is_empty()
	var notes: Array[MusicNote] = theme.notes_of(theme.layers[1].parts[0])
	assert_int(notes.size()).is_equal(5)
	assert_int(notes[0].pitch).is_equal(60)
	assert_int(notes[1].pitch).is_equal(64)
	assert_float(notes[1].start).is_equal_approx(0.5, 0.0001)
	assert_float(notes[0].loud).is_greater(notes[2].loud)
	assert_float(notes[3].start).is_equal_approx(1.0, 0.0001)
	assert_float(notes[4].length).is_equal_approx(1.0, 0.0001)


func test_chord_tones_follow_the_chords() -> void:
	var theme: MusicTheme = _theme()
	var notes: Array[MusicNote] = theme.notes_of(theme.layers[0].parts[0])
	var pitches: Array[int] = []
	for note: MusicNote in notes:
		pitches.append(note.pitch)
	# C and G in the first bar, G and D in the second.
	assert_array(pitches).is_equal([48, 55, 55, 62])
	assert_int(theme.semitones(-1)).is_equal(-1)
	assert_int(theme.semitones(8)).is_equal(14)
	assert_bool(theme.is_in_scale(59)).is_true()
	assert_bool(theme.is_in_scale(61)).is_false()


func test_mistakes_in_the_notation_are_found() -> void:
	var theme: MusicTheme = _theme()
	theme.layers[0].parts[0].bars = ["0 1 2", "0 x . .", "0 . . . ."]
	theme.layers[1].parts[0].voice = &"kazoo"
	assert_int(theme.problems().size()).is_equal(4)


## Strings, mallets and pads sound the pitch that is written, within six cents.
func test_voices_are_in_tune() -> void:
	var voices: MusicVoices = MusicVoices.new()
	for voice: StringName in [&"pluck", &"kalimba", &"marimba", &"xylophone", &"bass"]:
		for pitch: int in [48, 60, 71, 79]:
			var note: MusicNote = MusicNote.of(0.0, 1.0, pitch, 1.0)
			var samples: PackedFloat32Array = voices.render(voice, note)
			var heard: float = MusicAnalysis.pitch_near(samples, 2500, note.frequency(), RATE)
			var off: float = MusicAnalysis.cents(note.frequency(), heard)
			(
				assert_float(absf(off))
				. override_failure_message("%s %d is %.1f cents off" % [voice, pitch, off])
				. is_less(6.0)
			)


func test_every_voice_sounds_and_ends_in_silence() -> void:
	var voices: MusicVoices = MusicVoices.new()
	var all: Array[StringName] = [&"pluck", &"banjo"]
	all.append_array(MusicVoices.MALLETS)
	all.append_array(MusicVoices.SUSTAINED)
	all.append_array(MusicVoices.PERCUSSION)
	for voice: StringName in all:
		assert_bool(MusicVoices.has_voice(voice)).is_true()
		var samples: PackedFloat32Array = voices.render(voice, MusicNote.of(0.0, 0.5, 60, 1.0))
		var top: float = MusicAnalysis.peak(samples)
		assert_float(top).override_failure_message("%s: %.2f" % [voice, top]).is_between(0.2, 1.6)
		assert_float(absf(samples[0])).is_less(0.05)
		assert_float(absf(samples[samples.size() - 1])).is_less(0.001)
	assert_bool(MusicVoices.has_voice(&"kazoo")).is_false()


## A stroke needs time to get loud, the wave has no jump that its tone does not explain, and it
## ends in silence. The plucked string failed all of it: it began with noise, and one wrong
## sample stood at the start of its second period.
func test_no_voice_begins_jumps_or_ends_with_a_click() -> void:
	var voices: MusicVoices = MusicVoices.new()
	var tones: Array[StringName] = [&"pluck", &"banjo", &"thump", &"tom"]
	tones.append_array(MusicVoices.MALLETS)
	tones.append_array(MusicVoices.SUSTAINED)
	# Wood, tick, shaker and brush are made of noise and only have to begin and end softly.
	for voice: StringName in tones + [&"wood", &"tick", &"shaker", &"brush"] as Array[StringName]:
		for pitch: int in [36, 45, 55, 62, 72]:
			var note: MusicNote = MusicNote.of(0.0, 0.8, pitch, 1.0)
			var wave: PackedFloat32Array = voices.render(voice, note)
			var top: float = MusicAnalysis.peak(wave)
			var name_of: String = "%s %d" % [voice, pitch]
			# A fifth of a millisecond after the start there is hardly anything yet.
			var early: float = MusicAnalysis.peak(wave.slice(0, 5)) / top
			assert_float(early).override_failure_message(name_of + " begins hard").is_less(0.08)
			var late: float = MusicAnalysis.peak(wave.slice(wave.size() - 24)) / top
			assert_float(late).override_failure_message(name_of + " is cut off").is_less(0.01)
			if not tones.has(voice):
				continue
			var step: float = MusicAnalysis.biggest_step(wave, 0, wave.size()) / top
			(
				assert_float(step)
				. override_failure_message("%s jumps by %.2f of its peak" % [name_of, step])
				. is_less(0.45)
			)


## The stem wraps around: what hangs over the end is heard at the start.
func test_loops_are_circles_and_stings_have_a_tail() -> void:
	var loop: Array[MusicStem] = MusicRenderer.new().render(_theme())
	assert_int(loop.size()).is_equal(2)
	assert_int(loop[0].frames()).is_equal(2 * RATE)
	assert_bool(loop[0].is_stereo()).is_false()
	assert_bool(loop[1].is_stereo()).is_true()
	for stem: MusicStem in loop:
		assert_float(MusicAnalysis.seam_roughness(stem.left)).is_less_equal(1.05)
		assert_float(absf(MusicAnalysis.offset(stem.left))).is_less(0.0005)
	var once: Array[MusicStem] = MusicRenderer.new().render(_theme(&"once", false))
	assert_int(once[0].frames()).is_greater(2 * RATE)
	assert_float(absf(once[1].left[once[1].frames() - 1])).is_less(0.002)
	assert_int(once[1].to_stream(false).loop_mode).is_equal(AudioStreamWAV.LOOP_DISABLED)


func test_rendering_is_deterministic_and_can_be_cancelled() -> void:
	var first: Array[MusicStem] = MusicRenderer.new().render(_theme())
	var single: MusicRenderer = MusicRenderer.new()
	single.workers = 1
	var second: Array[MusicStem] = single.render(_theme())
	for index: int in first.size():
		assert_bool(first[index].left == second[index].left).is_true()
		assert_bool(first[index].right == second[index].right).is_true()
	single.cancelled = true
	assert_array(single.render(_theme())).is_empty()


## What the engine plays across the loop point is the stem, then the stem again.
func test_the_engine_loops_without_a_gap() -> void:
	var stem: MusicStem = MusicRenderer.new().render(_theme())[1]
	var stream: AudioStreamWAV = stem.to_stream(true)
	assert_int(stream.format).is_equal(AudioStreamWAV.FORMAT_QOA)
	assert_int(stream.loop_end).is_equal(stem.frames() - 1)
	var playback: AudioStreamPlayback = stream.instantiate_playback()
	playback.start(0.0)
	var heard: PackedFloat32Array = PackedFloat32Array()
	var rate: float = AudioServer.get_mix_rate()
	while heard.size() < int(rate * 4.5):
		for frame: Vector2 in playback.mix_audio(1.0, 512):
			heard.append(frame.x)
	var loop: int = roundi(rate * 2.0)
	var first: float = MusicAnalysis.rms(heard.slice(1000, 9000))
	var again: float = MusicAnalysis.rms(heard.slice(loop + 1000, loop + 9000))
	assert_float(first).is_greater(0.001)
	assert_float(again).is_equal_approx(first, first * 0.05)
	var at_seam: float = MusicAnalysis.biggest_step(heard, loop - 60, 60)
	assert_float(at_seam).is_less(MusicAnalysis.biggest_step(heard, 1, loop) + 0.0001)


func test_cache_returns_the_same_sound_and_refuses_bad_files() -> void:
	var theme: MusicTheme = _theme()
	var cache: MusicCache = MusicCache.new(_dir.path_join("cache"))
	assert_array(cache.read(theme)).is_empty()
	var streams: Array[AudioStreamWAV] = MusicPlayer.render_streams(theme, MusicRenderer.new())
	assert_bool(cache.write(theme, streams, 2 * RATE)).is_true()
	var loaded: Array[AudioStreamWAV] = cache.read(theme)
	assert_bool(_joined(loaded) == _joined(streams)).is_true()
	assert_int(loaded[1].loop_end).is_equal(streams[1].loop_end)
	assert_bool(loaded[1].stereo).is_true()
	# Another composition under the same name.
	var changed: MusicTheme = _theme()
	changed.layers[1].parts[0].bars[0] = "0 . 2 3"
	assert_str(cache.key_of(changed)).is_not_equal(cache.key_of(theme))
	assert_array(cache.read(changed)).is_empty()
	# Cut off and damaged files.
	var bytes: PackedByteArray = FileAccess.get_file_as_bytes(cache.path_of(theme))
	for damaged: PackedByteArray in [bytes.slice(0, bytes.size() - 900), bytes.slice(0, 30)]:
		var file: FileAccess = FileAccess.open(cache.path_of(theme), FileAccess.WRITE)
		file.store_buffer(damaged)
		file.close()
		assert_array(cache.read(theme)).is_empty()
	bytes[bytes.size() - 100] ^= 0xFF
	var flipped: FileAccess = FileAccess.open(cache.path_of(theme), FileAccess.WRITE)
	flipped.store_buffer(bytes)
	flipped.close()
	assert_array(cache.read(theme)).is_empty()


func test_player_does_not_block_and_keeps_a_theme_that_is_asked_for_again() -> void:
	var player: MusicPlayer = _player([_theme(), _theme(&"other")], "player")
	var started: int = Time.get_ticks_msec()
	player.play(&"tiny")
	assert_int(Time.get_ticks_msec() - started).is_less(60)
	assert_bool(player.is_sounding()).is_false()
	player.set_level(&"tune", 0.7)
	await _wait_for(player, &"tiny")
	await get_tree().process_frame
	assert_bool(player.is_sounding()).is_true()
	assert_float(player.level(&"tune")).is_equal_approx(0.7, 0.001)
	var deck: MusicDeck = player._deck
	player.play(&"tiny")
	assert_object(player._deck).is_same(deck)
	await _wait_for(player, &"other")
	player.play(&"other")
	assert_object(player._deck).is_not_same(deck)
	# Going back while the old theme still fades takes the old one, at its old place.
	player.play(&"tiny")
	assert_object(player._deck).is_same(deck)
	player.play(&"no such theme")
	assert_str(String(player.current())).is_equal("tiny")
	player.stop(0.1)
	for step: int in 4:
		player.advance(0.1)
	assert_bool(player.is_sounding()).is_false()
	assert_str(String(player.current())).is_empty()
	# The second start finds the files.
	var second: MusicPlayer = _player([_theme(), _theme(&"other")], "player")
	second.play(&"tiny")
	await _wait_for(second, &"tiny")
	assert_bool(second.last_load["cached"]).is_true()


func test_layers_fade_and_stay_in_one_stream() -> void:
	var player: MusicPlayer = _player([_theme()], "player")
	player.play(&"tiny")
	await _wait_for(player, &"tiny")
	assert_float(player.level(&"tune")).is_equal(0.0)
	player.set_levels({&"tune": 1.0, &"low": 0.5, &"unknown": 1.0})
	player.advance(0.1)
	assert_float(player.level(&"tune")).is_between(0.1, 0.5)
	assert_float(player.level(&"tune", true)).is_equal(1.0)
	for step: int in 10:
		player.advance(0.1)
	assert_float(player.level(&"tune")).is_equal(1.0)
	var mix: AudioStreamSynchronized = player._deck.stream()
	assert_int(mix.stream_count).is_equal(2)
	assert_float(mix.get_sync_stream_volume(0)).is_equal_approx(linear_to_db(0.5), 0.01)


func test_ducking_pause_and_bus() -> void:
	var player: MusicPlayer = _player([_theme(), _theme(&"sting", false)], "player")
	player.play(&"tiny")
	await _wait_for(player, &"sting")
	player.sting(&"sting", 0.8)
	player.advance(0.1)
	assert_float(player.loudness()).is_equal_approx(0.2, 0.01)
	for step: int in 60:
		player.advance(0.1)
	assert_float(player.loudness()).is_equal_approx(1.0, 0.001)
	get_tree().paused = true
	player.advance(0.5)
	assert_float(player.loudness()).is_equal_approx(MusicPlayer.DIM_LEVEL, 0.001)
	assert_bool(player.is_sounding()).is_true()
	get_tree().paused = false
	player.advance(0.5)
	assert_float(player.loudness()).is_equal_approx(1.0, 0.001)
	for child: Node in player.get_children():
		var voice: AudioStreamPlayer = child as AudioStreamPlayer
		assert_str(String(voice.bus)).is_equal("Music")


func test_a_one_shot_waits_for_the_grid() -> void:
	var player: MusicPlayer = _player([_theme(), _theme(&"drum", false)], "player")
	player.play(&"tiny")
	await _wait_for(player, &"drum")
	player.hit(&"drum", 4)
	player.hit(&"drum", 4)
	assert_int(player._waiting.size()).is_equal(1)
	# A quarter of a bar of one second is the longest it can take.
	assert_float(player._waiting[0]).is_between(0.0, 0.25)
	player.advance(0.26)
	assert_int(player._waiting.size()).is_equal(0)
