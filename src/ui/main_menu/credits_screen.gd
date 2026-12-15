class_name CreditsScreen
extends MenuModal
## Who made what, and the licenses of the parts that came from others: the engine, two fonts
## and the Steam bridge. Everything else (models, sounds, music) is made in code for this game.

## Name, license, copyright of every third-party part that ships with the game.
const PARTS: PackedStringArray = [
	"Godot Engine",
	"MIT License",
	"(c) 2014-present Godot Engine contributors, (c) 2007-2014 Juan Linietsky, Ariel Manzur",
	"Titan One (font)",
	"SIL Open Font License 1.1",
	"(c) 2011 Rodrigo Fuenzalida, Reserved Font Name Titan",
	"Outfit (font)",
	"SIL Open Font License 1.1",
	"(c) 2021 The Outfit Project Authors",
	"GodotSteam",
	"MIT License",
	"(c) 2015-present GP Garcia, Chris Ridenour and contributors",
	"Steamworks SDK",
	"Steamworks SDK Access Agreement",
	"(c) Valve Corporation",
]
const MIT_TEXT: String = (
	"Permission is hereby granted, free of charge, to any person obtaining a copy of this"
	+ ' software and associated documentation files (the "Software"), to deal in the Software'
	+ " without restriction, including without limitation the rights to use, copy, modify,"
	+ " merge, publish, distribute, sublicense, and/or sell copies of the Software, and to"
	+ " permit persons to whom the Software is furnished to do so, subject to the following"
	+ " conditions: The above copyright notice and this permission notice shall be included in"
	+ ' all copies or substantial portions of the Software. THE SOFTWARE IS PROVIDED "AS IS",'
	+ " WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE"
	+ " WARRANTIES OF MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN"
	+ " NO EVENT SHALL THE AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER"
	+ " LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN"
	+ " CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE."
)
const OFL_TEXT: String = (
	"The fonts may be used, studied, modified and redistributed freely as long as they are not"
	+ " sold by themselves. Full text: https://openfontlicense.org"
)

var _scroll: ScrollContainer


func _ready() -> void:
	name = "CreditsScreen"
	frame("CREDITS_TITLE", 1100.0)
	add_text("CREDITS_MADE", "SectionLabel")
	_scroll = ScrollContainer.new()
	_scroll.name = "Scroll"
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	column.add_child(_scroll)
	var list: VBoxContainer = VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 6)
	_scroll.add_child(list)
	for index: int in range(0, PARTS.size(), 3):
		_line(list, "%s - %s" % [PARTS[index], PARTS[index + 1]], "AccentLabel")
		_line(list, PARTS[index + 2], "DimLabel")
	_line(list, "MIT License", "AccentLabel")
	_line(list, MIT_TEXT, "DimLabel")
	_line(list, "SIL Open Font License 1.1", "AccentLabel")
	_line(list, OFL_TEXT, "DimLabel")
	var back: Button = add_button("COMMON_BACK", true)
	back.name = "Back"
	back.pressed.connect(close)
	finish()
	UiOverlay.focus(back)


## The panel height follows the screen: the list scrolls, the button stays in view.
func _process(_delta: float) -> void:
	var room: float = get_viewport_rect().size.y - 420.0
	_scroll.custom_minimum_size.y = clampf(room, 260.0, 640.0)


func _unhandled_input(event: InputEvent) -> void:
	for direction: int in [-1, 1]:
		var action: StringName = &"ui_up" if direction < 0 else &"ui_down"
		if event.is_action_pressed(action, true):
			_scroll.scroll_vertical += direction * 80
			get_viewport().set_input_as_handled()
			return
	super(event)


static func _line(parent: Control, text: String, variation: String) -> void:
	var label: Label = Label.new()
	label.theme_type_variation = variation
	label.text = text
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(label)
