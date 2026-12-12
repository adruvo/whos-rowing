class_name NullIap
extends IapBackend
## Local stand-in store: editor, tests and builds without a store SDK.
## Purchases succeed only when simulate_purchases is on (default: debug builds).

var simulate_purchases: bool = OS.is_debug_build()

var _products: Array[StoreProduct] = []
var _owned: Dictionary[String, int] = {}


func backend_name() -> String:
	return "null"


func is_available() -> bool:
	return true


func set_products(products: Array[StoreProduct]) -> void:
	_products = products


func request_products() -> void:
	products_received.emit(_products)


func purchase(product_id: String) -> void:
	if not simulate_purchases:
		purchase_finished.emit(product_id, false)
		return
	grant(product_id)
	purchase_finished.emit(product_id, true)


func restore_purchases() -> void:
	ownership_changed.emit()


func owns(product_id: String) -> bool:
	return owned_quantity(product_id) > 0


func owned_quantity(product_id: String) -> int:
	return _owned.get(product_id, 0)


## Gives a product without a purchase (tests, debug menu).
func grant(product_id: String, quantity: int = 1) -> void:
	_owned[product_id] = owned_quantity(product_id) + quantity
	ownership_changed.emit()


func revoke(product_id: String) -> void:
	_owned.erase(product_id)
	ownership_changed.emit()
