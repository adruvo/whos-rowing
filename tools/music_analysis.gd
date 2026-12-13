class_name MusicAnalysis
extends RefCounted
## Numbers and pictures of rendered music, for tests and tools/music_export.gd. Nobody who
## writes the music here can listen to it, so faults have to show up in these.

const FFT_SIZE: int = 2048
const PICTURE_WIDTH: int = 1400
const WAVE_HEIGHT: int = 160
const SPECTRUM_HEIGHT: int = 420
const LOWEST_HZ: float = 40.0
const HIGHEST_HZ: float = 15000.0


static func peak(samples: PackedFloat32Array) -> float:
	var top: float = 0.0
	for value: float in samples:
		top = maxf(top, absf(value))
	return top


static func rms(samples: PackedFloat32Array) -> float:
	var power: float = 0.0
	for value: float in samples:
		power += value * value
	return sqrt(power / float(maxi(samples.size(), 1)))


static func offset(samples: PackedFloat32Array) -> float:
	var sum: float = 0.0
	for value: float in samples:
		sum += value
	return sum / float(maxi(samples.size(), 1))


## Biggest jump between two neighbours from frame first on.
static func biggest_step(samples: PackedFloat32Array, first: int, count: int) -> float:
	var top: float = 0.0
	for frame: int in range(maxi(first, 1), mini(first + count, samples.size())):
		top = maxf(top, absf(samples[frame] - samples[frame - 1]))
	return top


## How far the first sample is from where the end of the loop was going, compared with the
## biggest bend of that kind anywhere near. Above 1 the seam is the roughest place.
static func seam_roughness(samples: PackedFloat32Array) -> float:
	var size: int = samples.size()
	var usual: float = 0.0001
	for frame: int in range(size - 3000, size - 1):
		usual = maxf(usual, _bend(samples, frame))
	for frame: int in range(2, 3000):
		usual = maxf(usual, _bend(samples, frame))
	return maxf(_bend(samples, size - 1), _bend(samples, 0)) / usual


static func _bend(samples: PackedFloat32Array, frame: int) -> float:
	var size: int = samples.size()
	var before: float = samples[posmod(frame - 1, size)]
	return absf(before - 2.0 * samples[frame] + samples[(frame + 1) % size])


## Longest time in seconds in which the sound stays below a level.
static func longest_quiet(samples: PackedFloat32Array, level: float, rate: int) -> float:
	var window: int = int(0.05 * float(rate))
	var longest: int = 0
	var run: int = 0
	for start: int in range(0, samples.size() - window, window):
		run = run + 1 if rms(samples.slice(start, start + window)) < level else 0
		longest = maxi(longest, run)
	return float(longest) * 0.05


## Loudest half second, RMS.
static func loudest_moment(samples: PackedFloat32Array, rate: int) -> float:
	@warning_ignore("integer_division")
	var window: int = rate / 2
	var top: float = 0.0
	@warning_ignore("integer_division")
	for start: int in range(0, maxi(samples.size() - window, 1), window / 2):
		top = maxf(top, rms(samples.slice(start, start + window)))
	return top


## Magnitudes of FFT_SIZE samples from a place on, 0 to half of the rate.
static func spectrum(samples: PackedFloat32Array, start: int) -> PackedFloat32Array:
	var real: PackedFloat32Array = PackedFloat32Array()
	var imaginary: PackedFloat32Array = PackedFloat32Array()
	real.resize(FFT_SIZE)
	imaginary.resize(FFT_SIZE)
	var bits: int = roundi(log(float(FFT_SIZE)) / log(2.0))
	for index: int in FFT_SIZE:
		var mirrored: int = 0
		for bit: int in bits:
			mirrored |= ((index >> bit) & 1) << (bits - 1 - bit)
		if start + index < samples.size():
			var window: float = 0.5 - 0.5 * cos(TAU * float(index) / float(FFT_SIZE))
			real[mirrored] = samples[start + index] * window
	var half: int = 1
	while half < FFT_SIZE:
		for twist: int in half:
			var turn: float = -PI * float(twist) / float(half)
			var turn_real: float = cos(turn)
			var turn_imaginary: float = sin(turn)
			for at: int in range(twist, FFT_SIZE, half * 2):
				var other: int = at + half
				var part_real: float = real[other] * turn_real - imaginary[other] * turn_imaginary
				var part_imaginary: float = (
					real[other] * turn_imaginary + imaginary[other] * turn_real
				)
				real[other] = real[at] - part_real
				imaginary[other] = imaginary[at] - part_imaginary
				real[at] += part_real
				imaginary[at] += part_imaginary
		half *= 2
	var result: PackedFloat32Array = PackedFloat32Array()
	@warning_ignore("integer_division")
	result.resize(FFT_SIZE / 2)
	for index: int in result.size():
		result[index] = sqrt(real[index] * real[index] + imaginary[index] * imaginary[index])
	return result


## Every fourth sample, for a closer look at low tones.
static func thinned(samples: PackedFloat32Array) -> PackedFloat32Array:
	var result: PackedFloat32Array = PackedFloat32Array()
	@warning_ignore("integer_division")
	result.resize(samples.size() / 4)
	for index: int in result.size():
		var at: int = index * 4
		result[index] = 0.25 * (samples[at] + samples[at + 1] + samples[at + 2] + samples[at + 3])
	return result


## Pitch of a steady tone near a guess, in Hz: the place where the wave repeats best.
static func pitch_near(samples: PackedFloat32Array, start: int, guess: float, rate: int) -> float:
	var period: float = float(rate) / guess
	var reach: int = 3000
	var best: float = INF
	var best_lag: int = int(period)
	var gaps: Dictionary[int, float] = {}
	# Many periods at once: the same error in frames is a smaller error in pitch.
	var turns: int = maxi(int(400.0 / period), 1)
	var from: int = int(period * (float(turns) - 0.4))
	var to: int = int(period * (float(turns) + 0.4)) + 1
	for lag: int in range(from, to + 1):
		var gap: float = 0.0
		for frame: int in range(start, start + reach):
			var apart: float = samples[frame] - samples[frame + lag]
			gap += apart * apart
		gaps[lag] = gap
		if gap < best:
			best = gap
			best_lag = lag
	var exact: float = float(best_lag)
	if gaps.has(best_lag - 1) and gaps.has(best_lag + 1):
		var left: float = gaps[best_lag - 1]
		var right: float = gaps[best_lag + 1]
		exact += 0.5 * (left - right) / maxf(left - 2.0 * best + right, 0.0000001)
	return float(rate) * float(turns) / exact


static func cents(from: float, to: float) -> float:
	return 1200.0 * log(to / from) / log(2.0)


## Waveform above, spectrogram below (logarithmic, 40 Hz to 15 kHz, 80 dB).
static func picture(samples: PackedFloat32Array, rate: int) -> Image:
	var image: Image = Image.create_empty(
		PICTURE_WIDTH, WAVE_HEIGHT + SPECTRUM_HEIGHT, false, Image.FORMAT_RGB8
	)
	image.fill(Color("10131a"))
	var per_column: float = float(samples.size()) / float(PICTURE_WIDTH)
	for column: int in PICTURE_WIDTH:
		var start: int = int(float(column) * per_column)
		var low: float = 0.0
		var high: float = 0.0
		for frame: int in range(start, mini(start + int(per_column) + 1, samples.size())):
			low = minf(low, samples[frame])
			high = maxf(high, samples[frame])
		var middle: float = float(WAVE_HEIGHT) * 0.5
		for row: int in range(int(middle - high * middle), int(middle - low * middle) + 1):
			image.set_pixel(column, clampi(row, 0, WAVE_HEIGHT - 1), Color("7fd1c7"))
		var bins: PackedFloat32Array = spectrum(samples, start)
		for row: int in SPECTRUM_HEIGHT:
			var part: float = 1.0 - float(row) / float(SPECTRUM_HEIGHT)
			var hertz: float = LOWEST_HZ * pow(HIGHEST_HZ / LOWEST_HZ, part)
			var bin: float = hertz * float(FFT_SIZE) / float(rate)
			var at: int = clampi(int(bin), 0, bins.size() - 2)
			var value: float = lerpf(bins[at], bins[at + 1], clampf(bin - float(at), 0.0, 1.0))
			var decibel: float = linear_to_db(maxf(value * 4.0 / float(FFT_SIZE), 0.00001))
			var heat: float = clampf((decibel + 90.0) / 70.0, 0.0, 1.0)
			image.set_pixel(column, WAVE_HEIGHT + row, _heat(heat))
	return image


static func _heat(value: float) -> Color:
	if value < 0.5:
		return Color("10131a").lerp(Color("8a2f7c"), value * 2.0)
	return Color("8a2f7c").lerp(Color("ffe08a"), value * 2.0 - 1.0)


## The stems mixed with the given levels (1.0 for a layer that is not listed), one side.
static func mix(
	stems: Array[MusicStem], right: bool = false, levels: Dictionary[StringName, float] = {}
) -> PackedFloat32Array:
	var sum: PackedFloat32Array = PackedFloat32Array()
	for stem: MusicStem in stems:
		var level: float = levels.get(stem.id, 1.0)
		var samples: PackedFloat32Array = stem.right if right and stem.is_stereo() else stem.left
		if sum.is_empty():
			sum.resize(samples.size())
		for frame: int in samples.size():
			sum[frame] += samples[frame] * level
	return sum
