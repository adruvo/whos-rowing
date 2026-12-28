class_name TroubleSynth
extends RefCounted
## The voices of those who make trouble on the river. Nobody speaks a language: babble() sings
## syllables through a throat, so every one of them has a voice, a temper and a way to laugh. Made
## like RiverSynth, from a thread.

const RATE: int = RiverSynth.RATE
## The two resonances of a mouth that says ah, eh, ee, oh, oo.
const VOWELS: PackedVector2Array = [
	Vector2(740.0, 1180.0),
	Vector2(540.0, 1840.0),
	Vector2(300.0, 2300.0),
	Vector2(460.0, 840.0),
	Vector2(320.0, 720.0),
]
const AH: int = 0
const EH: int = 1
const EE: int = 2
const OH: int = 3
const OO: int = 4
## Pitches of the four notes the troll wants (semitones), and how he ends.
const SONG: PackedFloat32Array = [0.0, 4.0, 7.0, 12.0]


static func makers() -> Dictionary[StringName, Callable]:
	var list: Dictionary[StringName, Callable] = {}
	_add_beavers(list)
	_add_goose(list)
	_add_troll(list)
	_add_haddocks(list)
	_add_auntie(list)
	return list


## small and quick, always busy.
static func _add_beavers(list: Dictionary[StringName, Callable]) -> void:
	list[&"beaver_hop"] = babble.bind([[330.0, OO, 0.07], [470.0, AH, 0.12]], 1.55, 0.1, 0.3)
	list[&"beaver_yelp"] = babble.bind([[820.0, EE, 0.1], [600.0, AH, 0.42]], 1.7, 0.15, 0.4)
	list[&"beaver_cheer"] = babble.bind(
		[[430.0, EE, 0.1], [520.0, EE, 0.1], [650.0, AH, 0.3]], 1.6, 0.1, 0.4
	)
	list[&"slap"] = RiverSynth.thunk.bind(1.9, 0.16, 0.6)
	list[&"gnaw"] = WonderSynth.rattle.bind(0.13, 46.0, 1450.0, 0.26, 201)


static func _add_goose(list: Dictionary[StringName, Callable]) -> void:
	list[&"goose_honk"] = RiverSynth.honks.bind(2, 0.5)
	list[&"goose_what"] = RiverSynth.honks.bind(1, 0.4)
	list[&"goose_scream"] = RiverSynth.honks.bind(4, 0.52)
	list[&"goose_hiss"] = hiss.bind(0.5, 0.36)
	list[&"goose_land"] = RiverSynth.thunk.bind(0.8, 0.3, 0.5)
	list[&"goose_mutter"] = babble.bind(
		[[230.0, OH, 0.09], [215.0, EH, 0.08], [240.0, OH, 0.09], [200.0, OH, 0.14]],
		1.15,
		0.5,
		0.24
	)
	list[&"goose_happy"] = babble.bind(
		[[300.0, OO, 0.14], [400.0, OO, 0.12], [340.0, OO, 0.32]], 1.2, 0.3, 0.38
	)


## Deep, round, and full of feeling.
static func _add_troll(list: Dictionary[StringName, Callable]) -> void:
	var low: float = 98.0
	list[&"troll_hello"] = babble.bind(
		[[low * 1.2, OH, 0.18], [low * 1.5, OH, 0.34], [low, OH, 0.3]], 0.72, 0.2, 0.52
	)
	list[&"troll_tap"] = RiverSynth.thunk.bind(2.1, 0.09, 0.32)
	list[&"troll_no"] = babble.bind(
		[[low * 1.3, OH, 0.14], [low * 1.2, OH, 0.14], [low * 0.86, OH, 0.4]], 0.7, 0.6, 0.55
	)
	list[&"troll_glad"] = babble.bind(
		[[low, AH, 0.16], [low * 1.5, AH, 0.2], [low * 2.0, AH, 0.55]], 0.75, 0.15, 0.55
	)
	list[&"troll_mine"] = babble.bind(
		[[low, OO, 0.12], [low * 1.1, OH, 0.14], [low * 1.26, OH, 0.14], [low * 0.9, AH, 0.32]],
		0.72,
		0.25,
		0.52
	)
	for note: int in SONG.size():
		var pitch: float = low * 2.0 * pow(2.0, SONG[note] / 12.0)
		list[StringName("troll_note_%d" % note)] = babble.bind([[pitch, AH, 0.42]], 0.8, 0.05, 0.5)
	list[&"troll_chord"] = chord.bind(1.7, 0.5)
	list[&"rope_snap"] = twang.bind(165.0, 0.7, 0.62)


static func _add_haddocks(list: Dictionary[StringName, Callable]) -> void:
	list[&"whistle"] = WonderSynth.rattle.bind(0.55, 34.0, 2350.0, 0.3, 77)
	list[&"haddock_horn"] = toot.bind(0.62, 0.46)
	list[&"haddock_laugh"] = babble.bind(
		[
			[270.0, AH, 0.1],
			[0.0, AH, 0.04],
			[290.0, AH, 0.1],
			[0.0, AH, 0.04],
			[270.0, AH, 0.1],
			[0.0, AH, 0.04],
			[235.0, AH, 0.17]
		],
		1.0,
		0.45,
		0.46
	)
	list[&"haddock_howl"] = babble.bind(
		[[380.0, OH, 0.14], [470.0, OH, 0.2], [250.0, OH, 0.5]], 1.0, 0.35, 0.48
	)
	list[&"hook"] = twang.bind(620.0, 0.28, 0.42)
	list[&"net_twang"] = twang.bind(110.0, 0.55, 0.55)
	list[&"gill_giggle"] = babble.bind(
		[
			[520.0, EE, 0.07],
			[0.0, EE, 0.03],
			[560.0, EE, 0.07],
			[0.0, EE, 0.03],
			[540.0, EE, 0.07],
			[0.0, EE, 0.03],
			[620.0, EE, 0.12]
		],
		1.35,
		0.1,
		0.36
	)
	list[&"gill_huh"] = babble.bind([[330.0, AH, 0.12], [450.0, AH, 0.16]], 1.35, 0.1, 0.34)
	list[&"gill_aww"] = babble.bind([[460.0, AH, 0.2], [300.0, OH, 0.6]], 1.35, 0.12, 0.42)
	list[&"gill_thanks"] = babble.bind(
		[[390.0, AH, 0.12], [520.0, EE, 0.12], [460.0, OO, 0.28]], 1.35, 0.08, 0.42
	)


## Huge, polite, and from very far below.
static func _add_auntie(list: Dictionary[StringName, Callable]) -> void:
	list[&"auntie_hum"] = babble.bind(
		[[92.0, OO, 0.5], [116.0, OO, 0.3], [82.0, OO, 0.8]], 0.62, 0.12, 0.6
	)
	list[&"auntie_giggle"] = babble.bind(
		[[196.0, OO, 0.12], [0.0, OO, 0.04], [220.0, OO, 0.12], [0.0, OO, 0.04], [247.0, OO, 0.2]],
		0.72,
		0.15,
		0.5
	)
	list[&"auntie_laugh"] = babble.bind(
		[
			[196.0, OH, 0.15],
			[0.0, OH, 0.05],
			[247.0, OH, 0.15],
			[0.0, OH, 0.05],
			[220.0, OH, 0.15],
			[0.0, OH, 0.05],
			[165.0, OH, 0.4]
		],
		0.7,
		0.2,
		0.58
	)
	list[&"auntie_munch"] = WonderSynth.rattle.bind(1.2, 5.5, 520.0, 0.42, 202)
	list[&"auntie_burp"] = babble.bind([[74.0, OH, 0.24], [58.0, AH, 0.5]], 0.75, 1.0, 0.72)
	list[&"oar_snap"] = snap.bind(0.5, 0.72)


## Syllables as [pitch, vowel, seconds], pitch 0 for a pause. throat: 1 is a grown man, more is
## smaller. rough: 0 a clear voice, 1 gravel.
static func babble(syllables: Array, throat: float, rough: float, peak: float) -> AudioStreamWAV:
	var seconds: float = 0.0
	for syllable: Array in syllables:
		var length: float = syllable[2]
		seconds += length
	var out: PackedFloat32Array = _silence(seconds)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = roundi(throat * 100.0) + syllables.size()
	var at: int = 0
	var phase: float = 0.0
	var pitch: float = 0.0
	var mouth: Vector2 = VOWELS[AH]
	# Two resonances that move with the mouth.
	var low: Vector2 = Vector2.ZERO
	var high: Vector2 = Vector2.ZERO
	var grit: float = 0.0
	for syllable: Array in syllables:
		var goal: float = syllable[0]
		var vowel: int = syllable[1]
		var length: float = syllable[2]
		var frames: int = int(length * float(RATE))
		if pitch <= 0.0:
			pitch = goal * 0.92
		for frame: int in frames:
			if at >= out.size():
				break
			var part: float = float(frame) / float(frames)
			pitch = lerpf(pitch, goal, 0.0011) if goal > 0.0 else pitch
			mouth = mouth.lerp(VOWELS[vowel] * throat, 0.0016)
			grit += (rng.randf_range(-1.0, 1.0) - grit) * 0.03
			var trill: float = 1.0 + 0.012 * sin(TAU * 5.4 * float(at) / float(RATE)) + grit * rough
			phase = fposmod(phase + pitch * trill / float(RATE), 1.0)
			var reed: float = (1.0 - 2.0 * phase) * (1.0 - rough * 0.5 * float(phase > 0.6))
			var loud: float = minf(part * 11.0, 1.0) * minf((1.0 - part) * 5.0 + 0.32, 1.0)
			var air: float = reed * loud * 0.1 if goal > 0.0 else 0.0
			var first: float = air + 1.94 * cos(TAU * mouth.x / float(RATE)) * low.x - 0.941 * low.y
			low = Vector2(first, low.x)
			var second: float = (
				air + 1.92 * cos(TAU * mouth.y / float(RATE)) * high.x - 0.922 * high.y
			)
			high = Vector2(second, high.x)
			out[at] = first + second * 0.55
			at += 1
	return RiverSynth.pack(out, peak)


static func hiss(seconds: float, peak: float) -> AudioStreamWAV:
	var out: PackedFloat32Array = _silence(seconds)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 203
	var low: float = 0.0
	for frame: int in out.size():
		var part: float = float(frame) / float(out.size())
		var noise: float = rng.randf_range(-1.0, 1.0)
		low += (noise - low) * 0.42
		out[frame] = (noise - low) * minf(part * 18.0, 1.0) * pow(1.0 - part, 0.8)
	return RiverSynth.pack(out, peak)


## A string that was tight: bright at first, falling a little.
static func twang(pitch: float, seconds: float, peak: float) -> AudioStreamWAV:
	var out: PackedFloat32Array = _silence(seconds)
	var phase: float = 0.0
	for frame: int in out.size():
		var time: float = float(frame) / float(RATE)
		phase += TAU * pitch * (1.0 + 0.5 * exp(-time * 28.0)) / float(RATE)
		var value: float = 0.0
		for partial: int in range(1, 7):
			value += (
				sin(phase * float(partial)) / float(partial) * exp(-time * 3.2 * float(partial))
			)
		out[frame] = value * minf(time * 1500.0, 1.0) * (1.0 - time / seconds)
	return RiverSynth.pack(out, peak)


## A tin horn with a wobble in it, twice.
static func toot(seconds: float, peak: float) -> AudioStreamWAV:
	var out: PackedFloat32Array = _silence(seconds)
	var phase: float = 0.0
	for frame: int in out.size():
		var part: float = float(frame) / float(out.size())
		var is_second: bool = part > 0.36
		var local: float = (part - 0.36) / 0.64 if is_second else part / 0.32
		var pitch: float = 311.0 if is_second else 233.0
		phase += pitch * (1.0 + 0.02 * sin(TAU * 7.0 * part * seconds)) / float(RATE)
		var wave: float = 1.0 if fposmod(phase, 1.0) < 0.28 else -0.4
		var loud: float = minf(local * 14.0, 1.0) * clampf((1.0 - local) * 6.0, 0.0, 1.0)
		out[frame] = wave * loud
	return RiverSynth.pack(out, peak)


## All four of his notes at once, with tears in it.
static func chord(seconds: float, peak: float) -> AudioStreamWAV:
	var out: PackedFloat32Array = _silence(seconds)
	var phases: PackedFloat32Array = [0.0, 0.2, 0.4, 0.6]
	for frame: int in out.size():
		var time: float = float(frame) / float(RATE)
		var part: float = time / seconds
		var value: float = 0.0
		for voice: int in SONG.size():
			var pitch: float = 196.0 * pow(2.0, SONG[voice] / 12.0)
			pitch *= 1.0 + 0.01 * sin(TAU * 5.2 * time + float(voice))
			phases[voice] = fposmod(phases[voice] + pitch / float(RATE), 1.0)
			value += absf(phases[voice] * 4.0 - 2.0) - 1.0
		out[frame] = value * minf(time * 8.0, 1.0) * minf((1.0 - part) * 2.4, 1.0)
	return RiverSynth.pack(out, peak)


## Good wood that breaks.
static func snap(seconds: float, peak: float) -> AudioStreamWAV:
	var out: PackedFloat32Array = _silence(seconds)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 204
	var body: float = 0.0
	for frame: int in out.size():
		var time: float = float(frame) / float(RATE)
		var noise: float = rng.randf_range(-1.0, 1.0)
		body += (noise - body) * 0.35
		var value: float = noise * exp(-time * 90.0) * 1.4
		value += body * exp(-absf(time - 0.07) * 60.0) + body * exp(-absf(time - 0.13) * 45.0) * 0.7
		out[frame] = value + sin(TAU * 170.0 * time) * exp(-time * 16.0) * 0.7
	return RiverSynth.pack(out, peak)


static func _silence(seconds: float) -> PackedFloat32Array:
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(maxi(int(seconds * float(RATE)), 8))
	return out
