extends GdUnitTestSuite
## The tunes of the six rivers, measured one after the other: all of them at once would need a
## gigabyte. Nobody has listened to them, a test cannot either.

const RATE: int = MusicVoices.RATE
## Tones in a row that make a tune somebody knows.
const KNOWN_TONES: int = 7
## Beginnings everybody knows, in half tones from the root. If seven tones in a row of ours walk the
## same way, in any key, it is not ours.
const KNOWN: Array[String] = [
	"0 0 0 2 4 4 2 4 5 7",
	"12 12 12 7 7 7 4 4 4 0 0 0",
	"7 7 7 7 7 7 7 0 3 7 5 5 5 5 5 5 5 -2 2 5",
	"7 12 12 12 12 15 19 19 19 20 17 17 24",
	"0 3 5 7 9 7 5 2 -2 0 2 3 0 0 -1 0 2 -1 -5",
	"0 0 7 7 7 2 3 2 0 7 10 12 10 7 9 5 7",
	"7 9 7 4 0 4 7 9 7 4 7",
	"-5 4 2 0 2 0 -3 -5 -8",
	"0 2 4 7 7 9 7 4 0 2 4 4 2 0 2",
	"7 9 10 9 7 5 4 5 7 0 0 0",
	"0 0 4 7 7 19 19 16 16",
	"0 0 7 7 9 9 7 5 5 4 4 2 2 0",
	"0 2 4 0 0 2 4 0 4 5 7 4 5 7 7 9 7 5 4 0",
	"4 4 4 4 4 4 4 7 0 2 4 5 5 5 5 5 4 4",
	"7 2 3 5 3 2 0 0 3 7 5 3 2 3 5 7 3 0 0",
	"0 2 3 5 7 3 7 6 2 6 5 1 5",
	"-5 -2 0 0 0 2 3 3 3 5 2 2 0 -2 0",
	"4 4 5 7 7 5 4 2 0 0 2 4 4 2 2",
	"7 4 4 5 2 2 0 2 4 5 7 7 7",
	"0 4 7 9 10 9 7 4",
	"12 11 7 4 9 7 2 5 4 0",
	"0 3 12 0 3 12 14 15 14 15 14 10 7",
	"7 7 9 7 12 11 7 7 9 7 14 12",
	"0 0 0 -5 -3 -3 -5 4 4 2 2 0",
	"4 2 0 2 4 4 4 2 2 2 4 7 7",
	"0 4 7 12 7 4 0 5 9 12 9 5",
]


func _rivers() -> Array[MusicTheme]:
	return MusicBook.themes().filter(func(theme: MusicTheme) -> bool: return theme.on_demand)


## half: 0 and 1 for the bars of the first and the second half, -1 for all.
func _melody(theme: MusicTheme, half: int = -1) -> PackedInt32Array:
	var part: MusicPart = theme.layers[theme.layer_index(&"tune")].parts[0]
	var tones: PackedInt32Array = PackedInt32Array()
	for note: MusicNote in theme.notes_of(part):
		if half < 0 or half == (1 if note.start >= theme.seconds() * 0.5 - 0.01 else 0):
			tones.append(note.pitch)
	return tones


static func _ways(tones: PackedInt32Array, count: int) -> Dictionary[String, bool]:
	var found: Dictionary[String, bool] = {}
	for first: int in tones.size() - count + 1:
		var way: String = ""
		for index: int in range(first + 1, first + count):
			way += "%d " % (tones[index] - tones[index - 1])
		found[way] = true
	return found


func test_every_river_has_a_tune_of_its_own() -> void:
	assert_int(MusicBook.RIVERS.size()).is_equal(RiverDefs.IDS.size())
	var rivers: Array[MusicTheme] = _rivers()
	assert_int(rivers.size()).is_equal(RiverDefs.IDS.size())
	for index: int in rivers.size():
		var theme: MusicTheme = rivers[index]
		assert_str(String(theme.id)).is_equal(String(MusicBook.river(index)))
		assert_array(theme.problems()).is_empty()
		assert_float(theme.bar_seconds).is_equal_approx(32.0 / 30.0, 0.0001)
		# A stroke waits for the next line of the music, at most 90 ms.
		var line: float = theme.step_seconds() / float(MusicBook.LINES_PER_STEP)
		assert_float(line).is_less(0.09)
		assert_int(theme.layers.size()).is_equal(RiverTune.LAYERS.size())
		for layer: StringName in RiverTune.LAYERS:
			assert_int(theme.layer_index(layer)).is_greater_equal(0)
		for layer: MusicLayer in theme.layers:
			for part: MusicPart in layer.parts:
				if MusicVoices.is_percussion(part.voice):
					continue
				for note: MusicNote in theme.notes_of(part):
					assert_bool(theme.is_in_scale(note.pitch)).is_true()
					assert_int(note.pitch).is_between(24, 100)


func test_the_book_has_them_in_the_order_of_the_rivers() -> void:
	var made: Array[MusicTheme] = [
		TuneMellow.make(&"0"),
		TuneMurmur.make(&"1"),
		TuneGravel.make(&"2"),
		TuneThunder.make(&"3"),
		TuneFloes.make(&"4"),
		TuneWhirls.make(&"5"),
	]
	var rivers: Array[MusicTheme] = _rivers()
	for index: int in made.size():
		assert_int(rivers[index].root).is_equal(made[index].root)
		assert_int(rivers[index].steps_per_bar).is_equal(made[index].steps_per_bar)
		assert_array(Array(_melody(rivers[index]))).is_equal(Array(_melody(made[index])))


func test_the_small_sounds_of_the_game_fit_every_key() -> void:
	for theme: MusicTheme in _rivers():
		for pitch: int in [60, 64, 67]:
			assert_bool(theme.is_in_scale(pitch)).is_true()


## Same melody or same chords in the second half: that would be a loop of 40 seconds.
func test_the_second_half_is_another_one() -> void:
	for theme: MusicTheme in _rivers():
		var first: Dictionary[String, bool] = _ways(_melody(theme, 0), 6)
		var second: Dictionary[String, bool] = _ways(_melody(theme, 1), 6)
		var same: int = 0
		for way: String in second:
			same += 1 if first.has(way) else 0
		var share: float = float(same) / float(second.size())
		assert_float(share).override_failure_message("%s %.2f" % [theme.id, share]).is_less(0.15)
		assert_float(theme.seconds()).is_between(80.0, 110.0)


func test_no_two_rivers_are_alike() -> void:
	var rivers: Array[MusicTheme] = _rivers()
	for index: int in rivers.size():
		var mine: Dictionary[String, bool] = _ways(_melody(rivers[index]), 6)
		for other: int in range(index + 1, rivers.size()):
			var same: int = 0
			for way: String in _ways(_melody(rivers[other]), 6):
				same += 1 if mine.has(way) else 0
			var share: float = float(same) / float(mine.size())
			var names: String = "%s %s %.2f" % [rivers[index].id, rivers[other].id, share]
			assert_float(share).override_failure_message(names).is_less(0.06)
			var twins: bool = (
				rivers[index].root == rivers[other].root
				and rivers[index].steps_per_bar == rivers[other].steps_per_bar
			)
			assert_bool(twins).is_false()


func test_no_tune_walks_like_one_that_everybody_knows() -> void:
	for theme: MusicTheme in _rivers():
		var ours: Dictionary[String, bool] = _ways(_melody(theme), KNOWN_TONES)
		for line: String in KNOWN:
			var tones: PackedInt32Array = PackedInt32Array()
			for tone: String in line.split(" "):
				tones.append(tone.to_int())
			for way: String in _ways(tones, KNOWN_TONES):
				var hit: String = "%s walks like %s" % [theme.id, line]
				assert_bool(ours.has(way)).override_failure_message(hit).is_false()


func test_the_sound_of_crooked() -> void:
	_check_river(0)


func test_the_sound_of_lantern() -> void:
	_check_river(1)


func test_the_sound_of_postbag() -> void:
	_check_river(2)


func test_the_sound_of_downhill() -> void:
	_check_river(3)


func test_the_sound_of_icebell() -> void:
	_check_river(4)


func test_the_sound_of_corkscrew() -> void:
	_check_river(5)


func _check_river(index: int) -> void:
	var theme: MusicTheme = _rivers()[index]
	var stems: Array[MusicStem] = MusicRenderer.new().render(theme)
	var left: float = 0.0
	var right: float = 0.0
	for number: int in stems.size():
		var stem: MusicStem = stems[number]
		var title: String = "%s/%s" % [theme.id, stem.id]
		left += MusicAnalysis.peak(stem.left)
		right += MusicAnalysis.peak(stem.right if stem.is_stereo() else stem.left)
		assert_float(absf(MusicAnalysis.offset(stem.left))).is_less(0.0002)
		var seam: float = MusicAnalysis.seam_roughness(stem.left)
		assert_float(seam).override_failure_message(title + " seam").is_less(1.1)
		var is_bright: bool = theme.layers[number].parts.any(
			func(part: MusicPart) -> bool: return part.voice == &"xylophone"
		)
		for side: PackedFloat32Array in [stem.left, stem.right]:
			var step: float = MusicAnalysis.biggest_step(side, 0, side.size())
			assert_float(step).override_failure_message("%s %.3f" % [title, step]).is_less(
				0.155 if is_bright else 0.08
			)
		var part_level: float = linear_to_db(MusicAnalysis.rms(stem.left))
		(
			assert_float(part_level)
			. override_failure_message("%s %.1f" % [title, part_level])
			. is_between(-46.0, -19.0)
		)
	assert_float(maxf(left, right)).is_less_equal(MusicRenderer.CEILING + 0.001)
	_check_the_mix(theme, stems)


## The mixes that are really heard: every leg in rhythm, the wildest water, dock and yard.
func _check_the_mix(theme: MusicTheme, stems: Array[MusicStem]) -> void:
	var river: float = 0.0
	for leg: int in RiverDefs.LEGS_PER_RIVER:
		var levels: Dictionary[StringName, float] = RiverMood.levels(
			RiverMood.Place.RIVER, leg, 1.0, 1.0 if leg == 3 else 0.0
		)
		var mix: PackedFloat32Array = MusicAnalysis.mix(stems, false, levels)
		var loud: float = linear_to_db(MusicAnalysis.rms(mix))
		river += loud / float(RiverDefs.LEGS_PER_RIVER)
		var title: String = "%s leg %d %.1f dB" % [theme.id, leg, loud]
		assert_float(loud).override_failure_message(title).is_between(-28.0, -19.0)
		assert_float(MusicAnalysis.loudest_moment(mix, RATE)).is_less(0.2)
		assert_float(MusicAnalysis.longest_quiet(mix, 0.0005, RATE)).is_less(1.0)
		_check_the_strokes(title, mix)
	var asleep: PackedFloat32Array = MusicAnalysis.mix(
		stems, false, RiverMood.levels(RiverMood.Place.PANEL, 0, 0.0, 0.0)
	)
	var soft: float = linear_to_db(MusicAnalysis.rms(asleep))
	var note: String = "%s asleep %.1f, river %.1f" % [theme.id, soft, river]
	assert_float(soft).override_failure_message(note).is_between(river - 14.0, river - 4.0)
	assert_float(MusicAnalysis.longest_quiet(asleep, 0.0005, RATE)).is_less(1.0)


## The own stroke is a knock of wood and a slap of water. In every 50 ms of the music it stands
## above what the band plays, and the band never hides the drum either.
func _check_the_strokes(title: String, mix: PackedFloat32Array) -> void:
	# As the game plays it (Audio.own_stroke), the music at its full level.
	var bite: AudioStreamWAV = RiverSynth.makers()[&"bite"].call()
	var cue: float = MusicAnalysis.rms(_samples(bite).slice(0, bite.mix_rate / 20))
	var window: int = RATE / 20
	var most: float = 0.0
	for start: int in range(0, mix.size() - window, window):
		most = maxf(most, MusicAnalysis.rms(mix.slice(start, start + window)))
	var over: float = linear_to_db(cue / most) + Audio.STROKE_DB
	var text: String = "%s: the stroke is only %.1f dB over the band" % [title, over]
	assert_float(over).override_failure_message(text).is_greater(3.0)


func _samples(stream: AudioStreamWAV) -> PackedFloat32Array:
	var samples: PackedFloat32Array = PackedFloat32Array()
	for at: int in range(0, stream.data.size() - 1, 2):
		samples.append(float(stream.data.decode_s16(at)) / 32768.0)
	return samples
