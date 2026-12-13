class_name PlatformVoice
extends RefCounted
## Microphone and voice codec of the platform. This base class is the "no voice here"
## answer. Nothing is recorded before start(), and what read() returns is only meant to be
## sent on at once: the game never stores it.


func is_available() -> bool:
	return false


## Opens the microphone.
func start() -> void:
	pass


## Closes the microphone.
func stop() -> void:
	pass


func is_recording() -> bool:
	return false


## Compressed voice recorded since the last call, empty for none. Keep calling for a
## moment after stop(): the platform hands out the rest late.
func read() -> PackedByteArray:
	return PackedByteArray()


func sample_rate() -> int:
	return 24000


## Turns what another player's read() gave into mono samples (-1..1).
func decode(_data: PackedByteArray) -> PackedFloat32Array:
	return PackedFloat32Array()
