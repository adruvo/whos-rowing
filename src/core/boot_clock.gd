class_name BootClock
extends RefCounted
## Notes how long after the start of the process a step of the start was done, so
## tools/hitches.gd can say where the time goes. A release build prints the list when it is
## started with "-- --boot-clock". Costs nothing worth measuring.

static var _marks: PackedStringArray = PackedStringArray()


static func mark(step: String) -> void:
	_marks.append("%5d ms  %s" % [Time.get_ticks_msec(), step])
	if OS.get_cmdline_user_args().has("--boot-clock"):
		print("BOOT " + _marks[_marks.size() - 1])


static func report() -> PackedStringArray:
	return _marks
