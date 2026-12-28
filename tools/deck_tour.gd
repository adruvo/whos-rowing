extends "res://tools/playtest_base.gd"
## An evening on a Steam Deck with the pad only: no grab_focus, no keys, no mouse. After every
## press it checks that something visible has the focus, and on every screen that each control
## a pad can focus is reachable from the first focus, that no text leaves the screen or its
## panel, that no text is smaller than 16 pixels on the real screen and that every prompt
## names a pad button. Pictures in out/deck_<scenario>/.
##
##   --deck=evening   a returning player: menu, every modal, the wardrobe, settings, a whole
##                    voyage with pause and boatyard, then the first leg and yard of every river
##   --deck=menus     the menus of the evening only, without a voyage
##   --deck=fresh     a fresh profile: the first-launch questions, the first river, the first
##                    boatyard, as a new buyer sees them
##
## Run: tools\deck.cmd [WxH] [scenario] [--lang=sk]
## Exit code 0 means no screen had a problem.

const SEED: int = 4242
## Pixels on the real screen the smallest text may have (docs/architecture.md, UI).
const SMALLEST_TEXT: float = 15.5
## Words that belong to a keyboard or a mouse and should not stand on a pad screen.
const DESK_WORDS: PackedStringArray = [
	"Enter",
	"Esc",
	"Space",
	"WASD",
	"Shift",
	"Tab",
	"click",
	"Click",
	"mouse",
	"Mouse",
	"klik",
	"Klik",
	"myš",
	"Myš",
	"medzerník",
	"Medzerník"
]

var _issues: PackedStringArray = PackedStringArray()
var _presses: int = 0
var _screens: int = 0


func _ready() -> void:
	argument = "deck_" + argument
	super()


func _run() -> void:
	# Prompts as on the Deck: Steam sets this variable there.
	OS.set_environment("SteamDeck", "1")
	if argument == "deck_fresh":
		await _fresh()
	else:
		await _evening()


func _finished() -> void:
	for issue: String in _issues:
		printerr("DECK ISSUE: %s" % issue)
	var counts: Array[int] = [_presses, _screens, _issues.size()]
	print("DECK: %d pad presses, %d screens checked, %d issues" % counts)
	if not _issues.is_empty():
		_failed = true


## A fresh profile: the welcome questions, then Play starts the first river at once.
func _fresh() -> void:
	# The menu is not open yet: these are the first pictures a buyer gets, shaders and all.
	Settings.data.welcomed = false
	for moment: int in 4:
		await _wait(0.35)
		await _shot("start%d" % moment)
	await _wait(1.0)
	await _expect_scene("MainMenu")
	await _expect_node("WelcomeScreen")
	await _pad(JOY_BUTTON_DPAD_DOWN)
	await _pad(JOY_BUTTON_DPAD_UP)
	await _check("welcome")
	await _walk("welcome", 8)
	await _pad_to("Go")
	await _pad(JOY_BUTTON_A)
	await _wait(0.6)
	await _check("menu_first")
	await _pad_to("Play")
	GameSession.seed_value = SEED
	await _pad(JOY_BUTTON_A)
	await _expect_scene("Game")
	if _failed:
		return
	await _wait(4.0)
	await _check("first_leg")
	await _voyage(0, 2, false)


## A returning player with every river open.
func _evening() -> void:
	for voyage: int in 6:
		SaveProfile.record_voyage(Save.data, 900, 30, 1, 300, true, 2)
	Save.save_game()
	SceneRouter.go_to_menu()
	await _wait(1.6)
	await _expect_scene("MainMenu")
	await _pad(JOY_BUTTON_DPAD_DOWN)
	await _pad(JOY_BUTTON_DPAD_UP)
	await _check("menu")
	await _walk("menu", 12)
	for screen: String in ["Daily", "Logbook", "Credits", "Friends"]:
		await _visit(screen, 10)
	await _address_field()
	await _settings_from("Settings")
	# The wardrobe: hats on the menu, paints and pennants on the voyage screen.
	await _pad_to("Hat")
	for step: int in 3:
		await _pad(JOY_BUTTON_DPAD_RIGHT)
	await _check("menu_hat")
	if argument == "deck_menus":
		return
	await _start_voyage(0, true)
	await _voyage(0, 4, true)
	for river: int in range(1, RiverDefs.count()):
		await _start_voyage(river, false)
		await _voyage(river, 2, false)
	await _wait(1.0)
	await _check("menu_after")


## Buys the first part the pad comes to, takes a contract when there is one and walks the yard.
func _yard(label: String) -> void:
	await _pad_to("Continue")
	for part: String in ShopCatalog.IDS:
		var found: Node = _find("Buy_" + part)
		if found is Button and (found as Button).is_visible_in_tree():
			if not (found as Button).disabled:
				await _pad_to(found.name)
				await _pad(JOY_BUTTON_A)
				await _check(label + "_bought")
				break
	for card: Node in get_tree().current_scene.find_children("Contract_*", "", true, false):
		await _pad_to(card.name)
		await _pad(JOY_BUTTON_A)
		break
	await _walk(label, 8)


## Opens the crew screen: B has to leave it from the address field too.
func _address_field() -> void:
	if not await _pad_to("Friends"):
		return
	await _pad(JOY_BUTTON_A)
	await _wait(0.6)
	if await _pad_to("Address"):
		await _pad(JOY_BUTTON_A)
		await _pad(JOY_BUTTON_B)
		await _wait(0.5)
		if _find("LobbyScreen") != null:
			await _pad(JOY_BUTTON_B)
			await _wait(0.5)
	if _find("LobbyScreen") != null:
		_issue("B does not leave the crew screen from the address field")
		return
	# A crew of one: every row of the captain's screen.
	await _pad(JOY_BUTTON_A)
	await _wait(0.6)
	await _pad_to("Host")
	await _pad(JOY_BUTTON_A)
	await _wait(1.0)
	await _check("crew_hosting")
	await _walk("crew_hosting", 12)
	await _pad_to("More")
	await _pad(JOY_BUTTON_A)
	await _wait(0.3)
	await _check("crew_door")
	await _pad(JOY_BUTTON_B)
	await _wait(0.5)
	_expect_focus("Friends", "back from hosting")


## Opens a menu screen with A, checks it, walks it and closes it with B.
func _visit(button: String, steps: int) -> void:
	if not await _pad_to(button):
		return
	await _pad(JOY_BUTTON_A)
	await _wait(0.6)
	await _check(button.to_lower())
	await _walk(button.to_lower(), steps)
	await _pad(JOY_BUTTON_B)
	await _wait(0.5)
	_expect_focus(button, "back from " + button)


## The settings screen from a button, every row walked, one value changed and back.
func _settings_from(button: String) -> void:
	if not await _pad_to(button):
		return
	await _pad(JOY_BUTTON_A)
	await _wait(0.6)
	await _check("settings")
	for step: int in 40:
		await _pad(JOY_BUTTON_DPAD_DOWN)
		if step % 8 == 7:
			await _check("settings_%d" % step)
	await _pad(JOY_BUTTON_B)
	await _wait(0.5)
	_expect_focus(button, "back from settings")


## From the main menu: Play, pick the river (and the looks), cast off.
func _start_voyage(river: int, looks: bool) -> void:
	await _expect_scene("MainMenu")
	if not await _pad_to("Play"):
		return
	await _pad(JOY_BUTTON_A)
	await _wait(0.6)
	await _expect_node("VoyageScreen")
	var found: Node = _find("VoyageChoice")
	if not found is VoyageChoice:
		_issue("voyage screen has no choice")
		return
	var choice: VoyageChoice = found
	if not await _pad_to("Kind"):
		return
	await _pad(JOY_BUTTON_DPAD_RIGHT)
	if not await _pad_to("River"):
		return
	for step: int in 12:
		if choice.river() == river:
			break
		await _pad(JOY_BUTTON_DPAD_RIGHT)
	if choice.river() != river:
		_issue("river %d cannot be picked with the pad" % river)
	if looks:
		await _check("voyage")
		for row: String in ["Boat", "Paint", "Pennant"]:
			if await _pad_to(row):
				await _pad(JOY_BUTTON_DPAD_RIGHT)
		await _check("voyage_looks")
		await _walk("voyage", 10)
	await _pad_to("CastOff")
	GameSession.seed_value = SEED + river
	await _pad(JOY_BUTTON_A)
	await _expect_scene("Game")
	await _wait(3.0)


## Rows legs of a voyage with a pilot, the menus between them with the pad. Pause once, the
## pause settings on the first river. After the given legs it goes home through pause.
func _voyage(river: int, legs: int, settings: bool) -> void:
	var game: Game = _game()
	if game == null:
		_issue("no game for river %d" % river)
		return
	var pilot: AutoPilot = AutoPilot.new(0, SEED + river, 0.12)
	game.pilots[0] = pilot
	var label: String = "r%d" % river
	var paused: bool = false
	var seen: int = VoyageSim.Phase.LEG
	var deadline: int = Time.get_ticks_msec() + 600000
	Engine.time_scale = _speed
	while not _failed and Time.get_ticks_msec() < deadline:
		await get_tree().process_frame
		game = _game()
		if game == null or game.voyage == null:
			break
		var phase: int = game.voyage.phase
		if phase == VoyageSim.Phase.LEG and not paused and game.voyage.leg_index == 0:
			if game.voyage.leg != null and game.voyage.leg.tick > 600:
				paused = true
				Engine.time_scale = 1.0
				await _pause_menu(label, settings)
				Engine.time_scale = _speed
		if phase == VoyageSim.Phase.LEG and game.voyage.leg_index >= legs:
			Engine.time_scale = 1.0
			await _home(label)
			return
		if phase == seen:
			continue
		seen = phase
		Engine.time_scale = 1.0
		await _wait(3.2)
		var phase_name: String = VoyageSim.Phase.keys()[phase]
		var shot_name: String = "%s_%s%d" % [label, phase_name.to_lower(), game.voyage.leg_index]
		await _check(shot_name)
		if phase == VoyageSim.Phase.SHOP:
			await _walk(shot_name, 14)
			await _yard(shot_name)
			await _pad_to("Continue")
			await _pad(JOY_BUTTON_A)
		elif phase == VoyageSim.Phase.RESULT:
			await _walk(shot_name, 4)
			await _pad_to("Continue")
			await _pad(JOY_BUTTON_A)
		elif phase == VoyageSim.Phase.ENDED:
			await _shut_album(func() -> void: await _pad(JOY_BUTTON_A))
			await _walk(shot_name, 8)
			await _pad_to("Menu")
			await _pad(JOY_BUTTON_A)
			await _wait(2.0)
			return
		Engine.time_scale = _speed


func _pause_menu(label: String, settings: bool) -> void:
	await _pad(JOY_BUTTON_START)
	await _wait(0.5)
	await _check(label + "_pause")
	await _walk(label + "_pause", 4)
	if settings:
		await _settings_from("MENU_SETTINGS")
	await _pad(JOY_BUTTON_B)
	await _wait(0.4)
	var game: Game = _game()
	if game != null and game.is_pause_open():
		_issue("%s: B did not close the pause menu" % label)


## Pause, back to the menu, confirm.
func _home(label: String) -> void:
	await _wait(1.5)
	await _pad(JOY_BUTTON_START)
	await _wait(0.5)
	if not await _pad_to("PAUSE_TO_MENU"):
		return
	await _pad(JOY_BUTTON_A)
	await _wait(0.4)
	await _check(label + "_leave")
	await _pad_to("PAUSE_TO_MENU_CONFIRM")
	await _pad(JOY_BUTTON_A)
	await _wait(2.0)
	await _expect_scene("MainMenu")


## A pad button pressed and let go, then the focus checked.
func _pad(button: JoyButton) -> void:
	await super(button)
	_presses += 1
	_focus_check("press %d" % _presses)


## Moves the focus with the d-pad along the shortest way the engine offers to a control with
## this name or text. An issue when there is none.
func _pad_to(target: String) -> bool:
	for attempt: int in 3:
		if _is_focused(target):
			return true
		var way: Array[JoyButton] = _way_to(target)
		if way.is_empty():
			break
		for button: JoyButton in way:
			await _pad(button)
	if _is_focused(target):
		return true
	_issue("%s cannot be reached with the pad" % target)
	return false


func _way_to(target: String) -> Array[JoyButton]:
	var start: Control = get_viewport().gui_get_focus_owner()
	var none: Array[JoyButton] = []
	if start == null:
		return none
	var buttons: Dictionary[Side, JoyButton] = {
		SIDE_TOP: JOY_BUTTON_DPAD_UP,
		SIDE_BOTTOM: JOY_BUTTON_DPAD_DOWN,
		SIDE_LEFT: JOY_BUTTON_DPAD_LEFT,
		SIDE_RIGHT: JOY_BUTTON_DPAD_RIGHT,
	}
	var ways: Dictionary[Control, Array] = {start: []}
	var queue: Array[Control] = [start]
	while not queue.is_empty():
		var at: Control = queue.pop_front()
		if at.name == target or (at is Button and (at as Button).text == target):
			var found: Array[JoyButton] = []
			for button: JoyButton in ways[at]:
				found.append(button)
			return found
		for side: Side in _sides(at):
			var next: Control = at.find_valid_focus_neighbor(side)
			if next != null and not ways.has(next):
				var way: Array = ways[at].duplicate()
				way.append(buttons[side])
				ways[next] = way
				queue.append(next)
	return none


## The sides the d-pad leaves a control by: sliders and cycles keep left and right.
func _sides(control: Control) -> Array[Side]:
	if control is Range or control is OptionCycle:
		return [SIDE_TOP, SIDE_BOTTOM]
	return [SIDE_TOP, SIDE_BOTTOM, SIDE_LEFT, SIDE_RIGHT]


## Down through a screen and up again, the focus checked at every step.
func _walk(screen: String, steps: int) -> void:
	for direction: JoyButton in [JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_UP]:
		for step: int in steps:
			await _pad(direction)
	await _check(screen + "_walked", false)


func _is_focused(target: String) -> bool:
	var owner: Control = get_viewport().gui_get_focus_owner()
	if owner == null:
		return false
	if owner.name == target:
		return true
	return owner is Button and (owner as Button).text == target


func _expect_focus(target: String, moment: String) -> void:
	if not _is_focused(target):
		var owner: Control = get_viewport().gui_get_focus_owner()
		_issue(
			"%s: focus on %s, not %s" % [moment, owner.name if owner != null else "nothing", target]
		)


func _focus_check(moment: String) -> void:
	if SceneRouter.is_transitioning:
		return
	var owner: Control = get_viewport().gui_get_focus_owner()
	if _playing():
		return
	if owner == null or not owner.is_visible_in_tree():
		_issue("%s (%s): focus lost" % [moment, _screen_name()])


## On the river with no menu over it: nothing needs the focus then.
func _playing() -> bool:
	var game: Game = _game()
	if game == null:
		return false
	for child: Node in game.get_children():
		if child is GamePanel or child is PauseMenu:
			return false
	return true


func _screen_name() -> String:
	var scene: Node = get_tree().current_scene
	return scene.name if scene != null else "?"


func _issue(text: String) -> void:
	if not _issues.has(text):
		_issues.append(text)
		printerr("DECK ISSUE (live): %s" % text)


## A picture and every check of the screen as it is.
func _check(screen: String, picture: bool = true) -> void:
	_screens += 1
	await _wait(0.3)
	if picture:
		await _shot(screen)
	var focusable: Array[Control] = []
	var texts: Array[Control] = []
	_collect(get_tree().root, focusable, texts)
	var owner: Control = get_viewport().gui_get_focus_owner()
	if owner == null and not _playing():
		_issue("%s: nothing has the focus" % screen)
	if owner != null:
		var reached: Dictionary[Control, bool] = _reachable(owner)
		for control: Control in focusable:
			if not reached.has(control):
				_issue("%s: %s cannot be reached" % [screen, _label_of(control)])
	var area: Rect2 = get_viewport().get_visible_rect()
	var scale: float = float(DisplayServer.window_get_size().y) / area.size.y
	for control: Control in texts:
		_check_text(screen, control, area, scale)


func _collect(node: Node, focusable: Array[Control], texts: Array[Control]) -> void:
	for child: Node in node.get_children():
		if child is CanvasItem and not (child as CanvasItem).visible:
			continue
		if child is Control:
			var control: Control = child
			if control.get_focus_mode_with_override() == Control.FOCUS_ALL:
				focusable.append(control)
			if (control is Label or control is Button) and not _text_of(control).is_empty():
				texts.append(control)
		_collect(child, focusable, texts)


## Every control the pad reaches from the focus, as the engine moves it.
func _reachable(start: Control) -> Dictionary[Control, bool]:
	var seen: Dictionary[Control, bool] = {start: true}
	var queue: Array[Control] = [start]
	while not queue.is_empty():
		var at: Control = queue.pop_back()
		for side: Side in _sides(at):
			var next: Control = at.find_valid_focus_neighbor(side)
			if next != null and not seen.has(next):
				seen[next] = true
				queue.append(next)
	return seen


func _check_text(screen: String, control: Control, area: Rect2, scale: float) -> void:
	var text: String = _text_of(control)
	var rect: Rect2 = control.get_global_rect()
	if rect.size.x < 1.0 or control.modulate.a < 0.05:
		return
	var what: String = "%s '%s'" % [control.get_class(), text.left(40).replace("\n", " ")]
	var font_size: int = control.get_theme_font_size(&"font_size")
	var shown: float = float(font_size) * scale * control.get_global_transform().get_scale().y
	if shown < SMALLEST_TEXT:
		_issue("%s: %s is %.1f px on screen" % [screen, what, shown])
	var scroll: ScrollContainer = _scroll_of(control)
	var bounds: Rect2 = scroll.get_global_rect() if scroll != null else area
	if rect.position.x < bounds.position.x - 2.0 or rect.end.x > bounds.end.x + 2.0:
		_issue("%s: %s runs off the side" % [screen, what])
	if (
		scroll == null
		and (rect.position.y < area.position.y - 2.0 or rect.end.y > area.end.y + 2.0)
	):
		_issue("%s: %s runs off the screen" % [screen, what])
	var panel: Control = _panel_of(control)
	if panel != null and scroll == null:
		var inside: Rect2 = panel.get_global_rect().grow(2.0)
		if not inside.encloses(rect):
			_issue("%s: %s spills out of its panel" % [screen, what])
	if control is Button:
		_check_card(screen, control as Button, text, font_size)
	if control is Label:
		var label: Label = control
		var cut: bool = label.text_overrun_behavior != TextServer.OVERRUN_NO_TRIMMING
		if cut and label.autowrap_mode == TextServer.AUTOWRAP_OFF:
			if _text_width(label, text, font_size) > rect.size.x + 1.0:
				_issue("%s: %s is cut" % [screen, what])
	if InputHints.device == InputGlyphs.Device.GAMEPAD:
		for word: String in DESK_WORDS:
			if (" %s " % text).contains(" %s" % word) and not _is_keyboard_column(control):
				_issue("%s: %s names a keyboard or mouse" % [screen, what])


## The labels laid over a left aligned button (price, level) must not cover its name.
func _check_card(screen: String, button: Button, text: String, font_size: int) -> void:
	if button.alignment != HORIZONTAL_ALIGNMENT_LEFT:
		return
	var box: StyleBox = button.get_theme_stylebox(&"normal")
	var width: float = _text_width(button, text, font_size)
	var middle: float = (
		(box.content_margin_top + button.size.y - maxf(box.content_margin_bottom, 0.0)) * 0.5
	)
	var name_rect: Rect2 = Rect2(maxf(box.content_margin_left, 0.0), middle - 4.0, width, 8.0)
	for child: Node in button.get_children():
		if child is Label and (child as Label).visible:
			var over: Label = child
			if Rect2(over.position, over.size).intersects(name_rect):
				_issue("%s: '%s' is covered by '%s'" % [screen, text, over.text])


func _text_width(control: Control, text: String, font_size: int) -> float:
	var font: Font = control.get_theme_font(&"font")
	return font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size).x


## The keyboard column of the settings shows keys on purpose.
func _is_keyboard_column(control: Control) -> bool:
	var node: Node = control
	while node != null:
		if node.name.begins_with("Binding") or node.name == "SettingsScreen":
			return true
		node = node.get_parent()
	return false


func _text_of(control: Control) -> String:
	if control is Label:
		return tr((control as Label).text)
	if control is Button:
		return tr((control as Button).text)
	return ""


func _label_of(control: Control) -> String:
	var text: String = _text_of(control)
	return "%s %s" % [control.name, ("'%s'" % text.left(30)) if not text.is_empty() else ""]


func _scroll_of(control: Control) -> ScrollContainer:
	var node: Node = control.get_parent()
	while node != null:
		if node is ScrollContainer:
			return node
		node = node.get_parent()
	return null


func _panel_of(control: Control) -> Control:
	var node: Node = control.get_parent()
	while node != null:
		if node is PanelContainer:
			return node
		node = node.get_parent()
	return null
