extends GdUnitTestSuite

const DLC: Dictionary[String, int] = {"supporter_pack": 777}
const ITEMS: Dictionary[String, int] = {"cosmetic_pack_1": 100}
const UNLOCK: String = "full_game_unlock"

var _finished: Array = []
var _products: Array[StoreProduct] = []
var _changes: int = 0


func before_test() -> void:
	_finished = []
	_products = []
	_changes = 0


func _on_finished(product_id: String, success: bool) -> void:
	_finished.append([product_id, success])


func _on_products(products: Array[StoreProduct]) -> void:
	_products = products


func _on_changed() -> void:
	_changes += 1


func _watch(iap: IapBackend) -> void:
	iap.purchase_finished.connect(_on_finished)
	iap.products_received.connect(_on_products)
	iap.ownership_changed.connect(_on_changed)


func _null_platform() -> NullBackend:
	var platform: NullBackend = NullBackend.new()
	platform.initialize()
	platform.simulate_purchases = true
	var catalog: Array[StoreItem] = [
		StoreItem.create(100, "Pack", "Skins", "4.99 EUR"), StoreItem.create(999, "Other", "", "")
	]
	platform.set_store_catalog(catalog)
	return platform


func _entitlements(
	platform: PlatformBackend, iap: IapBackend, model: Entitlements.Model, demo: bool
) -> Entitlements:
	return Entitlements.new(platform, iap, model, demo, DLC, UNLOCK)


func test_base_iap_is_inert() -> void:
	var iap: IapBackend = IapBackend.new()
	assert_bool(iap.is_available()).is_false()
	assert_bool(iap.owns("x")).is_false()
	assert_int(iap.owned_quantity("x")).is_equal(0)
	assert_str(iap.backend_name()).is_equal("base")
	iap.request_products()
	iap.purchase("x")
	iap.restore_purchases()


func test_null_iap_purchase_when_simulated() -> void:
	var iap: NullIap = NullIap.new()
	_watch(iap)
	iap.simulate_purchases = true
	assert_bool(iap.is_available()).is_true()
	iap.purchase("skin")
	assert_array(_finished).is_equal([["skin", true]])
	assert_bool(iap.owns("skin")).is_true()
	assert_int(_changes).is_equal(1)
	iap.revoke("skin")
	assert_bool(iap.owns("skin")).is_false()


func test_null_iap_purchase_fails_in_release_mode() -> void:
	var iap: NullIap = NullIap.new()
	_watch(iap)
	iap.simulate_purchases = false
	iap.purchase("skin")
	assert_array(_finished).is_equal([["skin", false]])
	assert_bool(iap.owns("skin")).is_false()


func test_null_iap_products_and_restore() -> void:
	var iap: NullIap = NullIap.new()
	_watch(iap)
	var products: Array[StoreProduct] = [StoreProduct.create("skin", "Skin", "A skin", "0.99 EUR")]
	iap.set_products(products)
	iap.request_products()
	assert_int(_products.size()).is_equal(1)
	assert_str(_products[0].title).is_equal("Skin")
	iap.grant("skin", 2)
	assert_int(iap.owned_quantity("skin")).is_equal(2)
	iap.restore_purchases()
	assert_int(_changes).is_equal(2)
	assert_str(iap.backend_name()).is_equal("null")


func test_inventory_iap_maps_products_and_hides_unknown_items() -> void:
	var iap: PlatformInventoryIap = PlatformInventoryIap.new(_null_platform(), ITEMS)
	_watch(iap)
	assert_bool(iap.is_available()).is_true()
	assert_str(iap.backend_name()).is_equal("inventory:null")
	iap.request_products()
	assert_int(_products.size()).is_equal(1)
	assert_str(_products[0].id).is_equal("cosmetic_pack_1")
	assert_str(_products[0].price_text).is_equal("4.99 EUR")
	assert_str(_products[0].description).is_equal("Skins")


func test_inventory_iap_purchase_flow() -> void:
	var platform: NullBackend = _null_platform()
	var iap: PlatformInventoryIap = PlatformInventoryIap.new(platform, ITEMS)
	_watch(iap)
	assert_bool(iap.owns("cosmetic_pack_1")).is_false()
	iap.purchase("cosmetic_pack_1")
	iap.purchase("not_a_product")
	assert_array(_finished).is_equal([["cosmetic_pack_1", true], ["not_a_product", false]])
	assert_bool(iap.owns("cosmetic_pack_1")).is_true()
	assert_int(iap.owned_quantity("cosmetic_pack_1")).is_equal(1)
	assert_int(iap.owned_quantity("not_a_product")).is_equal(0)
	assert_int(_changes).is_equal(1)
	iap.restore_purchases()
	assert_int(_changes).is_equal(2)


func test_inventory_iap_over_fake_steam() -> void:
	var steam: FakeSteam = FakeSteam.new()
	var platform: PlatformBackend = PlatformFactory.select(steam, 480, "")
	var iap: PlatformInventoryIap = PlatformInventoryIap.new(platform, ITEMS)
	_watch(iap)
	for index: int in 3:
		platform.tick()
	iap.request_products()
	platform.tick()
	assert_int(_products.size()).is_equal(1)
	iap.purchase("cosmetic_pack_1")
	for index: int in 4:
		platform.tick()
	assert_array(_finished).is_equal([["cosmetic_pack_1", true]])
	assert_bool(iap.owns("cosmetic_pack_1")).is_true()
	assert_str(iap.backend_name()).is_equal("inventory:steam")


func test_premium_build_is_full_game() -> void:
	var rights: Entitlements = _entitlements(
		_null_platform(), NullIap.new(), Entitlements.Model.PREMIUM, false
	)
	assert_bool(rights.is_full_game()).is_true()
	assert_bool(rights.is_demo()).is_false()
	assert_int(rights.model()).is_equal(Entitlements.Model.PREMIUM)


func test_demo_build_is_never_full_and_owns_no_dlc() -> void:
	var platform: NullBackend = _null_platform()
	platform.set_dlc_owned(777, true)
	var iap: NullIap = NullIap.new()
	iap.grant(UNLOCK)
	var premium_demo: Entitlements = _entitlements(platform, iap, Entitlements.Model.PREMIUM, true)
	var mobile_demo: Entitlements = _entitlements(
		platform, iap, Entitlements.Model.FREE_WITH_UNLOCK, true
	)
	assert_bool(premium_demo.is_demo()).is_true()
	assert_bool(premium_demo.is_full_game()).is_false()
	assert_bool(premium_demo.owns_dlc("supporter_pack")).is_false()
	assert_bool(mobile_demo.is_full_game()).is_false()


func test_mobile_needs_the_unlock_purchase() -> void:
	var iap: NullIap = NullIap.new()
	iap.simulate_purchases = true
	var rights: Entitlements = _entitlements(
		_null_platform(), iap, Entitlements.Model.FREE_WITH_UNLOCK, false
	)
	rights.changed.connect(_on_changed)
	assert_bool(rights.is_full_game()).is_false()
	rights.purchase_full_game()
	assert_bool(rights.is_full_game()).is_true()
	assert_int(_changes).is_equal(1)


func test_dlc_through_platform_on_premium() -> void:
	var platform: NullBackend = _null_platform()
	var rights: Entitlements = _entitlements(
		platform, NullIap.new(), Entitlements.Model.PREMIUM, false
	)
	assert_bool(rights.owns_dlc("supporter_pack")).is_false()
	platform.set_dlc_owned(777, true)
	assert_bool(rights.owns_dlc("supporter_pack")).is_true()
	assert_bool(rights.owns_dlc("unknown_dlc")).is_false()


func test_dlc_through_iap_on_mobile() -> void:
	var iap: NullIap = NullIap.new()
	var rights: Entitlements = _entitlements(
		_null_platform(), iap, Entitlements.Model.FREE_WITH_UNLOCK, false
	)
	assert_bool(rights.owns_dlc("supporter_pack")).is_false()
	iap.grant("supporter_pack")
	assert_bool(rights.owns_dlc("supporter_pack")).is_true()


func test_owns_store_item_and_change_signal_from_platform() -> void:
	var platform: NullBackend = _null_platform()
	var iap: PlatformInventoryIap = PlatformInventoryIap.new(platform, ITEMS)
	var rights: Entitlements = _entitlements(platform, iap, Entitlements.Model.PREMIUM, false)
	rights.changed.connect(_on_changed)
	assert_bool(rights.owns("cosmetic_pack_1")).is_false()
	iap.purchase("cosmetic_pack_1")
	assert_bool(rights.owns("cosmetic_pack_1")).is_true()
	assert_int(_changes).is_greater_equal(1)


func test_detection_in_test_run() -> void:
	assert_bool(Entitlements.detect_demo()).is_false()
	assert_int(Entitlements.detect_model()).is_equal(Entitlements.Model.PREMIUM)


func test_game_config_ids_are_consistent() -> void:
	assert_bool(GameConfig.STORE_ITEMS.has(GameConfig.FULL_UNLOCK_PRODUCT)).is_false()
	var seen: Dictionary[int, bool] = {}
	for product: String in GameConfig.STORE_ITEMS:
		var def_id: int = GameConfig.STORE_ITEMS[product]
		assert_int(def_id).is_greater(0)
		assert_bool(seen.has(def_id)).is_false()
		seen[def_id] = true
	assert_str(GameConfig.GAME_ID).is_not_empty()
	assert_str(GameConfig.LEADERBOARD_DAILY).is_not_empty()
	assert_int(GameConfig.STEAM_APP_ID).is_greater(0)
	assert_array(Array(GameConfig.SUPPORTED_LOCALES)).contains(["en", "sk"])
