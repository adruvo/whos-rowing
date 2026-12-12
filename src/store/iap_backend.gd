class_name IapBackend
extends RefCounted
## Interface for in-game purchases, whatever store is behind it.
##
## Game code asks Entitlements.owns(id) and calls purchase(id); it never knows whether the
## answer came from Steam Inventory, Google Play Billing or the local NullIap.

signal products_received(products: Array[StoreProduct])
signal purchase_finished(product_id: String, success: bool)
signal ownership_changed


func backend_name() -> String:
	return "base"


func is_available() -> bool:
	return false


func request_products() -> void:
	pass


func purchase(_product_id: String) -> void:
	pass


## Asks the store again what the player owns (new device, reinstall).
func restore_purchases() -> void:
	pass


func owns(_product_id: String) -> bool:
	return false


func owned_quantity(product_id: String) -> int:
	return 1 if owns(product_id) else 0
