class_name PlatformFactory
extends RefCounted
## Picks the platform backend at boot. Steam is used only when the GodotSteam extension is
## loaded and Steam initializes; everything else gets the local NullBackend.

const STEAM_CLASS: StringName = &"Steam"
## Start the game with "--no-steam" (before or after "--") or with the environment
## variable NO_STEAM=1 to get NullBackend even when Steam is there.
const NO_STEAM_ARGUMENT: String = "--no-steam"
const NO_STEAM_ENVIRONMENT: String = "NO_STEAM"


static func steam_available() -> bool:
	return ClassDB.class_exists(STEAM_CLASS) and Engine.has_singleton(STEAM_CLASS)


static func steam_disabled(arguments: PackedStringArray, environment_value: String) -> bool:
	return arguments.has(NO_STEAM_ARGUMENT) or environment_value == "1"


static func create(app_id: int, null_storage_path: String) -> PlatformBackend:
	var arguments: PackedStringArray = OS.get_cmdline_args() + OS.get_cmdline_user_args()
	var disabled: bool = steam_disabled(arguments, OS.get_environment(NO_STEAM_ENVIRONMENT))
	var use_steam: bool = steam_available() and not disabled
	var steam: Object = Engine.get_singleton(STEAM_CLASS) if use_steam else null
	return select(steam, app_id, null_storage_path)


## Testable core of create(): steam is the singleton or null.
static func select(steam: Object, app_id: int, null_storage_path: String) -> PlatformBackend:
	if steam != null:
		var steam_backend: SteamBackend = SteamBackend.new(steam, app_id)
		if steam_backend.initialize():
			return steam_backend
	var fallback: NullBackend = NullBackend.new(null_storage_path)
	fallback.initialize()
	return fallback
