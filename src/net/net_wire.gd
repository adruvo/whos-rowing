class_name NetWire
extends RefCounted
## The packets of NetSession that are more than one value: how they are written and read.
## Everything that comes in is checked, a broken packet gives an empty result.

## First byte of every packet. New ones go to the end.
enum Message {
	HELLO = 1,
	ROSTER,
	VOYAGE,
	SNAPSHOT,
	INPUT,
	COMMAND,
	BYE,
	PING,
	PONG,
	CALL,
	VOICE,
	PLAN,
	STILL,
	WILL,
	LETTER
}

## Both sides must have the same number. Raise it with every change of a packet, of the
## SnapshotCodec or of the simulation that guests predict.
const PROTOCOL: int = 21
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
## In place of a stage in the plan of the captain: the open river, and one less the one of the week.
const OPEN_WATER: int = 254
const MAX_HELLO: int = 512


## Packets that may get lost without harm, because the next one says the same or more. The
## last snapshot of a leg has no next one: it travels as STILL, which always arrives.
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


## The inputs of an input packet, oldest first; the newest has the number in the first four
## bytes. Empty for a packet that is too short.
static func read_inputs(body: PackedByteArray) -> Array[PlayerInput]:
	var inputs: Array[PlayerInput] = []
	if body.size() < 4 + PlayerInput.SIZE:
		return inputs
	for index: int in mini((body.size() - 4) / PlayerInput.SIZE, INPUT_REPEATS):
		inputs.append(PlayerInput.decode(body, 4 + index * PlayerInput.SIZE))
	return inputs


## Puts one packet (type byte, then body) on the peer, reliable unless is_loose. Returns the
## bytes sent, 0 when there is no connection or the peer refused.
static func put(peer: MultiplayerPeer, target: int, type: Message, body: PackedByteArray) -> int:
	if peer == null or peer.get_connection_status() != MultiplayerPeer.CONNECTION_CONNECTED:
		return 0
	var packet: PackedByteArray = PackedByteArray([type])
	packet.append_array(body)
	peer.set_target_peer(target)
	peer.transfer_mode = (
		MultiplayerPeer.TRANSFER_MODE_UNRELIABLE
		if is_loose(type)
		else MultiplayerPeer.TRANSFER_MODE_RELIABLE
	)
	return packet.size() if peer.put_packet(packet) == OK else 0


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


## The voyage the captain picked on the crew screen, for the guests to read before it starts.
## {"river", "boat", "level", "day" (-1 = not the daily river), "leg" (-1 = a new voyage, else
## the saved leg it goes on from), "kits"}.
static func plan(
	river: int,
	boat: int,
	level: int,
	day: int,
	leg: int,
	kits: PackedStringArray = PackedStringArray(),
	stage: int = StageDefs.NONE
) -> PackedByteArray:
	var body: PackedByteArray = PackedByteArray()
	body.resize(12)
	body.encode_u8(0, clampi(river, 0, 255))
	body.encode_u8(1, clampi(boat, 0, 255))
	body.encode_u8(2, clampi(level, 0, 255))
	body.encode_s32(3, day)
	body.encode_s16(7, clampi(leg, -1, 255))
	body.encode_u8(9, 3)
	body.encode_u8(11, stage if StageDefs.is_stage(stage) else 255)
	if StageDefs.is_open_water(stage):
		body.encode_u8(11, OPEN_WATER - (stage - StageDefs.OPEN))
	var pair: PackedStringArray = KitDefs.pair(kits)
	body.encode_u8(10, KitDefs.index_of(pair[0]) | (KitDefs.index_of(pair[1]) << 4))
	return body


## The plan, every index clamped to what this build knows, or {} when it is broken.
static func read_plan(body: PackedByteArray) -> Dictionary:
	if body.size() != 12 or body[9] != 3:
		return {}
	var last: int = KitDefs.count() - 1
	var kits: PackedStringArray = [
		KitDefs.IDS[mini(body[10] & 15, last)], KitDefs.IDS[mini(body[10] >> 4, last)]
	]
	return {
		"river": clampi(body[0], 0, RiverDefs.count() - 1),
		"boat": clampi(body[1], 0, HullDefs.count() - 1),
		"level": DifficultyDefs.clamp_level(body[2]),
		"day": maxi(body.decode_s32(3), -1),
		"leg": clampi(body.decode_s16(7), -1, 255),
		"kits": Array(KitDefs.pair(kits)),
		"stage": _stage_in(body[11]),
	}


static func _stage_in(raw: int) -> int:
	if raw == OPEN_WATER or raw == OPEN_WATER - 1:
		return StageDefs.OPEN + OPEN_WATER - raw
	return raw if StageDefs.is_stage(raw) else StageDefs.NONE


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
