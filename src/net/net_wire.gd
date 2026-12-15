class_name NetWire
extends RefCounted
## The packets of NetSession that are more than one value: how they are written and read.
## Everything that comes in is checked, a broken packet gives an empty result.

## First byte of every packet. New ones go to the end.
enum Message { HELLO = 1, ROSTER, VOYAGE, SNAPSHOT, INPUT, COMMAND, BYE, PING, PONG, CALL, VOICE }

## Both sides must have the same number. Raise it with every change of a packet, of the
## SnapshotCodec or of the simulation that guests predict.
const PROTOCOL: int = 6
## "WR". Typed packed arrays in constants are unreliable, so two numbers.
const MAGIC_A: int = 87
const MAGIC_B: int = 82
## Every input packet repeats the last inputs, so one lost packet loses nothing.
const INPUT_REPEATS: int = 3
## Reasons a host may give for saying goodbye, as translation keys. Others are not shown.
const BYE_REASONS: PackedStringArray = [
	"NET_HOST_LEFT",
	"NET_KICKED",
	"NET_VERSION",
	"NET_FULL",
	"NET_NOT_ACCEPTING",
	"NET_NOT_INVITED",
]
const MAX_HELLO: int = 512


## Packets that may get lost without harm, because the next one says the same or more.
static func is_loose(type: int) -> bool:
	return (
		type == Message.SNAPSHOT
		or type == Message.INPUT
		or type == Message.PING
		or type == Message.PONG
		or type == Message.VOICE
	)


static func hello(id: String, player_name: String, hat: int, version: String) -> PackedByteArray:
	var body: PackedByteArray = PackedByteArray([MAGIC_A, MAGIC_B, PROTOCOL & 0xFF, PROTOCOL >> 8])
	body.append_array(var_to_bytes({"id": id, "name": player_name, "hat": hat, "version": version}))
	return body


## {"protocol", "id", "name", "hat", "version"}, or {} for anything that is no hello. With
## another protocol only that number is there.
static func read_hello(body: PackedByteArray) -> Dictionary:
	if body.size() < 4 or body.size() > MAX_HELLO:
		return {}
	if body[0] != MAGIC_A or body[1] != MAGIC_B:
		return {}
	var protocol: int = body.decode_u16(2)
	if protocol != PROTOCOL:
		return {"protocol": protocol}
	if body.size() < 8:
		return {}
	var raw: Variant = bytes_to_var(body.slice(4))
	if not raw is Dictionary:
		return {}
	var data: Dictionary = raw
	var raw_hat: Variant = data.get("hat", 0)
	var hat: int = raw_hat if raw_hat is int else 0
	return {
		"protocol": protocol,
		"id": str(data.get("id", "")).left(64),
		"name": str(data.get("name", "")),
		"hat": hat,
		"version": str(data.get("version", "")).left(16),
	}


## detail: the version of the host, for NET_VERSION.
static func bye(reason: String, detail: String = "") -> PackedByteArray:
	return ("%s|%s" % [reason, detail]).to_utf8_buffer()


static func read_bye(body: PackedByteArray) -> PackedStringArray:
	var parts: PackedStringArray = body.slice(0, 80).get_string_from_utf8().split("|")
	var reason: String = parts[0] if BYE_REASONS.has(parts[0]) else "NET_LOST"
	return PackedStringArray([reason, parts[1].left(16) if parts.size() > 1 else ""])


static func inputs(newest: int, encoded: Array[PackedByteArray]) -> PackedByteArray:
	var body: PackedByteArray = PackedByteArray()
	body.resize(4)
	body.encode_u32(0, newest)
	for old: PackedByteArray in encoded:
		body.append_array(old)
	return body


## The clock of the sender and the measured round trips of all slots.
static func ping(clock: int, pings: PackedInt32Array) -> PackedByteArray:
	var body: PackedByteArray = PackedByteArray()
	body.resize(4 + pings.size() * 2)
	body.encode_u32(0, clock & 0xFFFFFFFF)
	for slot: int in pings.size():
		body.encode_u16(4 + slot * 2, clampi(pings[slot], 0, 65535))
	return body


static func read_pings(body: PackedByteArray) -> PackedInt32Array:
	var pings: PackedInt32Array = PackedInt32Array()
	for slot: int in mini((body.size() - 4) / 2, CrewRoster.MAX_SEATS):
		pings.append(body.decode_u16(4 + slot * 2))
	return pings


## A quick call. point is where it points to in the world, INF for nowhere.
static func call_out(slot: int, call: int, point: Vector2) -> PackedByteArray:
	var body: PackedByteArray = PackedByteArray([slot, call])
	if point.is_finite():
		body.resize(10)
		body.encode_float(2, point.x)
		body.encode_float(6, point.y)
	return body


## {"slot", "call", "point"}, or {} when it is broken.
static func read_call(body: PackedByteArray) -> Dictionary:
	if body.size() < 2 or not CallDefs.is_valid(body[1]):
		return {}
	var point: Vector2 = Vector2.INF
	if body.size() >= 10:
		point = Vector2(body.decode_float(2), body.decode_float(6))
		if not point.is_finite():
			return {}
	return {"slot": body[0], "call": body[1], "point": point}
