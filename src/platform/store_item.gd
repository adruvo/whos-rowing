class_name StoreItem
extends RefCounted
## One purchasable item definition as the platform reports it.
## Items always have fixed, known content. The template has no paid random rewards.

var def_id: int = 0
var title: String = ""
var description: String = ""
## Localized price ready to show, for example "4.99 EUR". Empty when unknown.
var price_text: String = ""


static func create(id: int, item_title: String, text: String, price: String) -> StoreItem:
	var item: StoreItem = StoreItem.new()
	item.def_id = id
	item.title = item_title
	item.description = text
	item.price_text = price
	return item
