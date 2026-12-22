class_name MenuDoors
extends RefCounted
## Where the buttons of the main menu lead. The menu knows only this list; what is behind it
## (MenuRooms) needs the rules, the net and the pictures of the game, and is loaded when the first
## button is pressed or, before that, by a thread while the menu waits. So the menu opens fast.

const ROOMS: String = "res://src/ui/main_menu/menu_rooms.gd"


## The rooms themselves, loaded now when no thread has done it yet.
static func open() -> MenuDoors:
	var script: GDScript = load(ROOMS)
	return script.new()


## True when the saved voyage can be rowed on in this build.
func can_continue() -> bool:
	return false


func continue_voyage() -> void:
	pass


## The very first voyage: nothing to choose.
func first_voyage(_river: int) -> void:
	pass


func voyage_screen(_river: int) -> Control:
	return null


## The crew screen. invite: a platform lobby to join, crew: the last crew to go back to.
func lobby_screen(_river: int, _invite: String, _crew: Dictionary) -> Control:
	return null


## Hands an invite to a crew screen that is open already.
func follow_invite(_screen: Node, _invite: String) -> void:
	pass


func daily_screen() -> Control:
	return null


func logbook_screen() -> Control:
	return null


func settings_screen() -> Control:
	return null
