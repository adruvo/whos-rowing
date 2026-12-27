extends GdUnitTestSuite
## SnapshotCodec, NetTransport, EnetTransport, LobbyTransport, NetSession and GameSession.
## The sessions talk over real ENet on localhost inside this one process.

var _host: NetSession
var _guest: NetSession
var _log: Array[String] = []
var _next_port: int = 0


func before_test() -> void:
	_host = NetSession.new()
	_guest = NetSession.new()
	_log = []
	_next_port = EnetTransport.free_port()


func after_test() -> void:
	_host.close()
	_guest.close()
	GameSession.leave()


func _pump(frames: int = 30) -> void:
	for frame: int in frames:
		_host.poll()
		_guest.poll()
		await get_tree().process_frame


func _connect_pair() -> void:
	var transport: EnetTransport = EnetTransport.new("127.0.0.1", _next_port)
	assert_int(_host.host(transport, "Captain Long Name Here", 2)).is_equal(OK)
	assert_int(_guest.join(transport, "Guest", 3)).is_equal(OK)
	for attempt: int in 40:
		await _pump(5)
		if _guest.is_joined():
			return


func _until(condition: Callable, frames: int = 400) -> void:
	for frame: int in frames:
		await _pump(1)
		var done: bool = condition.call()
		if done:
			return


func _snapshot() -> LegSnapshot:
	var leg: LegSim = SimFixtures.leg_on_river(SimFixtures.straight(), 2, [1, 2, 3])
	var inputs: Array[PlayerInput] = SimFixtures.inputs(2)
	SimFixtures.cast_off(leg, inputs)
	inputs[0].row = 1.0
	inputs[1].back = 1.0
	for tick: int in 12:
		leg.step(inputs)
	leg.crew.members[1].state = CrewMember.State.SWIMMING
	leg.crew.members[1].position = leg.boat.position + Vector2(5.5, -2.25)
	leg.cargo.crates[0].condition = 0.5
	leg.cargo.place_on_deck(leg.cargo.crates[2], leg.cargo.crates[1].position)
	var events: Array[SimEvent] = []
	for index: int in 14:
		events.append(
			SimEvent.create(SimEvent.Type.BUMP, index, 1.25, leg.boat.position + Vector2(1.0, -2.0))
		)
	var snapshot: LegSnapshot = LegSnapshot.new()
	snapshot.capture(leg, events, 40)
	snapshot.leg = 3
	snapshot.player_ack[1] = 70000
	return snapshot


func test_snapshot_survives_the_codec_within_a_centimeter() -> void:
	var snapshot: LegSnapshot = _snapshot()
	var bytes: PackedByteArray = SnapshotCodec.encode(snapshot)
	assert_int(bytes.size()).is_less(268)
	var back: LegSnapshot = SnapshotCodec.decode(bytes)
	assert_object(back).is_not_null()
	assert_int(back.tick).is_equal(snapshot.tick)
	assert_int(back.leg).is_equal(3)
	assert_int(back.phase).is_equal(snapshot.phase)
	assert_int(back.outcome).is_equal(snapshot.outcome)
	assert_int(back.dock_ticks_left).is_equal(snapshot.dock_ticks_left)
	assert_int(back.cast_off_ticks).is_equal(snapshot.cast_off_ticks)
	assert_vector(back.boat_position).is_equal_approx(snapshot.boat_position, Vector2(0.001, 0.001))
	assert_float(back.boat_heading).is_equal_approx(snapshot.boat_heading, 0.0002)
	assert_vector(back.boat_velocity).is_equal_approx(snapshot.boat_velocity, Vector2(0.006, 0.006))
	assert_float(back.hull).is_equal_approx(snapshot.hull, 0.51)
	assert_float(back.hull_max).is_equal_approx(snapshot.hull_max, 0.51)
	assert_float(back.sync_meter).is_equal_approx(snapshot.sync_meter, 0.005)
	assert_int(back.streak).is_equal(snapshot.streak)
	assert_int(back.loaded).is_equal(snapshot.loaded)
	assert_array(Array(back.player_ack)).is_equal(Array(snapshot.player_ack))
	assert_array(Array(back.oar_phase)).is_equal(Array(snapshot.oar_phase))
	assert_array(Array(back.oar_direction)).is_equal(Array(snapshot.oar_direction))
	assert_array(Array(back.oar_owner)).is_equal(Array(snapshot.oar_owner))
	assert_float(back.oar_progress[0]).is_equal_approx(snapshot.oar_progress[0], 0.005)
	assert_array(Array(back.player_state)).is_equal(Array(snapshot.player_state))
	assert_array(Array(back.player_held)).is_equal(Array(snapshot.player_held))
	for slot: int in 2:
		assert_vector(back.player_position[slot]).is_equal_approx(
			snapshot.player_position[slot], Vector2(0.006, 0.006)
		)
		assert_float(back.player_facing[slot]).is_equal_approx(snapshot.player_facing[slot], 0.02)
	assert_array(Array(back.crate_zone)).is_equal(Array(snapshot.crate_zone))
	assert_array(Array(back.crate_type)).is_equal(Array(snapshot.crate_type))
	assert_array(Array(back.crate_level)).is_equal(Array(snapshot.crate_level))
	assert_float(back.crate_condition[0]).is_equal_approx(0.5, 0.001)
	assert_float(back.crate_condition[1]).is_equal_approx(1.0, 0.001)
	for id: int in 3:
		assert_vector(back.crate_position[id]).is_equal_approx(
			snapshot.crate_position[id], Vector2(0.006, 0.006)
		)
	assert_int(back.event_seq).is_equal(40)
	assert_int(back.events.size()).is_equal(SnapshotCodec.MAX_EVENTS)
	assert_int(back.events[0].who).is_equal(4)
	assert_float(back.events[0].value).is_equal_approx(1.25, 0.006)
	assert_vector(back.events[0].position).is_equal_approx(
		snapshot.events[4].position, Vector2(0.006, 0.006)
	)
	assert_vector(back.player_world(1)).is_equal_approx(
		snapshot.player_world(1), Vector2(0.006, 0.006)
	)


func test_codec_rejects_garbage_and_cut_packets() -> void:
	assert_object(SnapshotCodec.decode(PackedByteArray())).is_null()
	assert_object(SnapshotCodec.decode(PackedByteArray([99, 1, 2, 3]))).is_null()
	var bytes: PackedByteArray = SnapshotCodec.encode(_snapshot())
	for cut: int in [1, 5, 20, 40, bytes.size() - 30, bytes.size() - 1]:
		assert_object(SnapshotCodec.decode(bytes.slice(0, cut))).is_null()
	var lying: PackedByteArray = bytes.duplicate()
	lying[bytes.size() - 1 - SnapshotCodec.MAX_EVENTS * 8] = 200
	SnapshotCodec.decode(lying)
	var rng: SimRng = SimRng.new(8)
	for attempt: int in 200:
		var noise: PackedByteArray = PackedByteArray([SnapshotCodec.VERSION])
		for index: int in rng.range_int(0, 300):
			noise.append(rng.range_int(0, 255))
		var decoded: LegSnapshot = SnapshotCodec.decode(noise)
		if decoded != null:
			assert_int(decoded.oar_phase.size()).is_less_equal(15)
			for type: int in decoded.crate_type:
				assert_int(type).is_less(CrateDefs.count())
			for held: int in decoded.player_held:
				assert_int(held).is_less(decoded.crate_zone.size())


func test_base_transport_offers_nothing() -> void:
	var transport: NetTransport = NetTransport.new()
	assert_object(transport.host_peer()).is_null()
	assert_object(transport.join_peer()).is_null()
	assert_bool(transport.can_invite()).is_false()
	assert_bool(transport.invite()).is_false()
	assert_str(transport.label()).is_not_empty()
	assert_int(NetSession.new().host(transport, "x", 0)).is_equal(ERR_CANT_CREATE)
	assert_int(NetSession.new().join(transport, "x", 0)).is_equal(ERR_CANT_CONNECT)


func test_enet_transport_makes_peers() -> void:
	var transport: EnetTransport = EnetTransport.new("127.0.0.1", _next_port)
	assert_str(transport.label()).is_equal("enet 127.0.0.1:%d" % _next_port)
	var server: MultiplayerPeer = transport.host_peer()
	assert_object(server).is_not_null()
	var client: MultiplayerPeer = transport.join_peer()
	assert_object(client).is_not_null()
	client.close()
	server.close()
	assert_int(EnetTransport.new().port).is_equal(EnetTransport.usual_port)
	assert_bool(transport.can_invite()).is_false()


func test_lobby_transport_uses_the_platform_lobby() -> void:
	var lobby: LocalLobby = LocalLobby.new()
	lobby.port = _next_port
	var transport: LobbyTransport = LobbyTransport.new(lobby)
	assert_object(transport.host_peer()).is_null()
	assert_bool(transport.can_invite()).is_false()
	lobby.create(4)
	var peer: MultiplayerPeer = transport.host_peer()
	assert_object(peer).is_not_null()
	peer.close()
	assert_str(transport.label()).is_equal("lobby local")
	# The local stand-in has nobody to invite.
	assert_bool(transport.can_invite()).is_false()
	assert_bool(transport.invite()).is_false()
	var guest_lobby: LocalLobby = LocalLobby.new()
	guest_lobby.port = _next_port
	guest_lobby.join(LocalLobby.LOBBY_ID)
	var guest_peer: MultiplayerPeer = LobbyTransport.new(guest_lobby).join_peer()
	assert_object(guest_peer).is_not_null()
	guest_peer.close()
	var none: LobbyTransport = LobbyTransport.new(null)
	assert_object(none.host_peer()).is_null()
	assert_object(none.join_peer()).is_null()
	assert_bool(none.can_invite()).is_false()
	assert_bool(none.invite()).is_false()
	assert_str(none.label()).is_equal("lobby ")


func test_lobby_transport_invites_through_a_steam_lobby() -> void:
	var steam: FakeSteam = FakeSteam.new()
	var lobby: SteamLobby = SteamLobby.new(steam, func() -> Object: return FakeSteamPeer.new())
	var transport: LobbyTransport = LobbyTransport.new(lobby)
	assert_bool(transport.can_invite()).is_false()
	lobby.create(4)
	steam.run_callbacks()
	assert_bool(lobby.is_in_lobby()).is_true()
	assert_bool(transport.can_invite()).is_true()
	assert_object(transport.host_peer()).is_not_null()


func test_guest_joins_and_both_see_the_same_roster() -> void:
	_host.roster_changed.connect(func() -> void: _log.append("host roster"))
	_guest.roster_changed.connect(func() -> void: _log.append("guest roster"))
	await _connect_pair()
	assert_bool(_guest.is_joined()).is_true()
	assert_bool(_host.is_host()).is_true()
	assert_bool(_guest.is_host()).is_false()
	assert_int(_host.player_count()).is_equal(2)
	assert_int(_guest.player_count()).is_equal(2)
	assert_int(_host.my_slot).is_equal(0)
	assert_int(_guest.my_slot).is_equal(1)
	assert_str(str(_guest.roster[0]["name"])).is_equal(
		"Captain Long Name Here".left(NetSession.MAX_NAME)
	)
	assert_str(str(_host.roster[1]["name"])).is_equal("Guest")
	assert_int(_host.roster[1]["hat"]).is_equal(3)
	assert_bool(_log.has("host roster") and _log.has("guest roster")).is_true()
	_guest.set_hat(5)
	_host.set_hat(6)
	await _pump()
	assert_int(_host.roster[1]["hat"]).is_equal(5)
	assert_int(_guest.roster[0]["hat"]).is_equal(6)


func test_plan_is_read_back_clamped_and_rejects_garbage() -> void:
	var plan: Dictionary = NetWire.read_plan(NetWire.plan(2, 1, 2, 20500, -1, ["circus", "racer"]))
	assert_int(plan["river"]).is_equal(2)
	assert_int(plan["boat"]).is_equal(1)
	assert_int(plan["level"]).is_equal(2)
	assert_int(plan["day"]).is_equal(20500)
	assert_int(plan["leg"]).is_equal(-1)
	assert_array(plan["kits"]).is_equal(["circus", "racer"])
	var bent: PackedByteArray = NetWire.plan(0, 0, 0, -1, 0)
	bent.encode_u8(10, 255)
	assert_int(VoyageState.strings(NetWire.read_plan(bent), "kits").size()).is_equal(2)
	var wild: Dictionary = NetWire.read_plan(NetWire.plan(250, 250, 250, -7, 400))
	assert_int(wild["river"]).is_equal(RiverDefs.count() - 1)
	assert_int(wild["boat"]).is_equal(HullDefs.count() - 1)
	assert_int(wild["level"]).is_equal(DifficultyDefs.count() - 1)
	assert_int(wild["day"]).is_equal(-1)
	assert_int(wild["leg"]).is_equal(255)
	assert_dict(NetWire.read_plan(PackedByteArray([1, 2, 3]))).is_empty()
	assert_dict(NetWire.read_plan(PackedByteArray())).is_empty()
	var lines: PackedStringArray = VoyageChoice.describe(plan)
	assert_int(lines.size()).is_equal(4)
	(
		assert_int(VoyageChoice.describe(NetWire.read_plan(NetWire.plan(0, 0, 1, -1, 3))).size())
		. is_equal(3)
	)
	assert_int(VoyageChoice.describe({}).size()).is_equal(0)


func test_the_captains_pick_reaches_guests_now_and_later() -> void:
	await _connect_pair()
	var heard: Array[int] = []
	_guest.plan_changed.connect(
		func() -> void: heard.append(NetWire.read_plan(_guest.plan_bytes).get("river", -1))
	)
	_host.set_plan(NetWire.plan(3, 0, 2, -1, -1))
	await _until(func() -> bool: return not heard.is_empty())
	assert_array(heard).is_equal([3])
	assert_int(NetWire.read_plan(_guest.plan_bytes)["level"]).is_equal(2)
	# Guests cannot send a plan.
	_guest.set_plan(NetWire.plan(1, 0, 0, -1, -1))
	await _pump(10)
	assert_int(NetWire.read_plan(_host.plan_bytes)["river"]).is_equal(3)
	# A guest who comes in later is told at once.
	var late: NetSession = NetSession.new()
	var transport: EnetTransport = EnetTransport.new("127.0.0.1", _next_port)
	assert_int(late.join(transport, "Late", 1)).is_equal(OK)
	for frame: int in 400:
		late.poll()
		_host.poll()
		_guest.poll()
		await get_tree().process_frame
		if not late.plan_bytes.is_empty():
			break
	assert_int(NetWire.read_plan(late.plan_bytes).get("river", -1)).is_equal(3)
	late.close()
	_guest.close()
	assert_bool(_guest.plan_bytes.is_empty()).is_true()


func test_a_picture_that_is_the_last_one_arrives_on_a_line_that_loses_everything() -> void:
	await _connect_pair()
	var snapshots: Array[PackedByteArray] = []
	_guest.snapshot_received.connect(func(bytes: PackedByteArray) -> void: snapshots.append(bytes))
	_guest.conditions = NetConditions.new(20.0, 5.0, 1.0, 3)
	var packed: PackedByteArray = SnapshotCodec.encode(_snapshot())
	_host.send_snapshot(packed)
	await _pump()
	assert_int(snapshots.size()).is_equal(0)
	assert_int(_guest.conditions.lost.size()).is_greater(0)
	assert_bool(_guest.still_bytes.is_empty()).is_true()
	_host.send_still(packed)
	_guest.send_still(packed)
	await _until(func() -> bool: return not snapshots.is_empty())
	assert_int(snapshots.size()).is_equal(1)
	assert_array(Array(snapshots[0])).is_equal(Array(packed))
	# Kept for a game scene that opens later.
	assert_array(Array(_guest.still_bytes)).is_equal(Array(packed))
	_guest.close()
	assert_bool(_guest.still_bytes.is_empty()).is_true()


func test_voyage_snapshot_input_and_commands_travel() -> void:
	await _connect_pair()
	var states: Array[Dictionary] = []
	var snapshots: Array[PackedByteArray] = []
	var inputs: Array[PlayerInput] = []
	var commands: Array[String] = []
	_guest.voyage_received.connect(func(state: Dictionary) -> void: states.append(state))
	_guest.snapshot_received.connect(func(bytes: PackedByteArray) -> void: snapshots.append(bytes))
	_host.input_received.connect(
		func(slot: int, _number: int, input: PlayerInput) -> void:
			assert_int(slot).is_equal(1)
			inputs.append(input)
	)
	_host.command_received.connect(
		func(slot: int, command: int, argument: String) -> void:
			commands.append("%d:%d:%s" % [slot, command, argument])
	)
	_host.send_voyage({"phase": 2, "coins": 40, "upgrades": {"keel": 1}})
	var packed: PackedByteArray = SnapshotCodec.encode(_snapshot())
	_host.send_snapshot(packed)
	var input: PlayerInput = PlayerInput.new()
	input.row = 1.0
	input.press_grab()
	_guest.send_input(input)
	_guest.send_command(NetSession.Command.BUY, "keel")
	_guest.send_command(NetSession.Command.READY)
	# Only the host sends state and only guests send input.
	_guest.send_voyage({"phase": 9})
	_guest.send_snapshot(packed)
	_host.send_input(input)
	_host.send_command(NetSession.Command.READY)
	await _pump()
	assert_int(states.size()).is_equal(1)
	assert_int(states[0]["coins"]).is_equal(40)
	assert_int(snapshots.size()).is_equal(1)
	assert_array(Array(snapshots[0])).is_equal(Array(packed))
	assert_int(inputs.size()).is_equal(1)
	assert_float(inputs[0].row).is_equal(1.0)
	assert_int(inputs[0].grab).is_equal(1)
	assert_array(commands).is_equal(["1:2:keel", "1:1:"])
	assert_int(_host.traffic().x).is_greater(packed.size())
	assert_int(_guest.traffic().y).is_greater(packed.size())


func test_guest_leaving_frees_the_seat_before_the_voyage_and_keeps_it_after() -> void:
	await _connect_pair()
	_guest.close()
	assert_bool(_guest.is_active()).is_false()
	for attempt: int in 60:
		await _pump(5)
		if _host.player_count() == 1:
			break
	assert_int(_host.player_count()).is_equal(1)
	# Second crew: the voyage starts, then the guest drops.
	_next_port = EnetTransport.free_port()
	_host.close()
	await _connect_pair()
	_host.set_sailing(true)
	_guest.close()
	for attempt: int in 60:
		await _pump(5)
		if _host.roster[1]["peer"] == 0:
			break
	assert_int(_host.player_count()).is_equal(2)
	assert_bool(_host.is_away(1)).is_true()
	# Between two voyages the seat nobody came back to is given up.
	_host.set_sailing(false)
	assert_int(_host.player_count()).is_equal(1)


## A guest who does not follow another captain (handover_test.gd) reads why the crew ended.
func test_guest_is_told_when_the_host_leaves() -> void:
	await _connect_pair()
	_guest.rejoin_msec = 0
	var reasons: Array[String] = []
	_guest.closed.connect(func(reason: String) -> void: reasons.append(reason))
	# The host waits for its guests to read the goodbye, so it has to run next to them.
	var parting: Thread = Thread.new()
	parting.start(_host.close)
	for frame: int in 300:
		_guest.poll()
		await get_tree().process_frame
		if not reasons.is_empty():
			break
	parting.wait_to_finish()
	assert_array(reasons).is_equal(["NET_HOST_LEFT"])
	assert_bool(_guest.is_active()).is_false()
	assert_int(_guest.player_count()).is_equal(0)


func test_peer_is_exposed_only_while_connected() -> void:
	assert_object(_host.peer()).is_null()
	assert_int(_host.host(EnetTransport.new("127.0.0.1", _next_port), "Host", 0)).is_equal(OK)
	assert_object(_host.peer()).is_not_null()
	_host.close()
	assert_object(_host.peer()).is_null()


func test_joining_nobody_fails_with_a_reason() -> void:
	var reasons: Array[String] = []
	_guest.closed.connect(func(reason: String) -> void: reasons.append(reason))
	_guest.connect_timeout_msec = 300
	assert_int(_guest.join(EnetTransport.new("127.0.0.1", _next_port), "Guest", 0)).is_equal(OK)
	assert_bool(_guest.is_joined()).is_false()
	for attempt: int in 100:
		await _pump(5)
		if not reasons.is_empty():
			break
	assert_array(reasons).is_equal(["NET_LOST"])


func test_a_closed_door_turns_new_guests_away_with_a_reason() -> void:
	var transport: EnetTransport = EnetTransport.new("127.0.0.1", _next_port)
	var reasons: Array[String] = []
	_guest.closed.connect(func(reason: String) -> void: reasons.append(reason))
	_host.host(transport, "Host", 0)
	_host.accepting = false
	_guest.join(transport, "Late", 0)
	await _until(func() -> bool: return not reasons.is_empty())
	assert_array(reasons).is_equal(["NET_NOT_ACCEPTING"])
	assert_bool(_guest.is_active()).is_false()
	assert_int(_host.player_count()).is_equal(1)


func test_game_session_modes() -> void:
	GameSession.start_solo(2, {"seed": 4})
	assert_int(GameSession.mode).is_equal(GameSession.Mode.SOLO)
	assert_int(GameSession.river_index).is_equal(2)
	assert_int(GameSession.player_count()).is_equal(1)
	assert_int(GameSession.my_slot()).is_equal(0)
	assert_bool(GameSession.resume.has("seed")).is_true()
	await _connect_pair()
	GameSession.start_host(_host, 1)
	assert_int(GameSession.mode).is_equal(GameSession.Mode.HOST)
	assert_int(GameSession.player_count()).is_equal(2)
	assert_int(GameSession.my_slot()).is_equal(0)
	assert_bool(GameSession.resume.is_empty()).is_true()
	GameSession.net = null
	GameSession.start_client(_guest)
	GameSession.pending_state = {"phase": 0}
	assert_int(GameSession.mode).is_equal(GameSession.Mode.CLIENT)
	assert_int(GameSession.my_slot()).is_equal(1)
	assert_str(GameSession.hat_of(1, "x")).is_equal(HatDefs.IDS[3])
	assert_str(GameSession.hat_of(7, "x")).is_equal("x")
	GameSession.leave()
	assert_str(GameSession.hat_of(1, "x")).is_equal("x")
	assert_bool(_guest.is_active()).is_false()
	assert_int(GameSession.mode).is_equal(GameSession.Mode.SOLO)
	assert_object(GameSession.net).is_null()
	assert_bool(GameSession.pending_state.is_empty()).is_true()


func test_game_session_makes_the_voyage_it_was_asked_for() -> void:
	GameSession.start_solo(1)
	GameSession.seed_value = 77
	assert_object(GameSession.take_resume(0)).is_null()
	var fresh: VoyageSim = GameSession.new_voyage(0, true)
	assert_int(fresh.river_index).is_equal(1)
	assert_int(fresh.seed_value).is_equal(77)
	fresh.coins = 321
	GameSession.start_solo(1, fresh.to_dict())
	var saved: VoyageSim = GameSession.take_resume(0)
	assert_int(saved.coins).is_equal(321)
	assert_bool(GameSession.resume.is_empty()).is_true()
	assert_object(GameSession.take_resume(0)).is_null()
	GameSession.seed_value = 0
	assert_int(GameSession.new_voyage(0, true).seed_value).is_greater_equal(0)
	GameSession.leave()


func test_the_log_tells_seats_and_times_but_nobodys_name() -> void:
	assert_str(NetLog.line_of("seat 2 is quiet", 3661.25)).is_equal(
		"CREW 01:01:01.250 UTC seat 2 is quiet"
	)


func test_the_picture_carries_what_the_crew_did_together() -> void:
	var sim: LegSim = VoyageSim.create(3, 2, 5).leg
	sim.deeds.done = 1
	sim.deeds.progress = 2
	var picture: LegSnapshot = LegSnapshot.new()
	var none: Array[SimEvent] = []
	picture.capture(sim, none, 0)
	var read: LegSnapshot = SnapshotCodec.decode(SnapshotCodec.encode(picture))
	assert_bool(DeedSim.was_done(read.deeds, 0)).is_true()
	assert_bool(DeedSim.is_over(read.deeds, 1)).is_false()
	assert_int(DeedSim.progress_of(read.deeds)).is_equal(2)
	var next: DeedSim = DeedSim.new()
	next.adopt(read.deeds)
	assert_int(next.done).is_equal(1)
