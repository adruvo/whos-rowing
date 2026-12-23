extends SceneTree
## Director of the crew trouble test: starts the real processes of tools/net_trouble.gd in
## the right order and checks how each one ended. Exit code 0 = everything went as it
## should. Logs in out/trouble_<role>.log.
## After them the second act: a crew of four in which machines stand still for seconds and lines
## break (tools/net_stalls.gd). Logs in out/stalls_<role>.log.
##
## Arguments: round trip ms, jitter ms, loss percent, port, river (from 0), "trouble" or "stalls"
## for one act only.

const LossyRelay: GDScript = preload("res://tools/lossy_relay.gd")

const ROLE_SECONDS: float = 170.0
const STALLS_SECONDS: float = 480.0
const CREW: PackedStringArray = ["host", "guest1", "guest2", "guest3"]
## How often PLAN of net_stalls.gd really takes a line away: a captain who stands still for 16 s,
## the cut, a guest frozen for 34 s. Everything shorter must not cost anybody the connection.
const LINES_LOST: Dictionary[String, int] = {"guest1": 2, "guest2": 1, "guest3": 2}
## What the engine says when something is sent to a peer that is gone.
const SENT_TO_THE_GONE: PackedStringArray = ["Unable to send packet", "Invalid target peer"]

var _pids: Dictionary[String, int] = {}
var _options: PackedStringArray = PackedStringArray()
var _problems: PackedStringArray = PackedStringArray()
## The act that runs, also the start of its log files.
var _act: String = "trouble"


func _init() -> void:
	var arguments: PackedStringArray = OS.get_cmdline_user_args()
	var names: PackedStringArray = ["--delay", "--jitter", "--loss", "--port", "--river"]
	for index: int in names.size():
		var value: String = arguments[index].replace('"', "") if arguments.size() > index else ""
		if names[index] == "--port" and value.is_empty():
			value = "24733"
		if not value.is_empty():
			_options.append("%s=%s" % [names[index], value])
	_direct(arguments[names.size()] if arguments.size() > names.size() else "")


func _direct(only: String) -> void:
	if only != "stalls":
		await _direct_trouble()
	if only != "trouble":
		_pids.clear()
		_act = "stalls"
		await _direct_stalls()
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
	var line: PackedStringArray = ["--headless", "--path", ProjectSettings.globalize_path("res://")]
	line.append_array(["--log-file", _log_path(role), "--", "--%s=%s" % [_act, role], "--speed=1"])
	if _act == "stalls":
		line.append("--out=_stalls")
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
