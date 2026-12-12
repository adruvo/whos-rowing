class_name UiOverlay
extends RefCounted
## Opens a modal overlay above a screen: the content below cannot take focus or clicks
## until the overlay closes, then focus returns to where it was.

const META_FOCUS: StringName = &"overlay_restore_focus"
const META_BLOCKED: StringName = &"overlay_blocked"


## blocked is the content to lock, overlay is added to parent (a sibling of blocked).
static func open(blocked: Control, overlay: Control, parent: Node) -> void:
	var viewport: Viewport = blocked.get_viewport()
	var focused: Control = viewport.gui_get_focus_owner() if viewport != null else null
	overlay.set_meta(META_FOCUS, focused)
	overlay.set_meta(META_BLOCKED, blocked)
	blocked.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
	parent.add_child(overlay)


static func close(overlay: Control) -> void:
	# Both may be freed by now (a panel under a panel), so they stay untyped until checked.
	var raw_blocked: Variant = overlay.get_meta(META_BLOCKED, null)
	if is_instance_valid(raw_blocked) and raw_blocked is Control:
		var blocked: Control = raw_blocked
		blocked.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED
	var raw_focused: Variant = overlay.get_meta(META_FOCUS, null)
	overlay.queue_free()
	if is_instance_valid(raw_focused) and raw_focused is Control:
		var focused: Control = raw_focused
		if focused.is_inside_tree():
			Audio.quiet_ui()
			focused.grab_focus()


## Moves focus without the hover sound, for focus a screen sets by itself.
static func focus(control: Control) -> void:
	Audio.quiet_ui()
	control.grab_focus()
