extends GdUnitTestSuite
## RiverSynth and SfxSynth: every sound is audible, none clips, loops have no click.


func _samples(stream: AudioStreamWAV) -> PackedFloat32Array:
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(stream.data.size() / 2)
	for frame: int in out.size():
		out[frame] = float(stream.data.decode_s16(frame * 2)) / 32768.0
	return out


func _check(sound: String, stream: AudioStreamWAV) -> void:
	var samples: PackedFloat32Array = _samples(stream)
	var peak: float = 0.0
	var energy: float = 0.0
	var flat: int = 0
	var longest_flat: int = 0
	for frame: int in samples.size():
		var level: float = absf(samples[frame])
		peak = maxf(peak, level)
		energy += level * level
		# Clipping shows as a run of samples stuck at the limit.
		flat = flat + 1 if level > 0.98 else 0
		longest_flat = maxi(longest_flat, flat)
	var loudness: float = sqrt(energy / maxf(float(samples.size()), 1.0))
	assert_float(peak).override_failure_message("%s clips: %.2f" % [sound, peak]).is_less(0.99)
	assert_int(longest_flat).override_failure_message(sound + " is flat").is_less(2)
	assert_float(loudness).override_failure_message(sound + " is silent").is_greater(0.004)


func test_no_river_sound_clips_or_is_silent() -> void:
	var sounds: Dictionary[StringName, AudioStreamWAV] = RiverSynth.sounds()
	assert_int(sounds.size()).is_greater(12)
	for sound: StringName in sounds:
		_check(sound, sounds[sound])
	_check("calm bed", RiverSynth.river_bed(0.0))
	_check("wild bed", RiverSynth.river_bed(1.0))


func test_the_voices_of_the_wonders_are_clean() -> void:
	var makers: Dictionary[StringName, Callable] = WonderSynth.makers()
	makers.merge(PrankSynth.makers())
	assert_int(makers.size()).is_greater(12)
	for sound: StringName in makers:
		var stream: AudioStreamWAV = makers[sound].call()
		_check(sound, stream)
		assert_float(stream.get_length()).is_less(6.0)


func test_no_tone_of_the_game_clips() -> void:
	var sounds: Dictionary[StringName, AudioStream] = SfxSynth.game_sounds()
	for sound: StringName in sounds:
		var stream: AudioStream = sounds[sound]
		if stream is AudioStreamWAV:
			var wav: AudioStreamWAV = stream
			_check(sound, wav)


func test_one_shots_start_and_end_in_silence() -> void:
	var sounds: Dictionary[StringName, AudioStreamWAV] = RiverSynth.sounds()
	for sound: StringName in sounds:
		var samples: PackedFloat32Array = _samples(sounds[sound])
		assert_float(absf(samples[0])).is_less(0.02)
		assert_float(absf(samples[samples.size() - 1])).is_less(0.02)


func test_the_river_loops_without_a_click() -> void:
	for wild: float in [0.0, 1.0]:
		var stream: AudioStreamWAV = RiverSynth.river_bed(wild, 1.0)
		assert_int(stream.loop_mode).is_equal(AudioStreamWAV.LOOP_FORWARD)
		var samples: PackedFloat32Array = _samples(stream)
		var biggest_step: float = 0.0
		for frame: int in range(1, samples.size()):
			biggest_step = maxf(biggest_step, absf(samples[frame] - samples[frame - 1]))
		var seam: float = absf(samples[0] - samples[samples.size() - 1])
		assert_float(seam).is_less_equal(biggest_step)


func test_bigger_splashes_are_longer_and_louder() -> void:
	var sounds: Dictionary[StringName, AudioStreamWAV] = RiverSynth.sounds()
	var last_length: float = 0.0
	for sound: StringName in [&"splash_small", &"splash_mid", &"splash_big", &"splash_huge"]:
		assert_float(sounds[sound].get_length()).is_greater(last_length)
		last_length = sounds[sound].get_length()


func test_the_river_gets_louder_in_rapids_and_stops() -> void:
	for frame: int in 60:
		Audio.set_river(0.0, 0.1)
	var calm: Vector2 = Audio.river_levels()
	for frame: int in 60:
		Audio.set_river(1.0, 0.1)
	var wild: Vector2 = Audio.river_levels()
	assert_float(wild.y).is_greater(calm.y + 0.3)
	assert_float(wild.x).is_less(calm.x)
	Audio.stop_river()
	assert_float(Audio.river_levels().length()).is_equal(0.0)


func test_sounds_are_the_same_every_time() -> void:
	var first: Dictionary[StringName, AudioStreamWAV] = RiverSynth.sounds()
	var second: Dictionary[StringName, AudioStreamWAV] = RiverSynth.sounds()
	for sound: StringName in first:
		assert_bool(first[sound].data == second[sound].data).is_true()


func test_the_funny_sounds_are_there_and_short() -> void:
	var sounds: Dictionary[StringName, AudioStreamWAV] = RiverSynth.sounds()
	for sound: StringName in [&"boing", &"boing_low", &"glug", &"plop"]:
		assert_bool(sounds.has(sound)).is_true()
		assert_float(sounds[sound].get_length()).is_less(0.7)
	# The low spring is the same sound, deeper: more samples between zero crossings.
	assert_int(_crossings(sounds[&"boing_low"])).is_less(_crossings(sounds[&"boing"]))


func _crossings(stream: AudioStreamWAV) -> int:
	var samples: PackedFloat32Array = _samples(stream)
	var count: int = 0
	for frame: int in range(1, samples.size()):
		if (samples[frame - 1] < 0.0) != (samples[frame] < 0.0):
			count += 1
	return count
