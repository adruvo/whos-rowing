class_name MenuRooms
extends MenuDoors
## The screens and voyages behind the buttons of the main menu (MenuDoors says why it is apart).

const SETTINGS_SCENE: PackedScene = preload("res://src/ui/settings/settings_screen.tscn")


func can_continue() -> bool:
	return VoyageSim.can_resume(SaveProfile.voyage(Save.data), Platform.entitlements.is_full_game())


func continue_voyage() -> void:
	var saved: Dictionary = SaveProfile.voyage(Save.data)
	GameSession.start_solo(maxi(VoyageSim.saved_river(saved), 0), saved)
	SceneRouter.go_to_game()


func first_voyage(river: int) -> void:
	GameSession.start_solo(river)
	GameSession.choose(0, DifficultyDefs.Level.NORMAL, -1, KitDefs.FIRST, 0)
	SceneRouter.go_to_game()


func voyage_screen(river: int) -> Control:
	var screen: VoyageScreen = VoyageScreen.new()
	screen.river = river
	return screen


func lobby_screen(river: int, invite: String, crew: Dictionary) -> Control:
	var screen: LobbyScreen = LobbyScreen.new()
	screen.river = river
	screen.invite = invite
	screen.rejoin = crew
	return screen


func follow_invite(screen: Node, invite: String) -> void:
	if screen is LobbyScreen:
		var lobby: LobbyScreen = screen
		lobby.follow_invite(invite)


func daily_screen() -> Control:
	return DailyScreen.new()


func logbook_screen() -> Control:
	return LogbookScreen.new()


func settings_screen() -> Control:
	return SETTINGS_SCENE.instantiate()
