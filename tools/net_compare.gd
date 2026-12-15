extends SceneTree
## Compares what the host and the guests of tools\net_test.cmd saw (out/host/track.csv and
## out/guestN/track.csv): a guest must have received the host's boat positions exactly,
## shown the boat close to where the host showed it at the same moment, and all must have
## reached the end of the voyage. Exit code 0 = the instances agree.
## Arguments: guests, simulated round trip in ms, jitter in ms.

## The codec keeps the boat position as two floats, so a received snapshot matches the
## host's to the printed millimeter.
const RECEIVED_TOLERANCE: float = 0.002
## A guest shows the boat a little in the past: half the round trip plus the playback
## delay. At this speed (the fastest water plus hard rowing) that may be so many meters.
const FAST_BOAT: float = 7.5
const PLAYBACK_SECONDS: float = 0.2
const MIN_COMMON_SAMPLES: int = 20
## The host writes a row every 30 ms. A longer hole is a screenshot that stopped it (netplay
## leaves those moments out): what it showed in between is unknown, so it is not compared.
const HOST_HOLE_MSEC: float = 250.0

var _failures: PackedStringArray = PackedStringArray()


func _init() -> void:
	var arguments: PackedStringArray = OS.get_cmdline_user_args()
	var guests: int = maxi(arguments[0].to_int(), 1) if arguments.size() > 0 else 1
	var round_trip: float = arguments[1].to_float() if arguments.size() > 1 else 0.0
	var jitter: float = arguments[2].to_float() if arguments.size() > 2 else 0.0
	var behind: float = PLAYBACK_SECONDS + (round_trip * 0.5 + jitter * 3.0) / 1000.0
	var host: Array[PackedFloat64Array] = _read("res://out/host/track.csv")
	for guest: int in range(1, guests + 1):
		_compare(host, "guest%d" % guest, behind * FAST_BOAT)
	if _failures.is_empty():
		print("NET COMPARE OK")
		quit(0)
		return
	for failure: String in _failures:
		printerr("NET COMPARE FAIL: " + failure)
	quit(1)


func _compare(host: Array[PackedFloat64Array], role: String, tolerance: float) -> void:
	var client: Array[PackedFloat64Array] = _read("res://out/%s/track.csv" % role)
	if host.is_empty() or client.is_empty():
		_failures.append("%s: missing track files, run tools\\net_test.cmd" % role)
		return
	# Snapshots by (leg, tick) as the host had them.
	var by_tick: Dictionary[int, Vector2] = {}
	for row: PackedFloat64Array in host:
		by_tick[int(row[1]) * 1000000 + int(row[2])] = Vector2(row[3], row[4])
	var common: int = 0
	var worst_received: float = 0.0
	for row: PackedFloat64Array in client:
		var key: int = int(row[1]) * 1000000 + int(row[2])
		if by_tick.has(key):
			common += 1
			worst_received = maxf(worst_received, by_tick[key].distance_to(Vector2(row[3], row[4])))
	# What each instance had on screen at the same wall clock time.
	var apart: PackedFloat32Array = PackedFloat32Array()
	var cursor: int = 0
	for row: PackedFloat64Array in client:
		while cursor + 1 < host.size() and host[cursor + 1][0] <= row[0]:
			cursor += 1
		if cursor + 1 >= host.size() or host[cursor][0] > row[0]:
			continue
		var before: PackedFloat64Array = host[cursor]
		var after: PackedFloat64Array = host[cursor + 1]
		if int(before[1]) != int(row[1]) or int(after[1]) != int(row[1]):
			continue
		if int(before[5]) != LegSim.Phase.RIVER or int(row[5]) != LegSim.Phase.RIVER:
			continue
		if after[0] - before[0] > HOST_HOLE_MSEC:
			continue
		var span: float = maxf(after[0] - before[0], 1.0)
		var weight: float = clampf((row[0] - before[0]) / span, 0.0, 1.0)
		var host_shown: Vector2 = Vector2(before[6], before[7]).lerp(
			Vector2(after[6], after[7]), weight
		)
		apart.append(host_shown.distance_to(Vector2(row[6], row[7])))
	var total: float = 0.0
	for distance: float in apart:
		total += distance
	var sorted: Array = Array(apart)
	sorted.sort()
	var worst: float = sorted[sorted.size() - 1] if not sorted.is_empty() else 0.0
	var host_last: PackedFloat64Array = host[host.size() - 1]
	var client_last: PackedFloat64Array = client[client.size() - 1]
	print(
		(
			"NET COMPARE %s: %d common snapshots differ by %.4f m at most"
			% [role, common, worst_received]
		)
	)
	print(
		(
			"NET COMPARE %s: boat on screen at the same moment %.2f m apart, worst %.2f m of %.2f"
			% [role, total / maxf(float(apart.size()), 1.0), worst, tolerance]
		)
	)
	if common < MIN_COMMON_SAMPLES or apart.size() < MIN_COMMON_SAMPLES:
		_failures.append("%s: too few moments to compare (%d, %d)" % [role, common, apart.size()])
	if worst_received > RECEIVED_TOLERANCE:
		_failures.append("%s: received positions differ by %.4f m" % [role, worst_received])
	if worst > tolerance:
		_failures.append("%s: shown positions differ by %.3f m" % [role, worst])
	if int(host_last[1]) != int(client_last[1]):
		_failures.append("%s: the instances ended on different legs" % role)
	if int(host_last[5]) != LegSim.Phase.DONE or int(client_last[5]) != LegSim.Phase.DONE:
		_failures.append("%s: the last leg did not finish on both instances" % role)


func _read(path: String) -> Array[PackedFloat64Array]:
	var rows: Array[PackedFloat64Array] = []
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		return rows
	while not file.eof_reached():
		var cells: PackedStringArray = file.get_line().split(",")
		if cells.size() < 8:
			continue
		var row: PackedFloat64Array = PackedFloat64Array()
		for cell: String in cells:
			row.append(cell.to_float())
		rows.append(row)
	return rows
