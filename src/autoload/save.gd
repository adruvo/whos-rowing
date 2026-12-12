extends Node
## Holds the loaded save data for the whole run. All file handling is in SaveStore.

const DEFAULT_PATH: String = "user://save.json"

var data: Dictionary = SaveMigrations.defaults()
var store: SaveStore = SaveStore.new(DEFAULT_PATH)


func _ready() -> void:
	load_game()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		save_game()


## Switches the save file (tests use a throwaway path) and reloads from it.
func use_path(file_path: String) -> void:
	store = SaveStore.new(file_path)
	load_game()


func load_game() -> void:
	data = store.load_data()
	match store.last_status:
		SaveStore.Status.RECOVERED_FROM_BACKUP:
			Events.toast_requested.emit.call_deferred("TOAST_SAVE_RECOVERED")
		SaveStore.Status.RESET_CORRUPT, SaveStore.Status.RESET_NEWER_VERSION:
			Events.toast_requested.emit.call_deferred("TOAST_SAVE_RESET")


func save_game() -> Error:
	var error: Error = store.save_data(data)
	if error != OK:
		push_error("Save failed: %s" % error_string(error))
		Events.toast_requested.emit("TOAST_SAVE_FAILED")
	return error
