class_name SnapshotCodec
extends RefCounted
## Packs a LegSnapshot into a few hundred bytes and back. Positions relative to the boat
## are whole centimeters in 16 bits, angles are 1/10000 radian in 16 bits.

const VERSION: int = 10
const MAX_EVENTS: int = 10
## State numbers of a standing player who works at a station (Station.Job). Only on the wire. Which
## of two it is follows from the place: SCOOPING is the pump or the bucket, HOLDING the tiller or
## the cargo. HOLDING with a crate in the hands is a throw: how far the arms are back stands where
## else the knock stands.
const SCOOPING: int = 5
const POLING: int = 6
const HOLDING: int = 7
## Bit beside the ducklings: the boat leans on the land.
const LEANING: int = 1 << 15
const CM: float = 100.0
const ANGLE: float = 10000.0


static func encode(snapshot: LegSnapshot) -> PackedByteArray:
	var out: StreamPeerBuffer = StreamPeerBuffer.new()
	out.put_u8(VERSION)
	out.put_u32(snapshot.tick)
	out.put_u8(snapshot.leg)
	var flags: int = snapshot.phase | (snapshot.outcome << 2) | (int(snapshot.anchored) << 5)
	out.put_u8(flags | (snapshot.contract << 6))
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
	out.put_8(clampi(roundi(snapshot.roll * 100.0), -127, 127))
	# Water in 31 steps, the seat with the wisp in the other 3 bits.
	out.put_u8(clampi(roundi(snapshot.water * 31.0), 0, 31) | ((snapshot.wisp_seat + 1) << 5))
	var brood: int = snapshot.ducklings & Ducklings.ALL
	out.put_u16(brood | (LEANING if snapshot.leaning else 0))
	out.put_u16(snapshot.deeds & 0x1FFF)
	out.put_u32(snapshot.golden)
	out.put_u8(snapshot.kit_bits)
	out.put_u8(snapshot.rubble.size())
	for rock: int in snapshot.rubble:
		out.put_u16(rock)
	var oars: int = snapshot.oar_phase.size()
	var players: int = snapshot.player_state.size()
	var crates: int = snapshot.crate_zone.size()
	out.put_u8(oars | (players << 4))
	out.put_u8(crates)
	for seat: int in oars:
		var back: int = 1 if snapshot.oar_direction[seat] < 0 else 0
		out.put_u8(snapshot.oar_phase[seat] | (back << 3) | ((snapshot.oar_owner[seat] + 1) << 4))
		var progress: int = clampi(roundi(snapshot.oar_progress[seat] * 127.0), 0, 127)
		out.put_u8(progress | (snapshot.oar_bail[seat] << 7))
	for slot: int in players:
		var state: int = snapshot.player_state[slot]
		var ticks: int = snapshot.player_stun[slot]
		if state == CrewMember.State.STANDING:
			state = _pack_job(snapshot.player_job[slot])
			if snapshot.player_charge[slot] > 0 and snapshot.player_held[slot] >= 0:
				state = HOLDING
				ticks = snapshot.player_charge[slot]
		out.put_u8(state | (mini(ticks, 31) << 3))
		_put_cm(out, snapshot.player_position[slot])
		out.put_8(clampi(roundi(snapshot.player_facing[slot] * 40.0), -127, 127))
		# The crate in the hands, and in the upper two bits who wears the hat of this player.
		out.put_u8(clampi(snapshot.player_held[slot] + 1, 0, 63) | (snapshot.player_hat[slot] << 6))
		out.put_u32(snapshot.player_ack[slot])
	for id: int in crates:
		var condition: int = clampi(roundi(snapshot.crate_condition[id] * 8.0) - 1, 0, 7)
		out.put_u8(snapshot.crate_zone[id] | (snapshot.crate_level[id] << 3) | (condition << 5))
		var stress: int = clampi(roundi(snapshot.crate_stress[id] * 7.0), 0, 7)
		out.put_u8(snapshot.crate_type[id] | (stress << 5))
		_put_cm(out, snapshot.crate_position[id])
	out.put_u32(snapshot.marks)
	out.put_u8(snapshot.served & 255)
	out.put_u16(clampi(snapshot.mail_pay, 0, 65535))
	out.put_u8(snapshot.arms & 255)
	var throws: int = mini(snapshot.throws.size(), ThrowSim.MOST)
	out.put_u8(throws)
	for index: int in throws:
		snapshot.throws[index].write(out, snapshot.boat_position)
	var troubles: int = mini(snapshot.troubles.size(), TroubleSim.MOST)
	out.put_u8(troubles | (snapshot.broken & 15) << 4)
	for index: int in troubles:
		snapshot.troubles[index].write(out, snapshot.boat_position)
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
	if bytes.size() < 42 or bytes[0] != VERSION:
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
	snapshot.contract = flags >> 6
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
	snapshot.roll = clampf(float(data.get_8()) / 100.0, -1.27, 1.27)
	var wet: int = data.get_u8()
	snapshot.water = float(wet & 31) / 31.0
	var brood: int = data.get_u16()
	snapshot.ducklings = brood & Ducklings.ALL
	snapshot.leaning = brood & LEANING != 0
	snapshot.deeds = data.get_u16() & 0x1FFF
	snapshot.golden = data.get_u32()
	snapshot.kit_bits = data.get_u8()
	var stones: int = data.get_u8()
	var left: int = data.get_size() - data.get_position()
	if stones > LegSnapshot.MOST_RUBBLE or left < stones * 2 + 2:
		return null
	for index: int in stones:
		snapshot.rubble.append(data.get_u16())
	var sizes: int = data.get_u8()
	var oars: int = sizes & 15
	var players: int = sizes >> 4
	snapshot.wisp_seat = mini((wet >> 5) - 1, oars - 1)
	var crates: int = data.get_u8()
	if data.get_size() - data.get_position() < oars * 2 + players * 11 + crates * 6 + 6:
		return null
	snapshot.resize(oars, players, crates)
	for seat: int in oars:
		var packed: int = data.get_u8()
		snapshot.oar_phase[seat] = mini(packed & 7, OarSim.Phase.RECOVER)
		snapshot.oar_direction[seat] = -1 if (packed >> 3) & 1 == 1 else 1
		snapshot.oar_owner[seat] = mini((packed >> 4) - 1, players - 1)
		var progress: int = data.get_u8()
		snapshot.oar_progress[seat] = float(progress & 127) / 127.0
		snapshot.oar_bail[seat] = progress >> 7
	for slot: int in players:
		var packed: int = data.get_u8()
		var state: int = packed & 7
		snapshot.player_state[slot] = CrewMember.State.STANDING if state >= SCOOPING else state
		snapshot.player_position[slot] = _get_cm(data)
		snapshot.player_job[slot] = _unpack_job(state, snapshot.player_position[slot])
		snapshot.player_facing[slot] = float(data.get_8()) / 40.0
		var hands: int = data.get_u8()
		snapshot.player_held[slot] = mini((hands & 63) - 1, crates - 1)
		var is_throw: bool = state == HOLDING and snapshot.player_held[slot] >= 0
		if is_throw:
			snapshot.player_job[slot] = Station.Job.NONE
		snapshot.player_charge[slot] = packed >> 3 if is_throw else 0
		snapshot.player_stun[slot] = 0 if is_throw else packed >> 3
		snapshot.player_hat[slot] = mini(hands >> 6, players - 1)
		snapshot.player_ack[slot] = data.get_32()
	for id: int in crates:
		var packed: int = data.get_u8()
		snapshot.crate_zone[id] = mini(packed & 7, CrateState.Zone.HOLD)
		snapshot.crate_level[id] = (packed >> 3) & 3
		snapshot.crate_condition[id] = float((packed >> 5) + 1) / 8.0
		var kind: int = data.get_u8()
		snapshot.crate_type[id] = mini(kind & 31, CrateDefs.count() - 1)
		snapshot.crate_stress[id] = float(kind >> 5) / 7.0
		snapshot.crate_position[id] = _get_cm(data)
	if data.get_size() - data.get_position() < 15:
		return null
	snapshot.marks = data.get_u32()
	snapshot.served = data.get_u8()
	snapshot.mail_pay = data.get_u16()
	snapshot.arms = data.get_u8()
	var throws: int = data.get_u8()
	if throws > ThrowSim.MOST:
		return null
	if data.get_size() - data.get_position() < throws * ThrowRecord.BYTES + 6:
		return null
	for index: int in throws:
		snapshot.throws.append(ThrowRecord.read(data, snapshot.boat_position, crates))
	var trouble: int = data.get_u8()
	snapshot.broken = trouble >> 4
	if data.get_size() - data.get_position() < (trouble & 15) * TroubleRecord.BYTES + 5:
		return null
	for index: int in trouble & 15:
		var record: TroubleRecord = TroubleRecord.read(
			data, snapshot.boat_position, players, crates
		)
		if index < TroubleSim.MOST:
			snapshot.troubles.append(record)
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


static func _pack_job(job: int) -> int:
	match job:
		Station.Job.PUMP, Station.Job.BUCKET:
			return SCOOPING
		Station.Job.POLE:
			return POLING
		Station.Job.TILLER, Station.Job.CARGO:
			return HOLDING
	return CrewMember.State.STANDING


static func _unpack_job(state: int, at: Vector2) -> Station.Job:
	match state:
		SCOOPING:
			var is_pump: bool = at.distance_to(Station.PUMP_AT) < Station.PUMP_REACH + 0.02
			return Station.Job.PUMP if is_pump else Station.Job.BUCKET
		POLING:
			return Station.Job.POLE
		HOLDING:
			return Station.Job.TILLER if CrewMotion.is_at_stern(at) else Station.Job.CARGO
	return Station.Job.NONE


static func _angle(value: float) -> int:
	return clampi(roundi(value * ANGLE), -32767, 32767)


static func _put_cm(out: StreamPeerBuffer, value: Vector2) -> void:
	out.put_16(clampi(roundi(value.x * CM), -32767, 32767))
	out.put_16(clampi(roundi(value.y * CM), -32767, 32767))


static func _get_cm(data: StreamPeerBuffer) -> Vector2:
	var x: float = float(data.get_16()) / CM
	var y: float = float(data.get_16()) / CM
	return Vector2(x, y)
