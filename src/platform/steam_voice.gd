class_name SteamVoice
extends PlatformVoice
## Steam's voice: ISteamUser records and compresses, the game sends the pieces itself. The
## singleton is reached through call() only (see SteamBackend).

## Steam.VoiceResult.VOICE_RESULT_OK
const RESULT_OK: int = 0
const READ_BYTES: int = 1024
const DECODE_BYTES: int = 20480

var _steam: Object
var _recording: bool = false
var _rate: int = 0


func _init(steam_singleton: Object) -> void:
	_steam = steam_singleton


func is_available() -> bool:
	return _steam != null and _steam.has_method("startVoiceRecording")


func start() -> void:
	if not is_available() or _recording:
		return
	_recording = true
	_steam.call("startVoiceRecording")


func stop() -> void:
	if not _recording:
		return
	_recording = false
	_steam.call("stopVoiceRecording")


func is_recording() -> bool:
	return _recording


func read() -> PackedByteArray:
	if not is_available():
		return PackedByteArray()
	var answer: Variant = _steam.call("getVoice", READ_BYTES)
	return _bytes(answer, "buffer")


func sample_rate() -> int:
	if _rate == 0 and is_available():
		var rate: int = _steam.call("getVoiceOptimalSampleRate")
		_rate = clampi(rate, 11025, 48000)
	return maxi(_rate, 11025)


func decode(data: PackedByteArray) -> PackedFloat32Array:
	var samples: PackedFloat32Array = PackedFloat32Array()
	if not is_available() or data.is_empty():
		return samples
	var answer: Variant = _steam.call("decompressVoice", data, sample_rate(), DECODE_BYTES)
	var pcm: PackedByteArray = _bytes(answer, "uncompressed")
	samples.resize(pcm.size() / 2)
	for index: int in samples.size():
		samples[index] = float(pcm.decode_s16(index * 2)) / 32768.0
	return samples


## The first "size" bytes of a field in one of Steam's answers, empty when it failed.
static func _bytes(answer: Variant, field: String) -> PackedByteArray:
	if not answer is Dictionary:
		return PackedByteArray()
	var result: Dictionary = answer
	if result.get("result", -1) != RESULT_OK:
		return PackedByteArray()
	var raw: Variant = result.get(field)
	var size: int = result.get("size", 0)
	if raw is PackedByteArray:
		var bytes: PackedByteArray = raw
		return bytes.slice(0, size)
	if raw is Array:
		var list: Array = raw
		return PackedByteArray(list.slice(0, size))
	return PackedByteArray()
