class_name HudFeed
extends RefCounted
## Brings what is on the river to the HUD, the name tags, the hints and the calls, once per frame.

var _game: Game


func _init(game: Game) -> void:
	_game = game


## sailed: seconds since the leg left the dock. may_call: this player's keys open the wheel.
func show(
	shown: LegSnapshot, me: int, sailed: float, has_panel: bool, is_holding: bool, may_call: bool
) -> void:
	var world: WorldView = _game.world
	var hud: Hud = _game.hud
	var river: River = _game.river()
	if world.crate_count() != shown.crate_type.size():
		world.setup_crates(shown.crate_type)
	var seated: bool = me < shown.player_state.size() and not has_panel
	seated = seated and shown.player_state[me] == CrewMember.State.SEATED
	hud.update_leg(shown, river.share_at(shown.boat_position.y), me if seated else -1)
	var names: PackedStringArray = VoyageState.strings(_game.state, "names")
	if seated and not world.camera.is_position_behind(world.oar_side(me)):
		var blade: Vector2 = world.camera.unproject_position(world.oar_side(me))
		hud.place_ring(blade, world.crew_on_screen())
	hud.keep_clear(world.crew_on_screen())
	_game.tags.update(shown, me, names, sailed)
	if _game.curtain.notice().is_empty():
		GameHints.apply(hud, shown, me, names, sailed, river, has_panel or is_holding)
	else:
		hud.set_banner("")
	_game.calls.update(shown, may_call)
