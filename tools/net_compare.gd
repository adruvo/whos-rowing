extends SceneTree
## Compares what the host and the guest of tools\net_test.cmd saw (out/host/track.csv and
## out/client/track.csv): the guest must have received the host's boat positions exactly,
## shown the boat close to where the host showed it at the same moment, and both must
## have reached the end of the voyage. Exit code 0 = the two instances agree.

## The codec keeps the boat position as two floats, so a received snapshot matches the
## host's to the printed millimeter.
const RECEIVED_TOLERANCE: float = 0.002
## What the guest draws lags by the snapshot interval and the wire: at most a meter at
## real time. The test may run the game faster (first argument), which scales the lag.
const SHOWN_TOLERANCE: float = 1.0
const MIN_COMMON_SAMPLES: int = 20


func _init() -> void:
	var host: Array[PackedFloat64Array] = _read("res://out/host/track.csv")
	var client: Array[PackedFloat64Array] = _read("res://out/client/track.csv")
	if host.is_empty() or client.is_empty():
		printerr("NET COMPARE FAIL: missing track files, run tools\\net_test.cmd")
		quit(1)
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
	var worst_shown: float = 0.0
	var total_shown: float = 0.0
	var compared: int = 0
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
		var span: float = maxf(after[0] - before[0], 1.0)
		var weight: float = clampf((row[0] - before[0]) / span, 0.0, 1.0)
		var host_shown: Vector2 = Vector2(before[6], before[7]).lerp(
			Vector2(after[6], after[7]), weight
		)
		var apart: float = host_shown.distance_to(Vector2(row[6], row[7]))
		worst_shown = maxf(worst_shown, apart)
		total_shown += apart
		compared += 1
	var host_last: PackedFloat64Array = host[host.size() - 1]
	var client_last: PackedFloat64Array = client[client.size() - 1]
	print(
		(
			"NET COMPARE: host samples=%d guest samples=%d same tick=%d"
			% [host.size(), client.size(), common]
		)
	)
	print("NET COMPARE: received boat position, worst difference %.4f m" % worst_received)
	print(
		(
			"NET COMPARE: shown boat position at the same moment, average %.3f m, worst %.3f m (%d)"
			% [total_shown / maxf(float(compared), 1.0), worst_shown, compared]
		)
	)
	print(
		(
			"NET COMPARE: last leg host=%d guest=%d, last phase host=%d guest=%d"
			% [int(host_last[1]), int(client_last[1]), int(host_last[5]), int(client_last[5])]
		)
	)
	var failures: PackedStringArray = PackedStringArray()
	if common < MIN_COMMON_SAMPLES:
		failures.append("too few snapshots seen by both (%d)" % common)
	if worst_received > RECEIVED_TOLERANCE:
		failures.append("received positions differ by %.4f m" % worst_received)
	if compared < MIN_COMMON_SAMPLES:
		failures.append("too few moments to compare (%d)" % compared)
	var arguments: PackedStringArray = OS.get_cmdline_user_args()
	var speed: float = maxf(arguments[0].to_float(), 1.0) if arguments.size() > 0 else 1.0
	if worst_shown > SHOWN_TOLERANCE * speed:
		failures.append("shown positions differ by %.3f m" % worst_shown)
	if int(host_last[1]) != int(client_last[1]):
		failures.append("the instances ended on different legs")
	if int(host_last[5]) != LegSim.Phase.DONE or int(client_last[5]) != LegSim.Phase.DONE:
		failures.append("the last leg did not finish on both instances")
	if failures.is_empty():
		print("NET COMPARE OK")
		quit(0)
		return
	for failure: String in failures:
		printerr("NET COMPARE FAIL: " + failure)
	quit(1)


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
