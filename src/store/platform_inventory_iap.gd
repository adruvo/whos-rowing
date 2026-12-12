class_name PlatformInventoryIap
extends IapBackend
## IapBackend on top of the platform's hosted item store (Steam Inventory Service).
## Maps the game's product ids to platform item definition ids, so no game code ever
## holds a Steam id or calls Steam.

var _platform: PlatformBackend
var _def_ids: Dictionary[String, int] = {}
var _product_ids: Dictionary[int, String] = {}


func _init(platform: PlatformBackend, product_def_ids: Dictionary[String, int]) -> void:
	_platform = platform
	_def_ids = product_def_ids.duplicate()
	for product_id: String in _def_ids:
		_product_ids[_def_ids[product_id]] = product_id
	_platform.store_items_received.connect(_on_store_items)
	_platform.purchase_finished.connect(_on_purchase_finished)
	_platform.inventory_changed.connect(_on_inventory_changed)


func backend_name() -> String:
	return "inventory:" + _platform.backend_name()


func is_available() -> bool:
	return _platform.has_store()


func request_products() -> void:
	_platform.list_store_items()


func purchase(product_id: String) -> void:
	if not _def_ids.has(product_id):
		purchase_finished.emit(product_id, false)
		return
	_platform.start_purchase(_def_ids[product_id])


func restore_purchases() -> void:
	_platform.refresh_inventory()


func owns(product_id: String) -> bool:
	return owned_quantity(product_id) > 0


func owned_quantity(product_id: String) -> int:
	if not _def_ids.has(product_id):
		return 0
	var owned: Dictionary[int, int] = _platform.owned_items()
	return owned.get(_def_ids[product_id], 0)


func _on_store_items(items: Array[StoreItem]) -> void:
	var products: Array[StoreProduct] = []
	for item: StoreItem in items:
		# Items the game does not know are not offered.
		if not _product_ids.has(item.def_id):
			continue
		var product_id: String = _product_ids[item.def_id]
		products.append(
			StoreProduct.create(product_id, item.title, item.description, item.price_text)
		)
	products_received.emit(products)


func _on_purchase_finished(item_def_id: int, success: bool) -> void:
	if _product_ids.has(item_def_id):
		purchase_finished.emit(_product_ids[item_def_id], success)


func _on_inventory_changed() -> void:
	ownership_changed.emit()
