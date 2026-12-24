extends SceneTree
## Renders every theme of MusicBook into out/music so people can listen to it, and measures it:
##   <theme>.wav         all layers, one loop
##   <theme>_tour.wav    two loops, the layers come in one after the other as in the game
##   <theme>.png         waveform and spectrogram of the full mix
## Run: tools\music_export.cmd [theme]

const OUT_DIR: String = "res://out/music"


func _init() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	var only: PackedStringArray = OS.get_cmdline_user_args()
	var memory: int = 0
	var time: int = 0
	for theme: MusicTheme in MusicBook.themes():
		if not only.is_empty() and not only.has(String(theme.id)):
			continue
		for problem: String in theme.problems():
			printerr(problem)
		var started: int = Time.get_ticks_msec()
		var stems: Array[MusicStem] = MusicRenderer.new().render(theme)
		var spent: int = Time.get_ticks_msec() - started
		var bytes: int = 0
		for stem: MusicStem in stems:
			bytes += stem.to_stream(theme.loops).data.size()
		spent = Time.get_ticks_msec() - started
		memory += bytes
		time += spent
		_report(theme, stems, spent, bytes)
		if theme.on_demand:
			_voyage(theme, stems)
			continue
		_export(theme, stems)
	print("TOTAL render %d ms, memory %.1f MB" % [time, float(memory) / 1048576.0])
	quit()


func _report(theme: MusicTheme, stems: Array[MusicStem], spent: int, bytes: int) -> void:
	print(
		(
			"%s: %.1f s, %d layers, rendered in %d ms, %.2f MB"
			% [theme.id, theme.seconds(), stems.size(), spent, float(bytes) / 1048576.0]
		)
	)
	_measure("all", MusicAnalysis.mix(stems), theme.loops)
	if stems.size() > 1:
		for stem: MusicStem in stems:
			_measure(String(stem.id), stem.left, theme.loops)


func _measure(title: String, samples: PackedFloat32Array, loops: bool) -> void:
	var rate: int = MusicVoices.RATE
	print(
		(
			"  %-9s rms %6.1f dB  loudest %6.1f dB  peak %5.1f dB  step %.3f  dc %.5f  quiet %.2f s%s"
			% [
				title,
				linear_to_db(MusicAnalysis.rms(samples)),
				linear_to_db(MusicAnalysis.loudest_moment(samples, rate)),
				linear_to_db(MusicAnalysis.peak(samples)),
				MusicAnalysis.biggest_step(samples, 0, samples.size()),
				MusicAnalysis.offset(samples),
				MusicAnalysis.longest_quiet(samples, 0.0005, rate),
				"  seam %.2f" % MusicAnalysis.seam_roughness(samples) if loops else "",
			]
		)
	)


func _export(theme: MusicTheme, stems: Array[MusicStem]) -> void:
	var path: String = OUT_DIR.path_join(String(theme.id))
	var full: MusicStem = MusicStem.new()
	full.left = MusicAnalysis.mix(stems)
	full.right = MusicAnalysis.mix(stems, true)
	full.to_stream(false, false).save_to_wav(path + ".wav")
	MusicAnalysis.picture(full.left, MusicVoices.RATE).save_png(path + ".png")
	if stems.size() < 3:
		return
	var tour: MusicStem = MusicStem.new()
	tour.left = _tour(stems, false)
	tour.right = _tour(stems, true)
	tour.to_stream(false, false).save_to_wav(path + "_tour.wav")


## A river as a crew hears it: the dock, four legs of half a loop, a panel after each of them.
func _voyage(theme: MusicTheme, stems: Array[MusicStem]) -> void:
	var half: int = stems[0].frames() / 2
	var bar: int = half * 2 / theme.bar_count
	var plan: Array[Dictionary] = [RiverMood.levels(RiverMood.Place.DOCK, 0, 0.0, 0.0)]
	var lengths: PackedInt32Array = [bar * 8]
	for leg: int in RiverMood.FIRST.size():
		for part: int in 4:
			var sync: float = [0.2, 0.6, 1.0, 0.7][part]
			var wild: float = 1.0 if part == 3 and leg > 0 else 0.0
			plan.append(RiverMood.levels(RiverMood.Place.RIVER, leg, sync, wild))
			lengths.append(half / 4)
		plan.append(RiverMood.levels(RiverMood.Place.PANEL, leg, 0.0, 0.0))
		lengths.append(bar * 8)
	var both: MusicStem = MusicStem.new()
	both.left = _played(theme, stems, plan, lengths, false)
	both.right = _played(theme, stems, plan, lengths, true)
	var path: String = OUT_DIR.path_join(String(theme.id))
	both.to_stream(false, false).save_to_wav(path + ".wav")
	MusicAnalysis.picture(both.left, MusicVoices.RATE).save_png(path + ".png")
	_measure("as heard", both.left, false)


func _played(
	theme: MusicTheme,
	stems: Array[MusicStem],
	plan: Array[Dictionary],
	lengths: PackedInt32Array,
	right: bool
) -> PackedFloat32Array:
	var total: int = 0
	for length: int in lengths:
		total += length
	var sum: PackedFloat32Array = PackedFloat32Array()
	sum.resize(total)
	var step: float = 1.0 / (theme.layer_fade * float(MusicVoices.RATE))
	for stem: MusicStem in stems:
		var samples: PackedFloat32Array = stem.right if right and stem.is_stereo() else stem.left
		var level: float = plan[0][stem.id]
		var at: int = 0
		for index: int in plan.size():
			var target: float = plan[index][stem.id]
			for frame: int in range(at, at + lengths[index]):
				level = move_toward(level, target, step)
				sum[frame] += samples[frame % samples.size()] * level
			at += lengths[index]
	return sum


## Two loops: layer n starts to fade in after n parts of the first one and a half loops.
func _tour(stems: Array[MusicStem], right: bool) -> PackedFloat32Array:
	var size: int = stems[0].frames()
	var sum: PackedFloat32Array = PackedFloat32Array()
	sum.resize(size * 2)
	for index: int in stems.size():
		var stem: MusicStem = stems[index]
		var samples: PackedFloat32Array = stem.right if right and stem.is_stereo() else stem.left
		var enters: int = int(float(size) * 1.5 * float(index) / float(stems.size()))
		var fade: float = 3.0 * float(MusicVoices.RATE)
		for frame: int in range(enters, sum.size()):
			var level: float = minf(float(frame - enters) / fade, 1.0) if index > 0 else 1.0
			sum[frame] += samples[frame % size] * level
	return sum
