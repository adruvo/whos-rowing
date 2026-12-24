class_name MusicCache
extends RefCounted
## Rendered themes on disk, one file per theme. A file is used only when its key matches:
## the key changes with the composition and with VERSION. Everything that does not look
## right is ignored and rendered again.

## Raise this when a voice, the reverb or the mix changes.
const VERSION: int = 2
const MAGIC: int = 0x4d555331
const MAX_LAYERS: int = 32

var dir: String = "user://music"


func _init(new_dir: String = "user://music") -> void:
	dir = new_dir


func key_of(theme: MusicTheme) -> String:
	return ("%d %d\n%s" % [VERSION, MusicVoices.RATE, theme.describe()]).md5_text()


func path_of(theme: MusicTheme) -> String:
	return dir.path_join(String(theme.id) + ".music")


## The stems of a theme in the order of its layers, empty when there is no valid file.
func read(theme: MusicTheme) -> Array[AudioStreamWAV]:
	var streams: Array[AudioStreamWAV] = []
	var file: FileAccess = FileAccess.open(path_of(theme), FileAccess.READ)
	if file == null or file.get_length() < 44 or file.get_32() != MAGIC:
		return streams
	if file.get_buffer(32).get_string_from_ascii() != key_of(theme):
		return streams
	var count: int = file.get_32()
	if count != theme.layers.size() or count > MAX_LAYERS:
		return streams
	for index: int in count:
		var stream: AudioStreamWAV = AudioStreamWAV.new()
		stream.format = AudioStreamWAV.FORMAT_QOA
		stream.mix_rate = MusicVoices.RATE
		stream.stereo = file.get_8() == 1
		var frames: int = file.get_32()
		var size: int = file.get_32()
		var digest: int = file.get_32()
		if size <= 0 or size > file.get_length() - file.get_position():
			return []
		var data: PackedByteArray = file.get_buffer(size)
		if _digest(data) != digest:
			return []
		stream.data = data
		if theme.loops:
			stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
			stream.loop_end = frames - 1
		streams.append(stream)
	return streams


## Writes next to the old file and then replaces it, so a crash never leaves half a file.
func write(theme: MusicTheme, streams: Array[AudioStreamWAV], frames: int) -> bool:
	if DirAccess.make_dir_recursive_absolute(dir) != OK:
		return false
	var path: String = path_of(theme)
	var file: FileAccess = FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if file == null:
		return false
	file.store_32(MAGIC)
	file.store_buffer(key_of(theme).to_ascii_buffer())
	file.store_32(streams.size())
	for stream: AudioStreamWAV in streams:
		var data: PackedByteArray = stream.data
		file.store_8(1 if stream.stereo else 0)
		file.store_32(frames)
		file.store_32(data.size())
		file.store_32(_digest(data))
		file.store_buffer(data)
	var good: bool = file.get_error() == OK
	file.close()
	return good and DirAccess.rename_absolute(path + ".tmp", path) == OK


func _digest(data: PackedByteArray) -> int:
	return hash(data) & 0xFFFFFFFF
