class_name MusicStem
extends RefCounted
## The rendered sound of one layer: float samples, right is empty when the stem is mono.

var id: StringName = &"layer"
var left: PackedFloat32Array = PackedFloat32Array()
var right: PackedFloat32Array = PackedFloat32Array()


func frames() -> int:
	return left.size()


func is_stereo() -> bool:
	return not right.is_empty()


## A stream for the engine, compressed with QOA (a fifth of the memory of 16 bit samples).
func to_stream(loops: bool, compress: bool = true) -> AudioStreamWAV:
	var wav: PackedByteArray = _wav_bytes()
	var stream: AudioStreamWAV = AudioStreamWAV.load_from_buffer(
		wav, {"compress/mode": 2 if compress else 0, "edit/loop_mode": 1}
	)
	if loops:
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_begin = 0
		stream.loop_end = frames() - 1
	return stream


## A WAV file in memory with 32 bit float samples. The engine converts it in native code,
## which is many times faster than writing 16 bit samples one by one here.
func _wav_bytes() -> PackedByteArray:
	var channels: int = 2 if is_stereo() else 1
	var samples: PackedFloat32Array = left
	if is_stereo():
		samples = PackedFloat32Array()
		samples.resize(left.size() * 2)
		for frame: int in left.size():
			samples[frame * 2] = left[frame]
			samples[frame * 2 + 1] = right[frame]
	var body: PackedByteArray = samples.to_byte_array()
	var head: StreamPeerBuffer = StreamPeerBuffer.new()
	head.put_data("RIFF".to_ascii_buffer())
	head.put_u32(36 + body.size())
	head.put_data("WAVEfmt ".to_ascii_buffer())
	head.put_u32(16)
	head.put_u16(3)
	head.put_u16(channels)
	head.put_u32(MusicVoices.RATE)
	head.put_u32(MusicVoices.RATE * channels * 4)
	head.put_u16(channels * 4)
	head.put_u16(32)
	head.put_data("data".to_ascii_buffer())
	head.put_u32(body.size())
	var bytes: PackedByteArray = head.data_array
	bytes.append_array(body)
	return bytes
