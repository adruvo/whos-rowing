class_name SnapshotCodec
extends RefCounted
## Packs a LegSnapshot into a few hundred bytes and back. Positions relative to the boat
## are whole centimeters in 16 bits, angles are 1/10000 radian in 16 bits.

const VERSION: int = 2
const MAX_EVENTS: int = 10
const CM: float = 100.0
const ANGLE: float = 10000.0


static func encode(snapshot: LegSnapshot) -> PackedByteArray:
	var out: StreamPeerBuffer = StreamPeerBuffer.new()
	out.put_u8(VERSION)
	out.put_u32(snapshot.tick)
	out.put_u8(snapshot.leg)
	out.put_u8(snapshot.phase | (snapshot.outcome << 2) | (int(snapshot.anchored) << 5))
	out.put_u16(clampi(snapshot.dock_ticks_left, 0, 65535))
	out.put_8(clampi(snapshot.cast_off_ticks, -1, 127))
	out.put_float(snapshot.boat_position.x)
	out.put_float(snapshot.boat_position.y)
	out.put_16(_angle(snapshot.boat_heading))
	_put_cm(out, snapshot.boat_velocity)
	out.put_16(_angle(snapshot.boat_turn))
	out.put_u8(clampi(roundi(snapshot.hull), 0, 255))
	out.put_u8(clampi(roundi(snapshot.hull_max), 0, 255))
	out.put_u8(clampi(snapshot.air_ticks, 0, 255))
	out.put_u8(clampi(roundi(snapshot.sync_meter * 255.0), 0, 255))
	out.put_u8(clampi(snapshot.streak, 0, 255))
	out.put_u8(clampi(snapshot.loaded, 0, 255))
	var oars: int = snapshot.oar_phase.size()
	var players: int = snapshot.player_state.size()
	var crates: int = snapshot.crate_zone.size()
	out.put_u8(oars | (players << 4))
	out.put_u8(crates)
	for seat: int in oars:
		var back: int = 1 if snapshot.oar_direction[seat] < 0 else 0
		out.put_u8(snapshot.oar_phase[seat] | (back << 3) | ((snapshot.oar_owner[seat] + 1) << 4))
		out.put_u8(clampi(roundi(snapshot.oar_progress[seat] * 255.0), 0, 255))
	for slot: int in players:
		out.put_u8(snapshot.player_state[slot] | (mini(snapshot.player_stun[slot], 31) << 3))
		_put_cm(out, snapshot.player_position[slot])
		out.put_8(clampi(roundi(snapshot.player_facing[slot] * 40.0), -127, 127))
		out.put_8(snapshot.player_held[slot])
		out.put_u32(snapshot.player_ack[slot])
	for id: int in crates:
		var condition: int = clampi(roundi(snapshot.crate_condition[id] * 4.0) - 1, 0, 3)
		out.put_u8(snapshot.crate_zone[id] | (snapshot.crate_level[id] << 3) | (condition << 5))
		out.put_u8(snapshot.crate_type[id])
		_put_cm(out, snapshot.crate_position[id])
	var count: int = mini(snapshot.events.size(), MAX_EVENTS)
	out.put_u32(snapshot.event_seq)
	out.put_u8(count)
	for index: int in range(snapshot.events.size() - count, snapshot.events.size()):
		var event: SimEvent = snapshot.events[index]
		out.put_u8(event.type)
		out.put_8(clampi(event.who, -1, 127))
		out.put_16(clampi(roundi(event.value * CM), -32767, 32767))
		_put_cm(out, event.position - snapshot.boat_position)
	return out.data_array


## Returns null for data that is too short or from another version. Every index in the
## result is safe to use: values a broken or hostile sender made up are clamped.
static func decode(bytes: PackedByteArray) -> LegSnapshot:
	if bytes.size() < 30 or bytes[0] != VERSION:
		return null
	var data: StreamPeerBuffer = StreamPeerBuffer.new()
	data.data_array = bytes
	data.get_u8()
	var snapshot: LegSnapshot = LegSnapshot.new()
	snapshot.tick = data.get_u32()
	snapshot.leg = data.get_u8()
	var flags: int = data.get_u8()
	snapshot.phase = mini(flags & 3, LegSim.Phase.DONE)
	snapshot.outcome = mini((flags >> 2) & 7, LegResult.Outcome.LATE)
	snapshot.anchored = (flags >> 5) & 1 == 1
	snapshot.dock_ticks_left = data.get_u16()
	snapshot.cast_off_ticks = data.get_8()
	snapshot.boat_position = Vector2(data.get_float(), data.get_float())
	if not snapshot.boat_position.is_finite():
		return null
	snapshot.boat_heading = float(data.get_16()) / ANGLE
	snapshot.boat_velocity = _get_cm(data)
	snapshot.boat_turn = float(data.get_16()) / ANGLE
	snapshot.hull = float(data.get_u8())
	snapshot.hull_max = float(data.get_u8())
	snapshot.air_ticks = data.get_u8()
	snapshot.sync_meter = float(data.get_u8()) / 255.0
	snapshot.streak = data.get_u8()
	snapshot.loaded = data.get_u8()
	var sizes: int = data.get_u8()
	var oars: int = sizes & 15
	var players: int = sizes >> 4
	var crates: int = data.get_u8()
	if data.get_size() - data.get_position() < oars * 2 + players * 11 + crates * 6 + 5:
		return null
	snapshot.resize(oars, players, crates)
	for seat: int in oars:
		var packed: int = data.get_u8()
		snapshot.oar_phase[seat] = mini(packed & 7, OarSim.Phase.RECOVER)
		snapshot.oar_direction[seat] = -1 if (packed >> 3) & 1 == 1 else 1
		snapshot.oar_owner[seat] = mini((packed >> 4) - 1, players - 1)
		snapshot.oar_progress[seat] = float(data.get_u8()) / 255.0
	for slot: int in players:
		var packed: int = data.get_u8()
		snapshot.player_state[slot] = mini(packed & 7, CrewMember.State.CLIMBING)
		snapshot.player_stun[slot] = packed >> 3
		snapshot.player_position[slot] = _get_cm(data)
		snapshot.player_facing[slot] = float(data.get_8()) / 40.0
		snapshot.player_held[slot] = clampi(data.get_8(), -1, crates - 1)
		snapshot.player_ack[slot] = data.get_32()
	for id: int in crates:
		var packed: int = data.get_u8()
		snapshot.crate_zone[id] = mini(packed & 7, CrateState.Zone.LOST)
		snapshot.crate_level[id] = (packed >> 3) & 3
		snapshot.crate_condition[id] = float((packed >> 5) + 1) / 4.0
		snapshot.crate_type[id] = mini(data.get_u8(), CrateDefs.count() - 1)
		snapshot.crate_position[id] = _get_cm(data)
	snapshot.event_seq = data.get_u32()
	var count: int = data.get_u8()
	if data.get_size() - data.get_position() < count * 8:
		return null
	for index: int in count:
		var type: int = data.get_u8()
		var who: int = data.get_8()
		var value: float = float(data.get_16()) / CM
		var position: Vector2 = _get_cm(data) + snapshot.boat_position
		snapshot.events.append(SimEvent.create(type, who, value, position))
	return snapshot


static func _angle(value: float) -> int:
	return clampi(roundi(value * ANGLE), -32767, 32767)


static func _put_cm(out: StreamPeerBuffer, value: Vector2) -> void:
	out.put_16(clampi(roundi(value.x * CM), -32767, 32767))
	out.put_16(clampi(roundi(value.y * CM), -32767, 32767))


static func _get_cm(data: StreamPeerBuffer) -> Vector2:
	var x: float = float(data.get_16()) / CM
	var y: float = float(data.get_16()) / CM
	return Vector2(x, y)
