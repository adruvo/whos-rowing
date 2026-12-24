extends GdUnitTestSuite
## What ENet does to a crew when a machine stands still or its frames get long: LinkWatch,
## CrewLines and NetTransport against real sockets, with a line in between that loses the worst
## datagram on purpose (LossyRelay).

const LossyRelay: GDScript = preload("res://tools/lossy_relay.gd")
## How long a machine stands still here (s). The relay takes 4 s of silence for that.
const FREEZE: float = 4.6

static var _next_port: int = 0

var _host: NetSession
var _guest: NetSession
var _relay: LossyRelay
var _pictures: int = 0
var _news_at: int = 0


func before_test() -> void:
	_next_port = EnetTransport.free_port()
	_host = NetSession.new()
	_guest = NetSession.new()
	_relay = LossyRelay.new(_next_port + 1, _next_port, 0.0)
	_pictures = 0
	_news_at = 0
	_guest.snapshot_received.connect(func(_bytes: PackedByteArray) -> void: _pictures += 1)
	_guest.voyage_received.connect(
		func(_state: Dictionary) -> void: _news_at = Time.get_ticks_msec()
	)
	assert_int(_host.host(EnetTransport.new("127.0.0.1", _next_port), "Host", 0)).is_equal(OK)
	assert_int(_guest.join(EnetTransport.new("127.0.0.1", _next_port + 1), "Ann", 1)).is_equal(OK)
	_run(func() -> bool: return _guest.is_joined(), 5.0)
	assert_bool(_guest.is_joined()).is_true()
	_host.set_sailing(true)


func after_test() -> void:
	_guest.close()
	_relay.step()
	_host.close()
	_relay.close()


## Both machines run, without the scene tree: only the time that is spent here passes.
func _run(is_over: Callable, seconds: float, frame_msec: int = 5) -> void:
	var until: int = Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < until:
		_turn(true, true)
		var done: bool = is_over.call()
		if done:
			return
		OS.delay_msec(frame_msec)


func _turn(host_runs: bool, guest_runs: bool) -> void:
	if host_runs:
		_host.poll()
	_relay.step()
	if guest_runs:
		_guest.poll()
	_relay.step()


func _never() -> bool:
	return false


func _throttle() -> int:
	var enet: ENetMultiplayerPeer = _host.peer()
	var line: ENetPacketPeer = enet.host.get_peers()[0]
	return roundi(line.get_statistic(ENetPacketPeer.PEER_PACKET_THROTTLE))


## A guest saw no picture for a second or more after a leg was built: every frame was longer than
## the one before, so ENet took the line for a bad one and threw the snapshots away.
func test_long_frames_do_not_make_enet_throw_pictures_away() -> void:
	_run(_never, 1.5, 2)
	for frame: int in 60:
		_host.send_call(CallDefs.Call.ROW)
		_turn(true, true)
		OS.delay_msec(2 + frame)
	assert_int(_throttle()).is_equal(ENetPacketPeer.PACKET_THROTTLE_SCALE)
	_run(_never, 0.3)
	_pictures = 0
	for picture: int in 40:
		_host.send_snapshot(PackedByteArray([picture]))
		_run(_never, 0.01)
	_run(func() -> bool: return _pictures == 40, 2.0)
	assert_int(_pictures).is_equal(40)


## The news of the next leg after the captain's machine stood still, and that very datagram gets
## lost. It came 9 to 20 s later: ENet measured the freeze and waited that long to repeat it.
func test_lost_news_after_a_freeze_comes_again_at_once() -> void:
	_run(_never, 0.5)
	_relay.loses_news = true
	# Something is on its way when it happens, and its answer waits for the whole freeze.
	_host.send_call(CallDefs.Call.ROW)
	_turn(true, false)
	var until: int = Time.get_ticks_msec() + int(FREEZE * 1000.0)
	while Time.get_ticks_msec() < until:
		_guest.send_command(NetSession.Command.READY, "1")
		_turn(false, true)
		OS.delay_msec(20)
	var sent_at: int = Time.get_ticks_msec()
	_turn(true, true)
	_host.send_voyage({"filling": "x".repeat(1200)})
	_run(func() -> bool: return _news_at > 0, 8.0)
	assert_int(_relay.lost_news).is_equal(1)
	assert_int(_news_at - sent_at).is_between(0, 2500)


## The mailbox of a machine that stands still holds 64 KB. Snapshots filled it in 15 s and the
## news that the seat is lost no longer fitted in.
func test_a_quiet_guest_is_not_buried_in_pictures() -> void:
	var is_quiet: Array[bool] = [false]
	_host.seat_quiet.connect(func(_slot: int) -> void: is_quiet[0] = true)
	var until: int = Time.get_ticks_msec() + 9000
	while not is_quiet[0] and Time.get_ticks_msec() < until:
		_turn(true, false)
		OS.delay_msec(10)
	assert_bool(is_quiet[0]).is_true()
	var before: int = _host.traffic().x
	var picture: PackedByteArray = PackedByteArray()
	picture.resize(300)
	for sent: int in 90:
		_host.send_snapshot(picture)
		_turn(true, false)
		OS.delay_msec(10)
	assert_int(_host.traffic().x - before).is_less(picture.size() * 3)
	# Somebody who is heard again gets everything at once.
	_host.seat_heard.connect(func(_slot: int) -> void: is_quiet[0] = false)
	_run(func() -> bool: return not is_quiet[0], 2.0)
	assert_bool(is_quiet[0]).is_false()
	_run(_never, 0.2)
	_pictures = 0
	for sent: int in 20:
		_host.send_snapshot(picture)
		_run(_never, 0.01)
	_run(func() -> bool: return _pictures >= 20, 1.0)
	assert_int(_pictures).is_equal(20)


## Who stood still longer than the host waits has no seat any more, whatever the mailbox says. A
## shorter time is no silence of the others.
func test_a_guest_knows_that_it_was_away_too_long() -> void:
	var watch: LinkWatch = LinkWatch.new()
	watch.lost_msec = 12000
	watch.given_up_msec = LinkWatch.HOST_LOST_MSEC
	watch.start(1, 1000)
	assert_array(Array(watch.step(1000))).is_empty()
	assert_array(Array(watch.step(1000 + LinkWatch.HOST_LOST_MSEC - 1))).is_empty()
	watch.hear(1, 40000)
	watch.step(40000)
	assert_array(Array(watch.step(40000 + LinkWatch.HOST_LOST_MSEC))).is_equal([1])
	# The host itself never gives up anybody because of its own sleep.
	var captain: LinkWatch = LinkWatch.new()
	captain.lost_msec = LinkWatch.HOST_LOST_MSEC
	captain.start(7, 0)
	captain.step(0)
	assert_array(Array(captain.step(90000))).is_empty()
