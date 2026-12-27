class_name Loose
extends RefCounted
## Reads values from dictionaries that come from a save file or the network, where every
## number may be an int, a float or rubbish.


## A whole number, 0 when the key is missing or holds something else.
static func number(data: Dictionary, key: String) -> int:
	var raw: Variant = data.get(key, 0)
	if raw is int or raw is float:
		var value: float = raw
		return int(value)
	return 0


## A text, "" when the key is missing or holds something else.
static func word(data: Dictionary, key: String) -> String:
	var raw: Variant = data.get(key, "")
	return raw if raw is String else ""


## A dictionary, an empty one when the key is missing or holds something else.
static func table(data: Dictionary, key: String) -> Dictionary:
	var raw: Variant = data.get(key, {})
	return raw if raw is Dictionary else {}
