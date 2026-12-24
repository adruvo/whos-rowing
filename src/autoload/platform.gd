extends Node
## Owns the platform backend, the store backend and Entitlements for the whole run.
## Game code uses Platform.backend / Platform.iap / Platform.entitlements only.

const NULL_STORAGE_PATH: String = "user://platform_local.json"

var backend: PlatformBackend
var iap: IapBackend
var entitlements: Entitlements


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	backend = PlatformFactory.create(GameConfig.STEAM_APP_ID, NULL_STORAGE_PATH)
	iap = _create_iap()
	entitlements = Entitlements.new(
		backend,
		iap,
		Entitlements.detect_model(),
		Entitlements.detect_demo(),
		GameConfig.DLC_APP_IDS,
		GameConfig.FULL_UNLOCK_PRODUCT
	)
	entitlements.changed.connect(Events.entitlements_changed.emit)
	BootClock.mark("settings and platform")
	print(
		(
			"Platform: %s, store: %s, demo: %s"
			% [backend.backend_name(), iap.backend_name(), entitlements.is_demo()]
		)
	)


func _process(_delta: float) -> void:
	backend.tick()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_close()


## Also covers get_tree().quit(), which sends no close request. shutdown() may run twice.
func _exit_tree() -> void:
	_close()


func _close() -> void:
	Events.game_closing.emit()
	if backend != null:
		backend.shutdown()


## Steam builds sell items through the Steam Inventory Service. Everything else gets the
## local stand-in until a store adapter for that platform is added (see docs/release.md).
func _create_iap() -> IapBackend:
	if backend is SteamBackend:
		return PlatformInventoryIap.new(backend, GameConfig.STORE_ITEMS)
	return NullIap.new()
