extends RefCounted
## Finds text that runs out of its card: every walk asks it at every picture it takes
## (playtest_base), and the tests ask it about every page that is put together from data.

## Rounding, and the outline of a letter (px).
const SLACK: float = 2.0


## One line per label that is wider or higher than its room, or lies outside of its card.
static func find(root: Node) -> PackedStringArray:
	var found: PackedStringArray = PackedStringArray()
	for node: Node in root.find_children("*", "Label", true, false):
		var label: Label = node as Label
		if label.text.is_empty() or not label.is_visible_in_tree():
			continue
		var why: String = _fault(label)
		if not why.is_empty():
			found.append('%s "%s": %s' % [label.get_path(), label.text.left(40), why])
	return found


static func _fault(label: Label) -> String:
	if label.get_visible_line_count() < label.get_line_count():
		return "lines are missing"
	if label.autowrap_mode == TextServer.AUTOWRAP_OFF and _missing(label) > 0.0:
		return "%.0f px of it are cut off" % _missing(label)
	var card: Control = _card_of(label)
	if card == null:
		return ""
	# Turned and grown cards: compare in the space of the card itself.
	var to_card: Transform2D = card.get_global_transform().affine_inverse()
	var place: Rect2 = to_card * label.get_global_transform() * Rect2(Vector2.ZERO, label.size)
	var room: Rect2 = Rect2(Vector2.ZERO, card.size).grow(SLACK)
	if room.encloses(place):
		return ""
	return "outside of %s, %s in %s" % [card.name, place, card.size]


static func _missing(label: Label) -> float:
	if label.text_overrun_behavior == TextServer.OVERRUN_NO_TRIMMING and not label.clip_text:
		return 0.0
	var font: Font = label.get_theme_font("font")
	var size_of: int = label.get_theme_font_size("font_size")
	var text: String = label.tr(label.text) if label.can_auto_translate() else label.text
	var wide: float = font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_of).x
	return maxf(wide - label.size.x - SLACK, 0.0)


## The button or plate it stands on, null for text on nothing.
static func _card_of(label: Control) -> Control:
	var above: Node = label.get_parent()
	while above is Control:
		if above is BaseButton or above is PanelContainer:
			return above
		if above is ScrollContainer:
			return null
		above = above.get_parent()
	return null
