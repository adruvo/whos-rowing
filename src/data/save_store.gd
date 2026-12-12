class_name SaveStore
extends RefCounted
## Reads and writes one JSON save file safely.
##
## Write: temp file, keep the previous file as .bak, then rename temp over the target.
## Read: main file, else .bak, else defaults. A broken main file is kept as .corrupt.

enum Status { NEW, OK, MIGRATED, RECOVERED_FROM_BACKUP, RESET_CORRUPT, RESET_NEWER_VERSION }

var path: String
var last_status: Status = Status.NEW


func _init(save_path: String) -> void:
	path = save_path


func backup_path() -> String:
	return path + ".bak"


func temp_path() -> String:
	return path + ".tmp"


func corrupt_path() -> String:
	return path + ".corrupt"


func newer_path() -> String:
	return path + ".newer"


## Always returns usable data at the current version. Check last_status for what happened.
func load_data() -> Dictionary:
	var main_exists: bool = FileAccess.file_exists(path)
	if not main_exists and not FileAccess.file_exists(backup_path()):
		last_status = Status.NEW
		return SaveMigrations.defaults()

	var main: Dictionary = _read(path) if main_exists else {}
	if not main.is_empty():
		if SaveMigrations.can_migrate(main):
			var migrated: bool = SaveMigrations.version_of(main) < SaveMigrations.CURRENT_VERSION
			last_status = Status.MIGRATED if migrated else Status.OK
			return SaveMigrations.migrate(main)
		if SaveMigrations.version_of(main) > SaveMigrations.CURRENT_VERSION:
			# Written by a newer build. Keep it untouched so updating the game restores it.
			_move(path, newer_path())
			last_status = Status.RESET_NEWER_VERSION
			return SaveMigrations.defaults()

	if main_exists:
		_move(path, corrupt_path())
	var backup: Dictionary = _read(backup_path())
	if not backup.is_empty() and SaveMigrations.can_migrate(backup):
		last_status = Status.RECOVERED_FROM_BACKUP
		return SaveMigrations.migrate(backup)
	last_status = Status.RESET_CORRUPT
	return SaveMigrations.defaults()


func save_data(data: Dictionary) -> Error:
	var to_write: Dictionary = data.duplicate(true)
	to_write["version"] = SaveMigrations.CURRENT_VERSION
	var dir_error: Error = DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	if dir_error != OK and dir_error != ERR_ALREADY_EXISTS:
		return dir_error

	var file: FileAccess = FileAccess.open(temp_path(), FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(JSON.stringify(to_write, "\t"))
	file.flush()
	var write_error: Error = file.get_error()
	file.close()
	if write_error != OK:
		DirAccess.remove_absolute(temp_path())
		return write_error

	# Only a file that parses may replace the last good one.
	if _read(temp_path()).is_empty():
		DirAccess.remove_absolute(temp_path())
		return ERR_FILE_CORRUPT

	if FileAccess.file_exists(path):
		_move(path, backup_path())
	var rename_error: Error = DirAccess.rename_absolute(temp_path(), path)
	if rename_error != OK:
		# Put the previous file back so the player never ends up without a save.
		if FileAccess.file_exists(backup_path()) and not FileAccess.file_exists(path):
			DirAccess.copy_absolute(backup_path(), path)
		return rename_error
	return OK


func delete_all() -> void:
	for target: String in [path, backup_path(), temp_path(), corrupt_path(), newer_path()]:
		if FileAccess.file_exists(target):
			DirAccess.remove_absolute(target)


## Parsed dictionary, or empty when the file is missing, unreadable or not a JSON object.
func _read(file_path: String) -> Dictionary:
	if not FileAccess.file_exists(file_path):
		return {}
	var text: String = FileAccess.get_file_as_string(file_path)
	if text.is_empty():
		return {}
	var json: JSON = JSON.new()
	if json.parse(text) != OK:
		return {}
	if json.data is Dictionary:
		var parsed: Dictionary = json.data
		return parsed
	return {}


func _move(from: String, to: String) -> void:
	if FileAccess.file_exists(to):
		DirAccess.remove_absolute(to)
	DirAccess.rename_absolute(from, to)
