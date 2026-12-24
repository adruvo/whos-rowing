extends GdUnitTestSuite
## The captain leaves or its game dies: one guest takes the helm and the others find it. Real
## ENet on localhost, up to four sessions in one process. Polling only some of them is how a
## machine stands still or a game is gone here.

static var _next_port: int = 0

var _crew: Array[NetSession] = []
var _transport: EnetTransport
var _log: Array[String] = []


func before_test() -> void:
	_next_port = EnetTransport.free_port()
	_transport = EnetTransport.new("127.0.0.1", _next_port)
	_crew = []
	_log = []


func after_test() -> void:
	for session: NetSession in _crew:
		session.close()
	_crew = []


func _until(check: Callable, seconds: float = 12.0) -> bool:
	return await _only(_crew, check, seconds)


## Polls only these until the check is true.
func _only(awake: Array[NetSession], check: Callable, seconds: float = 12.0) -> bool:
	var until: int = Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < until:
		for session: NetSession in awake:
			session.poll()
		await get_tree().process_frame
		var done: bool = check.call()
		if done:
			return true
	return false


func _add(player_name: String) -> NetSession:
	var session: NetSession = NetSession.new()
	session.helm_taken.connect(func() -> void: _log.append(player_name + " takes the helm"))
	session.helm_lost.connect(func() -> void: _log.append(player_name + " steps down"))
	session.rejoined.connect(func() -> void: _log.append(player_name + " is back"))
	session.closed.connect(
		func(reason: String) -> void: _log.append("%s closed %s" % [player_name, reason])
	)
	_crew.append(session)
	return session


func _sail(players: int) -> void:
	var names: PackedStringArray = ["Ann", "Bob", "Cid", "Dan"]
	assert_int(_add(names[0]).host(_transport, names[0], 0)).is_equal(OK)
	for slot: int in range(1, players):
		var guest: NetSession = _add(names[slot])
		assert_int(guest.join(_transport, names[slot], slot)).is_equal(OK)
		assert_bool(await _until(func() -> bool: return guest.is_joined())).is_true()
		assert_int(guest.my_slot).is_equal(slot)
	_crew[0].set_sailing(true)
	# Long enough for the guests to know the captain's heart.
	await _until(func() -> bool: return false, 0.5)
	_log.clear()


func _names(session: NetSession) -> PackedStringArray:
	var names: PackedStringArray = PackedStringArray()
	for slot: int in session.player_count():
		names.append(
			str(session.roster[slot]["name"]) + (" (away)" if session.is_away(slot) else "")
		)
	return names


## The game of a player is gone without a word: nothing answers any more on its ports.
func _kill(session: NetSession) -> void:
	session._watch.stop()
	session.peer().close()
	_crew.erase(session)


func _is_one_crew(captain: NetSession, guests: Array[NetSession]) -> bool:
	if not captain.is_host() or captain.player_count() < guests.size() + 1:
		return false
	for guest: NetSession in guests:
		if not guest.is_joined() or guest.is_rejoining() or captain.is_away(guest.my_slot):
			return false
	return true


func test_a_captain_who_leaves_hands_the_helm_to_the_first_guest() -> void:
	await _sail(4)
	var ann: NetSession = _crew[0]
	var bob: NetSession = _crew[1]
	_crew.erase(ann)
	ann.close()
	var from: int = Time.get_ticks_msec()
	var rest: Array[NetSession] = [_crew[1], _crew[2]]
	assert_bool(await _until(func() -> bool: return _is_one_crew(bob, rest))).is_true()
	assert_int(Time.get_ticks_msec() - from).is_less(3000)
	assert_array(_names(bob)).is_equal(["Ann (away)", "Bob", "Cid", "Dan"])
	assert_int(bob.my_slot).is_equal(1)
	assert_int(_crew[1].my_slot).is_equal(2)
	assert_int(_crew[2].my_slot).is_equal(3)
	assert_int(bob.term()).is_equal(2)
	assert_int(_crew[2].term()).is_equal(2)
	# What the new captain sends arrives.
	var states: Array[Dictionary] = []
	_crew[2].voyage_received.connect(func(state: Dictionary) -> void: states.append(state))
	bob.send_voyage({"coins": 3})
	assert_bool(await _until(func() -> bool: return not states.is_empty())).is_true()


func test_a_captain_whose_game_dies_is_replaced_in_a_few_seconds() -> void:
	await _sail(3)
	var bob: NetSession = _crew[1]
	var cid: NetSession = _crew[2]
	_kill(_crew[0])
	var from: int = Time.get_ticks_msec()
	assert_bool(await _until(func() -> bool: return _is_one_crew(bob, [cid]))).is_true()
	assert_int(Time.get_ticks_msec() - from).is_less(7000)
	assert_array(_names(cid)).is_equal(["Ann (away)", "Bob", "Cid"])


## Cid came aboard in the very moment in which the captain's game died and never heard its heart.
func test_who_has_just_come_aboard_finds_the_new_captain_as_fast() -> void:
	await _sail(3)
	var bob: NetSession = _crew[1]
	var cid: NetSession = _crew[2]
	var watch: DoorWatch = cid._watch
	watch._hears_heart = false
	watch._healthy_asks = DoorWatch.HEALTHY_ASKS
	watch._round.forget()
	_kill(_crew[0])
	var from: int = Time.get_ticks_msec()
	assert_bool(await _until(func() -> bool: return _is_one_crew(bob, [cid]))).is_true()
	assert_int(Time.get_ticks_msec() - from).is_less(8000)


func test_two_left_and_then_one() -> void:
	await _sail(3)
	_kill(_crew[0])
	var bob: NetSession = _crew[0]
	var cid: NetSession = _crew[1]
	assert_bool(await _until(func() -> bool: return _is_one_crew(bob, [cid]))).is_true()
	_crew.erase(bob)
	bob.close()
	assert_bool(await _until(func() -> bool: return cid.is_host())).is_true()
	assert_array(_names(cid)).is_equal(["Ann (away)", "Bob (away)", "Cid"])
	assert_int(cid.term()).is_equal(3)


func test_the_next_one_takes_over_when_the_first_is_gone_too() -> void:
	await _sail(4)
	var cid: NetSession = _crew[2]
	var dan: NetSession = _crew[3]
	_kill(_crew[1])
	_kill(_crew[0])
	assert_bool(await _until(func() -> bool: return _is_one_crew(cid, [dan]), 15.0)).is_true()
	assert_array(_names(cid)).is_equal(["Ann (away)", "Bob (away)", "Cid", "Dan"])


## A frozen captain still has a heartbeat: nobody takes the helm, everybody is back afterwards.
func test_a_frozen_captain_keeps_the_helm() -> void:
	await _sail(3)
	var rest: Array[NetSession] = [_crew[1], _crew[2]]
	await _only(rest, func() -> bool: return false, 14.0)
	assert_array(_log).is_empty()
	assert_bool(await _until(func() -> bool: return _is_one_crew(_crew[0], rest))).is_true()
	assert_array(_log).not_contains(["Bob takes the helm", "Cid takes the helm"])


## The old captain's line was dead, its game was not. When it finds the others again there are two
## boats of one crew: the one with fewer people comes to the other.
func test_the_old_captain_joins_the_new_one() -> void:
	await _sail(3)
	var ann: NetSession = _crew[0]
	var rest: Array[NetSession] = [_crew[1], _crew[2]]
	ann._watch.stop()
	var taken: Callable = func() -> bool: return _is_one_crew(rest[0], [rest[1]])
	assert_bool(await _only(rest, taken, 12.0)).is_true()
	var back: Callable = func() -> bool: return _is_one_crew(rest[0], [ann, rest[1]])
	assert_bool(await _until(back, 12.0)).is_true()
	assert_array(_log).contains(["Ann steps down", "Ann is back"])
	assert_array(_names(rest[0])).is_equal(["Ann", "Bob", "Cid"])
	assert_int(ann.my_slot).is_equal(0)


## Two people, two boats: the voyage that never stopped goes on.
func test_with_two_the_old_boat_stays() -> void:
	await _sail(2)
	var ann: NetSession = _crew[0]
	var bob: NetSession = _crew[1]
	ann._watch.stop()
	assert_bool(await _only([bob], func() -> bool: return bob.is_host(), 12.0)).is_true()
	var watch: DoorWatch = ann._watch
	watch._pulse.start(_next_port + EnetTransport.PULSE_OFFSET, watch.will.token, 0, 1)
	var back: Callable = func() -> bool: return _is_one_crew(ann, [bob])
	assert_bool(await _until(back, 12.0)).is_true()
	assert_array(_log).contains(["Bob steps down"])


func test_a_player_who_restarted_finds_the_new_captain() -> void:
	await _sail(3)
	var bob: NetSession = _crew[1]
	var cid: NetSession = _crew[2]
	var record: Dictionary = _crew[0].way_back()
	var identity: String = _crew[0].identity
	assert_int(DoorWatch.doors_of(record).size()).is_equal(2)
	_kill(_crew[0])
	assert_bool(await _until(func() -> bool: return _is_one_crew(bob, [cid]))).is_true()
	var asker: PulseRound = PulseRound.new(str(record["token"]))
	var found: Array[EnetTransport] = []
	var search: Callable = func() -> bool:
		DoorWatch.ask_doors(asker, record)
		var open: EnetTransport = DoorWatch.open_door(asker, record, Time.get_ticks_msec())
		if open != null:
			found.append(open)
		return open != null
	assert_bool(await _until(search)).is_true()
	var again: NetSession = _add("Ann")
	again.identity = identity
	assert_int(again.join(found[0], "Ann", 0)).is_equal(OK)
	assert_bool(await _until(func() -> bool: return again.is_joined())).is_true()
	assert_int(again.my_slot).is_equal(0)
	assert_int(bob.player_count()).is_equal(3)


func test_the_crew_screen_keeps_its_crew_too() -> void:
	await _sail(3)
	_crew[0].set_sailing(false)
	await _until(func() -> bool: return false, 0.3)
	var ann: NetSession = _crew[0]
	_crew.erase(ann)
	ann.close()
	var bob: NetSession = _crew[0]
	var cid: NetSession = _crew[1]
	assert_bool(await _until(func() -> bool: return _is_one_crew(bob, [cid]))).is_true()
	assert_array(_names(bob)).is_equal(["Bob", "Cid"])


func test_a_will_is_checked() -> void:
	assert_object(CrewWill.read(var_to_bytes("no"))).is_null()
	assert_object(CrewWill.read(var_to_bytes({"term": 1, "seats": []}))).is_null()
	var odd: CrewWill = CrewWill.read(
		var_to_bytes({"term": 2, "seats": [{"name": 5, "door": "x"}, 7, {}, {}, {}, {}]})
	)
	assert_int(odd.seats.size()).is_less_equal(CrewRoster.MAX_SEATS)
	assert_str(odd.name_at(0)).is_equal("?")
	assert_int(odd.slot_of_key("")).is_equal(-1)


func test_a_heart_answers_only_its_own_crew() -> void:
	var pulse: Pulse = Pulse.new()
	_next_port = EnetTransport.free_port()
	assert_bool(pulse.start(_next_port + EnetTransport.PULSE_OFFSET, "ours", 2, 3)).is_true()
	pulse.beat(4)
	var ours: PulseRound = PulseRound.new("ours")
	var theirs: PulseRound = PulseRound.new("theirs")
	ours.ask("127.0.0.1", _next_port)
	theirs.ask("127.0.0.1", _next_port)
	await get_tree().create_timer(0.3).timeout
	var now: int = Time.get_ticks_msec()
	ours.listen(now)
	theirs.listen(now)
	assert_dict(theirs.best(now)).is_empty()
	var found: Dictionary = ours.best(now)
	assert_int(VoyageState.number(found, "door")).is_equal(2)
	assert_int(VoyageState.number(found, "term")).is_equal(3)
	assert_int(VoyageState.number(found, "here")).is_equal(4)
	pulse.stop()
	assert_bool(pulse.is_running()).is_false()
	assert_dict(Pulse.read_answer(PackedByteArray([1, 2]), "ours")).is_empty()


func test_which_of_two_boats_stays() -> void:
	var old: Dictionary = {"here": 2, "term": 1, "door": 0}
	var new: Dictionary = {"here": 2, "term": 2, "door": 1}
	assert_bool(PulseRound.is_better(old, new)).is_true()
	assert_bool(PulseRound.is_better(new, old)).is_false()
	new["here"] = 3
	assert_bool(PulseRound.is_better(new, old)).is_true()
	assert_bool(PulseRound.is_better(new, new)).is_false()
