extends SceneTree
## Director of the crew trouble test: starts the real processes of tools/net_trouble.gd in
## the right order and checks how each one ended. Exit code 0 = everything went as it
## should. Logs in out/trouble_<role>.log.
##
## Arguments: round trip ms, jitter ms, loss percent, port, river (from 0).

const ROLE_SECONDS: float = 170.0

var _pids: Dictionary[String, int] = {}
var _options: PackedStringArray = PackedStringArray()
var _problems: PackedStringArray = PackedStringArray()


func _init() -> void:
	var arguments: PackedStringArray = OS.get_cmdline_user_args()
	var names: PackedStringArray = ["--delay", "--jitter", "--loss", "--port", "--river"]
	for index: int in names.size():
		var value: String = arguments[index].replace('"', "") if arguments.size() > index else ""
		if names[index] == "--port" and value.is_empty():
			value = "24733"
		if not value.is_empty():
			_options.append("%s=%s" % [names[index], value])
	_direct()


func _direct() -> void:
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
	for role: String in _pids:
		# Only processes this test started itself.
		if OS.is_process_running(_pids[role]):
			OS.kill(_pids[role])
		for line: String in _log(role).split("\n"):
			if line.contains("TROUBLE ") or line.contains("FAIL") or line.contains("SCRIPT ERROR"):
				print(line.strip_edges())
			if line.contains("SCRIPT ERROR"):
				_problems.append("script error in %s" % role)
	for problem: String in _problems:
		printerr("NET TROUBLE FAIL: " + problem)
	if _problems.is_empty():
		print("NET TROUBLE OK (%s)" % " ".join(_options))
	quit(1 if not _problems.is_empty() else 0)


func _log_path(role: String) -> String:
	return ProjectSettings.globalize_path("res://out/trouble_%s.log" % role)


func _start(role: String) -> void:
	if FileAccess.file_exists(_log_path(role)):
		DirAccess.remove_absolute(_log_path(role))
	var line: PackedStringArray = ["--headless", "--path", ProjectSettings.globalize_path("res://")]
	line.append_array(["--log-file", _log_path(role), "--", "--trouble=" + role, "--speed=1"])
	line.append_array(_options)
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


func _gone(role: String) -> void:
	var until: int = Time.get_ticks_msec() + int(ROLE_SECONDS * 1000.0)
	while OS.is_process_running(_pids[role]) and Time.get_ticks_msec() < until:
		await create_timer(0.2).timeout
