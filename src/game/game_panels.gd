class_name GamePanels
extends RefCounted
## Builds the panel that belongs to a phase of the voyage and connects it to the game.


## Null while the crew is on a leg.
static func make(game: Game, phase: int, new_hats: PackedStringArray, is_best: bool) -> GamePanel:
	match phase:
		VoyageSim.Phase.RESULT:
			var result: ResultPanel = ResultPanel.new()
			result.setup(game.state)
			result.continue_pressed.connect(game.command_ready)
			Audio.play_sfx(&"fanfare")
			return result
		VoyageSim.Phase.SHOP:
			var shop: ShopPanel = ShopPanel.new()
			shop.setup(game.state)
			shop.buy_pressed.connect(game.command_buy)
			shop.contract_pressed.connect(game.command_contract)
			shop.continue_pressed.connect(game.command_ready)
			return shop
		VoyageSim.Phase.ENDED:
			var end: EndPanel = EndPanel.new()
			end.setup(game.state, new_hats, game.voyage != null, is_best, game.keeper())
			end.again_pressed.connect(game.command_ready)
			end.menu_pressed.connect(game.leave_to_menu)
			var won: bool = VoyageState.flag(game.state, "won")
			Audio.music.sting(MusicBook.WON if won else MusicBook.LOST)
			return end
	return null
