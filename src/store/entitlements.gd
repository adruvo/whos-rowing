class_name Entitlements
extends RefCounted
## Answers "what may this player use". The only place game code asks about ownership.
##
## Steam / desktop: PREMIUM. Buying the game is the unlock, the demo is a separate build
## exported with the feature tag "demo", DLC is checked through the platform.
## Mobile: FREE_WITH_UNLOCK. The download is free and one non-consumable product unlocks
## the full game.

signal changed

enum Model { PREMIUM, FREE_WITH_UNLOCK }

const DEMO_FEATURE: String = "demo"

var _platform: PlatformBackend
var _iap: IapBackend
var _model: Model
var _demo: bool
var _dlc_app_ids: Dictionary[String, int] = {}
var _unlock_product: String


func _init(
	platform: PlatformBackend,
	iap: IapBackend,
	model: Model,
	demo: bool,
	dlc_app_ids: Dictionary[String, int],
	unlock_product: String
) -> void:
	_platform = platform
	_iap = iap
	_model = model
	_demo = demo
	_dlc_app_ids = dlc_app_ids.duplicate()
	_unlock_product = unlock_product
	_iap.ownership_changed.connect(_on_ownership_changed)
	_platform.inventory_changed.connect(_on_ownership_changed)


## True for builds exported with the "demo" feature tag, or started with "-- --demo"
## to look at the demo without exporting it.
static func detect_demo() -> bool:
	return OS.has_feature(DEMO_FEATURE) or OS.get_cmdline_user_args().has("--demo")


static func detect_model() -> Model:
	return Model.FREE_WITH_UNLOCK if OS.has_feature("mobile") else Model.PREMIUM


func model() -> Model:
	return _model


func is_demo() -> bool:
	return _demo


func is_full_game() -> bool:
	if _demo:
		return false
	if _model == Model.FREE_WITH_UNLOCK:
		return _iap.owns(_unlock_product)
	return true


## DLC by the id used in game code. Unknown ids and demo builds never own DLC.
func owns_dlc(dlc_id: String) -> bool:
	if _demo or not _dlc_app_ids.has(dlc_id):
		return false
	if _model == Model.FREE_WITH_UNLOCK:
		return _iap.owns(dlc_id)
	return _platform.owns_dlc(_dlc_app_ids[dlc_id])


## Any store product (cosmetic pack and so on) by the id used in game code.
func owns(product_id: String) -> bool:
	return _iap.owns(product_id)


## Starts buying the full game unlock (mobile). Result arrives on the IapBackend signal.
func purchase_full_game() -> void:
	_iap.purchase(_unlock_product)


func _on_ownership_changed() -> void:
	changed.emit()
