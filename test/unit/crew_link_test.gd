extends GdUnitTestSuite
## The parts under a crew session: CrewRoster, NetWire, LinkWatch, CrewInputs, VoyageState
## and VoyageKeeper.


func test_a_seat_belongs_to_the_player_and_not_to_the_connection() -> void:
	var crew: CrewRoster = CrewRoster.new()
	crew.open("host-id", "  Captain\n", 2)
	assert_str(str(crew.seats[0]["name"])).is_equal("Captain")
	assert_int(crew.claim(7, "a", "Ann", 1, 0)).is_equal(1)
	assert_int(crew.claim(8, "b", "", 400, 0)).is_equal(2)
	assert_str(str(crew.seats[2]["name"])).is_equal("?")
	assert_int(crew.seats[2]["hat"]).is_equal(255)
	crew.sailing = true
	assert_int(crew.drop(7, 1000)).is_equal(1)
	assert_bool(crew.is_away(1)).is_true()
	assert_int(crew.drop(99, 1000)).is_equal(-1)
	assert_array(Array(crew.guests())).is_equal([8])
	# Back on another connection: the same seat.
	assert_int(crew.claim(21, "a", "Ann", 1, 2000)).is_equal(1)
	assert_int(crew.slot_of_peer(21)).is_equal(1)
	assert_int(crew.slot_of_id("b")).is_equal(2)
	# Nothing secret leaves the host.
	for entry: Dictionary in crew.public_list():
		assert_bool(entry.has("id")).is_false()


func test_a_full_crew_only_gives_away_seats_that_waited_long_enough() -> void:
	var crew: CrewRoster = CrewRoster.new()
	crew.open("h", "H", 0)
	for guest: int in 3:
		crew.claim(10 + guest, "g%d" % guest, "G", 0, 0)
	crew.sailing = true
	assert_int(crew.claim(50, "new", "New", 0, 0)).is_equal(-1)
	crew.drop(11, 1000)
	assert_int(crew.claim(50, "new", "New", 0, 2000)).is_equal(-1)
	assert_int(crew.claim(50, "new", "New", 0, 1000 + CrewRoster.RESERVE_MSEC)).is_equal(2)
	# The seat of somebody who was thrown out is free at once, and they stay out.
	crew.ban(3)
	crew.drop(12, 1000)
	assert_bool(crew.is_banned("g2")).is_true()
	assert_str(crew.objection("g2", true, true)).is_equal("NET_KICKED")
	assert_str(crew.objection("h", true, true)).is_equal("NET_NOT_INVITED")
	assert_str(crew.objection("", true, true)).is_equal("NET_NOT_INVITED")
	assert_str(crew.objection("g0", false, false)).is_empty()
	assert_str(crew.objection("y", false, true)).is_equal("NET_NOT_ACCEPTING")
	assert_str(crew.objection("y", true, false)).is_equal("NET_NOT_INVITED")
	assert_str(crew.objection("y", true, true)).is_empty()
	assert_int(crew.claim(51, "x", "X", 0, 1001)).is_equal(3)


func test_seats_close_up_before_and_between_voyages_only() -> void:
	var crew: CrewRoster = CrewRoster.new()
	crew.open("h", "H", 0)
	crew.claim(10, "a", "A", 0, 0)
	crew.claim(11, "b", "B", 0, 0)
	crew.drop(10, 0)
	assert_int(crew.slot_of_id("b")).is_equal(1)
	crew.sailing = true
	crew.claim(12, "c", "C", 0, 0)
	crew.drop(11, 0)
	assert_int(crew.seats.size()).is_equal(3)
	crew.prune()
	assert_int(crew.seats.size()).is_equal(2)
	assert_int(crew.slot_of_id("c")).is_equal(1)


func test_packets_round_trip_and_broken_ones_are_refused() -> void:
	var hello: Dictionary = NetWire.read_hello(NetWire.hello("id1", "Ann", 4, "0.2.0"))
	assert_int(hello["protocol"]).is_equal(NetWire.PROTOCOL)
	assert_str(str(hello["id"])).is_equal("id1")
	assert_str(str(hello["version"])).is_equal("0.2.0")
	assert_dict(NetWire.read_hello(PackedByteArray([1, 2, 3, 4]))).is_empty()
	assert_dict(NetWire.read_hello(PackedByteArray([87, 82, NetWire.PROTOCOL, 0]))).is_empty()
	var other: Dictionary = NetWire.read_hello(PackedByteArray([87, 82, 99, 0, 1, 2]))
	assert_int(other["protocol"]).is_equal(99)
	assert_array(Array(NetWire.read_bye(NetWire.bye("NET_VERSION", "0.9")))).is_equal(
		["NET_VERSION", "0.9"]
	)
	# Only known reasons get to the screen.
	assert_str(NetWire.read_bye(NetWire.bye("hello world"))[0]).is_equal("NET_LOST")
	var call: Dictionary = NetWire.read_call(
		NetWire.call_out(2, CallDefs.Call.LOOK, Vector2(3.5, -8.0))
	)
	assert_int(call["slot"]).is_equal(2)
	assert_vector(call["point"]).is_equal(Vector2(3.5, -8.0))
	var plain: Dictionary = NetWire.read_call(NetWire.call_out(0, 1, Vector2.INF))
	var nowhere: Vector2 = plain["point"]
	assert_bool(nowhere.is_finite()).is_false()
	assert_dict(NetWire.read_call(PackedByteArray([0, 200]))).is_empty()
	assert_dict(NetWire.read_call(PackedByteArray([0]))).is_empty()
	var broken: PackedByteArray = NetWire.call_out(0, 1, Vector2.ONE)
	broken.encode_float(2, NAN)
	assert_dict(NetWire.read_call(broken)).is_empty()
	var pings: PackedInt32Array = PackedInt32Array([0, 80, 90000])
	assert_array(Array(NetWire.read_pings(NetWire.ping(123, pings)))).is_equal([0, 80, 65535])
	assert_bool(NetWire.is_loose(NetWire.Message.VOICE)).is_true()
	assert_bool(NetWire.is_loose(NetWire.Message.CALL)).is_false()


func test_a_silent_connection_is_noticed_but_not_our_own_hiccup() -> void:
	var watch: LinkWatch = LinkWatch.new()
	watch.lost_msec = 12000
	watch.start(5, 0)
	assert_bool(watch.is_ping_due(0)).is_true()
	assert_bool(watch.is_ping_due(500)).is_false()
	var lost: PackedInt32Array = PackedInt32Array()
	for now: int in range(0, 11900, 100):
		lost.append_array(watch.step(now))
		var silent: bool = now > LinkWatch.QUIET_MSEC
		assert_array(Array(watch.quiet(now))).is_equal([5] if silent else [])
	assert_array(Array(lost)).is_empty()
	watch.hear(5, 11900)
	assert_array(Array(watch.quiet(11900))).is_empty()
	for now: int in range(11900, 23800, 100):
		lost.append_array(watch.step(now))
	assert_array(Array(lost)).is_empty()
	assert_array(Array(watch.step(24000))).is_equal([5])
	# This process was frozen for 20 seconds: nobody is blamed for that.
	assert_array(Array(watch.step(44000))).is_empty()
	assert_array(Array(watch.quiet(44000))).is_empty()
	watch.pong(5, 100)
	watch.pong(5, -3)
	watch.pong(5, 200)
	assert_int(watch.ping_of(5)).is_equal(130)
	watch.forget(5)
	assert_int(watch.ping_of(5)).is_equal(0)
	assert_array(Array(watch.step(60000))).is_empty()


func test_a_guest_who_comes_back_presses_nothing_by_accident() -> void:
	var leg: LegSim = SimFixtures.leg_on_river(SimFixtures.straight(), 2)
	var inputs: Array[PlayerInput] = SimFixtures.inputs(2)
	SimFixtures.cast_off(leg, inputs)
	var guests: CrewInputs = CrewInputs.new()
	var fresh: PlayerInput = PlayerInput.new()
	fresh.interact = 9
	fresh.row = 1.0
	guests.push(1, 1, fresh, inputs, leg)
	assert_bool(guests.has_guest(1)).is_true()
	guests.pull(inputs)
	leg.step(inputs)
	assert_int(leg.crew.members[1].state).is_equal(CrewMember.State.SEATED)
	assert_float(inputs[1].row).is_equal(1.0)
	var snapshot: LegSnapshot = LegSnapshot.new()
	var none: Array[SimEvent] = []
	snapshot.capture(leg, none, 0)
	guests.acknowledge(snapshot)
	assert_int(snapshot.player_ack[1]).is_equal(1)
	guests.drop(1, inputs)
	assert_float(inputs[1].row).is_equal(0.0)
	assert_int(inputs[1].interact).is_equal(9)
	assert_bool(guests.has_guest(1)).is_false()
	guests.push(7, 1, fresh, inputs, leg)
	assert_bool(guests.has_guest(7)).is_false()


func test_the_voyage_state_tells_everything_and_reads_safely() -> void:
	var voyage: VoyageSim = VoyageSim.new(1, 2, 5)
	var state: Dictionary = VoyageState.build(voyage, ["none", "none"], ["Ann", "Bob"])
	assert_int(VoyageState.number(state, "river")).is_equal(1)
	assert_int(VoyageState.number(state, "seats")).is_equal(2)
	# On the first leg the copy starts the voyage again.
	assert_int(VoyageState.number(VoyageState.dictionary(state, "save"), "leg")).is_equal(-1)
	assert_array(Array(VoyageState.strings(state, "names"))).is_equal(["Ann", "Bob"])
	voyage.phase = VoyageSim.Phase.ENDED
	state = VoyageState.build(voyage, [], [])
	assert_dict(VoyageState.dictionary(state, "save")).is_empty()
	voyage.phase = VoyageSim.Phase.RESULT
	voyage.away[1] = 1
	state = VoyageState.build(voyage, [], [])
	assert_dict(VoyageState.dictionary(state, "save")).is_not_empty()
	assert_bool(VoyageState.is_set(state, "away", 1)).is_true()
	assert_bool(VoyageState.is_set(state, "away", 9)).is_false()
	assert_bool(VoyageState.is_yard(VoyageSim.Phase.SHOP)).is_true()
	var junk: Dictionary = {"coins": "many", "names": 4, "upgrades": [], "won": 1}
	assert_int(VoyageState.number(junk, "coins")).is_equal(0)
	assert_array(Array(VoyageState.strings(junk, "names"))).is_empty()
	assert_dict(VoyageState.dictionary(junk, "upgrades")).is_empty()
	assert_bool(VoyageState.flag(junk, "won")).is_false()
	assert_str(VoyageState.text(junk, "names")).is_empty()


func test_every_rower_keeps_a_copy_of_the_crew_voyage() -> void:
	var before: Dictionary = Save.data.duplicate(true)
	var keeper: VoyageKeeper = VoyageKeeper.new(true)
	keeper.begin(true)
	assert_dict(SaveProfile.crew_voyage(Save.data)).is_empty()
	var voyage: VoyageSim = VoyageSim.new(0, 2, 5)
	voyage.phase = VoyageSim.Phase.RESULT
	voyage.coins = 77
	var state: Dictionary = VoyageState.build(voyage, ["none", "none"], ["Ann", "Bob"])
	keeper.update(state)
	var saved: Dictionary = SaveProfile.crew_voyage(Save.data)
	assert_bool(VoyageSim.can_resume(saved, true)).is_true()
	assert_int(VoyageState.number(saved, "coins")).is_equal(77)
	# The next leg has no copy of its own: the last one stays.
	state["save"] = {}
	keeper.update(state)
	assert_dict(SaveProfile.crew_voyage(Save.data)).is_not_empty()
	var swims: int = SaveProfile.stats(Save.data)["swims"]
	state["swims"] = 5
	keeper.finish(state)
	assert_dict(SaveProfile.crew_voyage(Save.data)).is_empty()
	# Counted once, however often the end panel opens.
	keeper.finish(state)
	assert_int(SaveProfile.stats(Save.data)["swims"]).is_equal(swims + 5)
	Save.data = before
	Save.save_game()


## The captain's game ends on the very first leg: the crew has that voyage, not the one before.
func test_a_crew_has_its_voyage_from_the_first_leg_on() -> void:
	var before: Dictionary = Save.data.duplicate(true)
	SaveProfile.set_crew_voyage(Save.data, VoyageSim.new(3, 2, 8).to_dict(), ["Old"])
	SaveProfile.set_voyage(Save.data, {})
	var state: Dictionary = VoyageState.build(VoyageSim.new(1, 2, 5), [], ["Ann", "Bob"])
	VoyageKeeper.new(false).update(state)
	assert_dict(SaveProfile.voyage(Save.data)).is_empty()
	VoyageKeeper.new(true).update(state)
	var saved: Dictionary = SaveProfile.crew_voyage(Save.data)
	assert_int(VoyageSim.saved_river(saved)).is_equal(1)
	assert_int(VoyageState.number(saved, "seed")).is_equal(5)
	assert_bool(VoyageSim.can_resume(saved, true)).is_true()
	Save.data = before
	Save.save_game()
