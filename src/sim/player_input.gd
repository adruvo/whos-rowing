class_name PlayerInput
extends RefCounted
## What one player asks for on one tick. Buttons that act once (interact, grab, honk) are
## press counters, so a press is never lost when a packet is dropped or repeated.

const SIZE: int = 7

## How deep the blade is pushed for a forward stroke, 0 = not rowing.
var row: float = 0.0
## The same for a back stroke.
var back: float = 0.0
## Walk or swim direction on screen: x right, y down (up means downstream).
var move: Vector2 = Vector2.ZERO
var interact: int = 0
var grab: int = 0
var honk: int = 0


func copy_from(other: PlayerInput) -> void:
	row = other.row
	back = other.back
	move = other.move
	interact = other.interact
	grab = other.grab
	honk = other.honk


func press_interact() -> void:
	interact = (interact + 1) & 0xFF


func press_grab() -> void:
	grab = (grab + 1) & 0xFF


func press_honk() -> void:
	honk = (honk + 1) & 0xFF


func encode() -> PackedByteArray:
	var bytes: PackedByteArray = PackedByteArray()
	bytes.resize(SIZE)
	bytes[0] = clampi(roundi(row * 255.0), 0, 255)
	bytes[1] = clampi(roundi(back * 255.0), 0, 255)
	bytes[2] = clampi(roundi(move.x * 127.0), -127, 127) + 128
	bytes[3] = clampi(roundi(move.y * 127.0), -127, 127) + 128
	bytes[4] = interact & 0xFF
	bytes[5] = grab & 0xFF
	bytes[6] = honk & 0xFF
	return bytes


## Reads SIZE bytes starting at offset. Short data gives a neutral input.
static func decode(bytes: PackedByteArray, offset: int = 0) -> PlayerInput:
	var input: PlayerInput = PlayerInput.new()
	if bytes.size() < offset + SIZE:
		return input
	input.row = float(bytes[offset]) / 255.0
	input.back = float(bytes[offset + 1]) / 255.0
	input.move = Vector2(
		float(bytes[offset + 2] - 128) / 127.0, float(bytes[offset + 3] - 128) / 127.0
	)
	input.interact = bytes[offset + 4]
	input.grab = bytes[offset + 5]
	input.honk = bytes[offset + 6]
	return input
