extends GdUnitTestSuite
## The short compositions of this game (menu, strokes, stings), measured: nobody can listen to them
## in a test. The tunes of the rivers are in river_tunes_test.gd.

const RATE: int = MusicVoices.RATE

var _stems: Dictionary[StringName, Array] = {}


func before() -> void:
	for theme: MusicTheme in _short():
		_stems[theme.id] = MusicRenderer.new().render(theme)


func _short() -> Array[MusicTheme]:
	return MusicBook.themes().filter(func(theme: MusicTheme) -> bool: return not theme.on_demand)


func _stems_of(theme: MusicTheme) -> Array[MusicStem]:
	var found: Array[MusicStem] = []
	found.assign(_stems[theme.id])
	return found


func test_the_notation_is_right_and_every_note_is_in_the_scale() -> void:
	for theme: MusicTheme in _short():
		assert_array(theme.problems()).is_empty()
		for layer: MusicLayer in theme.layers:
			for part: MusicPart in layer.parts:
				if MusicVoices.is_percussion(part.voice):
					continue
				for note: MusicNote in theme.notes_of(part):
					assert_bool(theme.is_in_scale(note.pitch)).is_true()
					assert_int(note.pitch).is_between(24, 100)


## Every combination of levels stays below full scale, not only the full mix.
func test_no_clipping_at_any_mix_of_layers() -> void:
	for theme: MusicTheme in _short():
		var left: float = 0.0
		var right: float = 0.0
		for stem: MusicStem in _stems_of(theme):
			left += MusicAnalysis.peak(stem.left)
			right += MusicAnalysis.peak(stem.right if stem.is_stereo() else stem.left)
		assert_float(maxf(left, right)).is_less_equal(MusicRenderer.CEILING + 0.001)


func test_loudness_is_sane_next_to_the_sounds() -> void:
	for theme: MusicTheme in _short():
		var mix: PackedFloat32Array = MusicAnalysis.mix(_stems_of(theme))
		var level: float = linear_to_db(MusicAnalysis.rms(mix))
		# Short stings and drum hits are mostly tail.
		var lowest: float = -31.0 if theme.loops else -36.0
		assert_float(level).override_failure_message("%s %.1f" % [theme.id, level]).is_between(
			lowest, -19.0
		)
		# The loudest half second stays under the peak of a normal sound effect (-6 dB).
		assert_float(MusicAnalysis.loudest_moment(mix, RATE)).is_less(0.2)
		if not theme.loops:
			continue
		for stem: MusicStem in _stems_of(theme):
			var part: float = linear_to_db(MusicAnalysis.rms(stem.left))
			(
				assert_float(part)
				. override_failure_message("%s/%s %.1f dB" % [theme.id, stem.id, part])
				. is_between(-46.0, -19.0)
			)


func test_no_offset_no_holes_and_no_click_at_the_loop_point() -> void:
	for theme: MusicTheme in _short():
		if not theme.loops:
			continue
		for stem: MusicStem in _stems_of(theme):
			assert_float(absf(MusicAnalysis.offset(stem.left))).is_less(0.0002)
			(
				assert_float(MusicAnalysis.seam_roughness(stem.left))
				. override_failure_message("%s/%s clicks" % [theme.id, stem.id])
				. is_less(1.1)
			)
		var mix: PackedFloat32Array = MusicAnalysis.mix(_stems_of(theme))
		assert_float(MusicAnalysis.longest_quiet(mix, 0.0005, RATE)).is_less(1.0)


## No two neighbouring samples lie far apart, in no layer of no theme: that would be a click.
## A xylophone has an overtone near 3 kHz, a smooth wave of ten samples: it takes bigger steps all
## the time it sounds. The noisy strings of 0.15.0 took 0.16 in the menu and 0.24 on the river.
func test_no_single_step_is_heard_as_a_click() -> void:
	for theme: MusicTheme in _short():
		var stems: Array[MusicStem] = _stems_of(theme)
		for index: int in stems.size():
			var stem: MusicStem = stems[index]
			var is_bright: bool = theme.layers[index].parts.any(
				func(part: MusicPart) -> bool: return part.voice == &"xylophone"
			)
			var most: float = 0.155 if is_bright else 0.08
			for side: PackedFloat32Array in [stem.left, stem.right]:
				var step: float = MusicAnalysis.biggest_step(side, 0, side.size())
				(
					assert_float(step)
					. override_failure_message("%s/%s steps %.3f" % [theme.id, stem.id, step])
					. is_less(most)
				)


## The energy of the spectrum sits on the notes of the scale.
func test_the_sound_is_in_the_scale_too() -> void:
	for theme: MusicTheme in _short():
		# Stings are too short and full of drums for this.
		if not theme.loops:
			continue
		var inside: float = 0.0
		var outside: float = 0.0
		var low: PackedFloat32Array = MusicAnalysis.thinned(_stems_of(theme)[0].left)
		for part: int in 24:
			var at: int = int(float(low.size() - MusicAnalysis.FFT_SIZE) * float(part) / 24.0)
			var bins: PackedFloat32Array = MusicAnalysis.spectrum(low, at)
			# From 150 Hz on, where a half tone is wider than two bins, to 470 Hz: above that
			# most peaks are overtones, and those are not in the scale.
			for bin: int in range(38, 120):
				if bins[bin] < bins[bin - 1] or bins[bin] < bins[bin + 1] or bins[bin] < 0.4:
					continue
				var bend: float = bins[bin - 1] - 2.0 * bins[bin] + bins[bin + 1]
				var exact: float = float(bin) + 0.5 * (bins[bin - 1] - bins[bin + 1]) / bend
				var hertz: float = exact * float(RATE) * 0.25 / float(MusicAnalysis.FFT_SIZE)
				var pitch: int = roundi(69.0 + 12.0 * log(hertz / 440.0) / log(2.0))
				if theme.is_in_scale(pitch):
					inside += bins[bin]
				else:
					outside += bins[bin]
		var share: float = outside / maxf(inside + outside, 0.001)
		assert_float(inside).is_greater(0.0)
		assert_float(share).override_failure_message("%s %.2f" % [theme.id, share]).is_less(0.2)
