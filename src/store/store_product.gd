class_name StoreProduct
extends RefCounted
## One thing the game can sell, by the id used in game code (see GameConfig.STORE_ITEMS).
## Fixed, known content only. No paid random rewards.

var id: String = ""
var title: String = ""
var description: String = ""
var price_text: String = ""


static func create(product_id: String, name: String, text: String, price: String) -> StoreProduct:
	var product: StoreProduct = StoreProduct.new()
	product.id = product_id
	product.title = name
	product.description = text
	product.price_text = price
	return product
