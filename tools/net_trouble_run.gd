extends SceneTree
## Director of the crew trouble test: starts the real processes of tools/net_trouble.gd in
## the right order and checks how each one ended. Exit code 0 = everything went as it
## should. Logs in out/trouble_<role>.log.
## After them the second act: a crew of four in which machines stand still for seconds and lines
## break (tools/net_stalls.gd). Logs in out/stalls_<role>.log.
##
## The third act: the captain's process dies or its player leaves (tools/net_handover.gd), and then
## the next captain's, too. Logs in out/handover_<role>.log.
##
## Arguments: round trip ms, jitter ms, loss percent, port, river (from 0), "trouble", "stalls" or
## "handover" for one act only, and for the last one the moments and the crews, comma separated.

const LossyRelay: GDScript = preload("res://tools/lossy_relay.gd")

const ROLE_SECONDS: float = 170.0
const STALLS_SECONDS: float = 480.0
const CREW: PackedStringArray = ["host", "guest1", "guest2", "guest3"]
## How often PLAN of net_stalls.gd really takes a line away: a captain who stands still for 16 s,
## the cut, a guest frozen for 34 s. Everything shorter must not cost anybody the connection.
const LINES_LOST: Dictionary[String, int] = {"guest1": 2, "guest2": 1, "guest3": 2}
const MOMENTS: PackedStringArray = ["dock", "river", "yard", "join", "leave", "close"]
const HANDOVER_SECONDS: float = 150.0
## So long may a crew be without a captain that rows on: after a goodbye, and after a crash that
## nobody announced.
const LEFT_MSEC: int = 6000
const DEAD_MSEC: int = 10000
## The boat may begin a little before the place it was at, no more.
const LOST_METERS: float = 14.0
## What the engine says when something is sent to a peer that is gone.
const SENT_TO_THE_GONE: PackedStringArray = ["Unable to send packet", "Invalid target peer"]

var _pids: Dictionary[String, int] = {}
var _options: PackedStringArray = PackedStringArray()
var _problems: PackedStringArray = PackedStringArray()
## The act that runs, also the start of its log files.
var _act: String = "trouble"
var _more: PackedStringArray = PackedStringArray()
## Options of one role only.
var _extra: PackedStringArray = PackedStringArray()


func _init() -> void:
	var arguments: PackedStringArray = OS.get_cmdline_user_args()
	var names: PackedStringArray = ["--delay", "--jitter", "--loss", "--port", "--river"]
	for index: int in names.size():
		var value: String = arguments[index].replace('"', "") if arguments.size() > index else ""
		if names[index] == "--port" and value.is_empty():
			value = "24733"
		if not value.is_empty():
			_options.append("%s=%s" % [names[index], value])
	for argument: String in arguments.slice(names.size()):
		_more.append(argument.replace('"', ""))
	_more.resize(3)
	_direct(_more[0])


func _direct(only: String) -> void:
	if only.is_empty() or only == "trouble":
		await _direct_trouble()
	if only.is_empty() or only == "stalls":
		_pids.clear()
		_act = "stalls"
		await _direct_stalls()
	if only.is_empty() or only == "handover":
		_act = "handover"
		var moments: PackedStringArray = _more[1].split(",", false)
		var crews: PackedStringArray = _more[2].split(",", false)
		for moment: String in moments if not moments.is_empty() else PackedStringArray(["river"]):
			for crew: String in crews if not crews.is_empty() else PackedStringArray(["4"]):
				await _direct_handover(moment, crew.to_int())
	for problem: String in _problems:
		printerr("NET TROUBLE FAIL: " + problem)
	if _problems.is_empty():
		print("NET TROUBLE OK (%s)" % " ".join(_options))
	quit(1 if not _problems.is_empty() else 0)


## The guests reach the host through a relay that really loses datagrams, above all the news that
## follows a freeze of the captain.
func _direct_stalls() -> void:
	var port: int = _number_of("--port")
	var relay: LossyRelay = LossyRelay.new(port + 1, port, 0.01)
	relay.loses_news = true
	process_frame.connect(relay.step)
	for role: String in CREW:
		_start(role, port if role == "host" else port + 1)
	for role: String in CREW:
		await _gone(role, STALLS_SECONDS)
		if not _log(role).contains("AUTOPLAY OK (%s)" % role):
			_problems.append("%s failed, see out/stalls_%s.log" % [role, role])
	process_frame.disconnect(relay.step)
	relay.close()
	_clean_up(["STALLS ", "END ", "NET ", "FAIL"])
	print("STALLS line: %d datagrams lost, %d with news" % [relay.lost, relay.lost_news])
	if relay.lost_news == 0:
		_problems.append("no news was lost, so nothing was proven about it")
	var truth: PackedStringArray = _ends("host")
	for role: String in LINES_LOST:
		var lost: int = _log(role).count("lost the line")
		if lost > LINES_LOST[role]:
			_problems.append("%s lost the line %d times" % [role, lost])
		if _ends(role) != truth or truth.is_empty():
			_problems.append("%s saw other coins, parts or crates than the host" % role)


## What a machine knew at the end of every leg.
func _ends(role: String) -> PackedStringArray:
	var found: PackedStringArray = PackedStringArray()
	for line: String in _log(role).split("\n"):
		if line.begins_with("END "):
			found.append(line.strip_edges())
	return found


## One crew, one moment: the captain goes, comes back as a guest, the second captain goes.
func _direct_handover(moment: String, crew: int) -> void:
	_pids.clear()
	_extra = ["--moment=%s" % moment, "--crew=%d" % crew]
	var title: String = "%s, %d players" % [moment, crew]
	var roles: PackedStringArray = ["ann", "bob", "cid", "dan"]
	var late: String = roles[crew - 1] if moment == "join" and crew > 2 else ""
	var problems: int = _problems.size()
	for index: int in crew:
		if roles[index] == late:
			continue
		# One after the other: bob has to be the first guest, the next captain.
		if index > 1 and not await _line(roles[index - 1], "aboard"):
			break
		_start(roles[index])
	if not late.is_empty() and await _line("ann", "the door is open"):
		_start(late)
	var first: int = -1
	var second: int = -1
	if await _line("ann", ": gone"):
		first = await _without_captain("ann", roles.slice(1, crew))
		await _gone("ann")
		_start("annback")
		if await _line("bob", ": gone"):
			var left: PackedStringArray = roles.slice(2, crew)
			left.append("annback")
			second = await _without_captain("bob", left)
	for role: String in _pids:
		await _gone(role, HANDOVER_SECONDS)
		var dies: bool = role == "bob" or (role == "ann" and moment not in ["leave", "close"])
		if not dies and not _log(role).contains("AUTOPLAY OK (%s)" % role):
			_problems.append("%s: %s failed" % [title, role])
		elif not dies and OS.get_process_exit_code(_pids[role]) != 0:
			_problems.append("%s: %s fell over on its way out" % [title, role])
	if first > (LEFT_MSEC if moment in ["leave", "close"] else DEAD_MSEC) or second > DEAD_MSEC:
		_problems.append("%s: %d and %d ms without a captain" % [title, first, second])
	_clean_up(["FAIL"])
	print(
		(
			"HANDOVER %s: everybody goes on after %.1f s, after the second captain %.1f s%s"
			% [
				title,
				float(first) / 1000.0,
				float(second) / 1000.0,
				"" if problems == _problems.size() else " - FAILED"
			]
		)
	)


## Until all of these saw the voyage move again: milliseconds since that role was gone.
func _without_captain(who: String, others: PackedStringArray) -> int:
	var from: PackedStringArray = _marked(who, ": gone")
	var before: PackedStringArray = _marked(who, "before:")
	var last: int = 0
	for role: String in others:
		if not await _count_line(role, "after:", 2 if who == "bob" and role != "annback" else 1):
			return -1
		var after: PackedStringArray = _marked(role, "after:")
		last = maxi(last, after[0].to_int() - from[0].to_int())
		_compare(who, role, before[1], after[1])
	return last


## The voyage goes on where it was: the same leg, coins and parts, the boat and its load.
func _compare(who: String, role: String, before: String, after: String) -> void:
	for word: String in ["phase", "leg", "coins", "tinker"]:
		if _value(before, word) != _value(after, word):
			_problems.append(
				"%s sees another %s than %s: %s | %s" % [role, word, who, before, after]
			)
	if _value(before, "phase") > 0.0:
		# In the boatyard the new captain shows the dock of the next leg behind the panel.
		return
	if _value(before, "y") - _value(after, "y") > LOST_METERS:
		_problems.append("%s: the boat lost its way: %s | %s" % [role, before, after])
	if not is_equal_approx(_value(before, "crates"), _value(after, "crates")):
		_problems.append("%s: crates came or went: %s | %s" % [role, before, after])
	# At the dock the crew goes on loading while nobody is captain, so there it may only be more.
	var more: float = _value(after, "aboard") - _value(before, "aboard")
	if more < -1.0 or (more > 1.0 and _value(before, "docked") < 1.0):
		_problems.append("%s: the cargo changed: %s | %s" % [role, before, after])


static func _value(line: String, word: String) -> float:
	var words: PackedStringArray = line.split(" ", false)
	return words[words.find(word) + 1].to_float() if words.has(word) else -1.0


## The clock and the text of the last line of a role with this text.
func _marked(role: String, text: String) -> PackedStringArray:
	var found: PackedStringArray = ["0", ""]
	for line: String in _log(role).split("\n"):
		if line.begins_with("HANDOVER") and line.contains(text):
			found = [line.get_slice("@", 1).get_slice(":", 0), line]
	return found


func _count_line(role: String, text: String, count: int) -> bool:
	var until: int = Time.get_ticks_msec() + int(HANDOVER_SECONDS * 1000.0)
	while Time.get_ticks_msec() < until and not _log(role).contains("AUTOPLAY FAIL"):
		if _log(role).count(text) >= count:
			return true
		await create_timer(0.2).timeout
	_problems.append("%s never said for the %d. time: %s" % [role, count, text])
	return false


func _direct_trouble() -> void:
	_start("host")
	_start("crash")
	if await _line("crash", "dying now"):
		await _gone("crash")
		if await _line("host", "guest 1 gone"):
			_start("return")
			if await _line("host", "guest 1 is back"):
				_start("late")
				if await _line("host", "late guest came back"):
					_start("old")
					_start("rude")
	for role: String in ["old", "rude", "host", "return", "late"]:
		if not _pids.has(role):
			_problems.append("%s never started" % role)
			continue
		await _gone(role)
		if not _log(role).contains("AUTOPLAY OK (%s)" % role):
			_problems.append("%s failed, see out/trouble_%s.log" % [role, role])
	_clean_up(["TROUBLE ", "FAIL"])


## Ends what is left of an act and tells what its logs say.
func _clean_up(worth_telling: PackedStringArray) -> void:
	for role: String in _pids:
		# Only processes this test started itself.
		if OS.is_process_running(_pids[role]):
			OS.kill(_pids[role])
		var log: String = _log(role)
		for line: String in log.split("\n"):
			for word: String in worth_telling:
				if line.contains(word):
					print(line.strip_edges())
					break
		if log.contains("SCRIPT ERROR"):
			_problems.append("script error in %s" % role)
		for words: String in SENT_TO_THE_GONE:
			if log.contains(words):
				_problems.append("%s sent something to a peer that was gone" % role)


func _log_path(role: String) -> String:
	return ProjectSettings.globalize_path("res://out/%s_%s.log" % [_act, role])


func _number_of(option: String) -> int:
	return DevTools.argument(_options, option).to_int()


## port: another one than the options say, 0 for that one.
func _start(role: String, port: int = 0) -> void:
	if FileAccess.file_exists(_log_path(role)):
		DirAccess.remove_absolute(_log_path(role))
	var eyes: bool = OS.get_environment("EYES").split(",").has(role)
	var line: PackedStringArray = ["--headless"]
	if eyes:
		line = ["--resolution", "1280x720"]
	line.append_array(["--path", ProjectSettings.globalize_path("res://")])
	line.append_array(["--log-file", _log_path(role), "--", "--%s=%s" % [_act, role], "--speed=1"])
	if _act == "stalls":
		line.append("--out=_stalls")
	line.append_array(_extra)
	if eyes:
		line.append("--eyes")
	for option: String in _options:
		line.append("--port=%d" % port if port > 0 and option.begins_with("--port=") else option)
	_pids[role] = OS.create_process(OS.get_executable_path(), line)


func _log(role: String) -> String:
	return FileAccess.get_file_as_string(_log_path(role))


## Waits until a role wrote a line. Returns false when it ended or took too long.
func _line(role: String, text: String) -> bool:
	var until: int = Time.get_ticks_msec() + int(ROLE_SECONDS * 1000.0)
	while Time.get_ticks_msec() < until:
		if _log(role).contains(text):
			return true
		if _log(role).contains("AUTOPLAY FAIL"):
			break
		await create_timer(0.2).timeout
	_problems.append("%s never said: %s" % [role, text])
	return false


func _gone(role: String, seconds: float = ROLE_SECONDS) -> void:
	var until: int = Time.get_ticks_msec() + int(seconds * 1000.0)
	while OS.is_process_running(_pids[role]) and Time.get_ticks_msec() < until:
		await create_timer(0.2).timeout
