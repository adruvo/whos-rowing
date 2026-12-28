class_name GamePanels
extends RefCounted
## Builds the panel that belongs to a phase of the voyage and connects it to the game.

## The river court sits: it comes before the pay slip or the end, like a phase of its own.
const COURT: int = 10


## The phase whose panel is open now.
static func phase_of(state: Dictionary) -> int:
	if not VoyageState.dictionary(state, "court").is_empty():
		return COURT
	return VoyageState.number(state, "phase")


## Null while the crew is on a leg.
static func make(game: Game, phase: int, new_hats: PackedStringArray, is_best: bool) -> GamePanel:
	match phase:
		COURT:
			var court: CourtPanel = CourtPanel.new()
			court.setup(game.state, game.fault)
			court.continue_pressed.connect(game.command_ready)
			return court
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
		VoyageSim.Phase.CROSSROADS:
			var ways: CrossroadsPanel = CrossroadsPanel.new()
			ways.setup(game.state)
			ways.way_pressed.connect(game.command_contract)
			return ways
		VoyageSim.Phase.ENDED:
			var end: EndPanel = EndPanel.new()
			end.setup(game.state, new_hats, game.voyage != null, is_best, game.keeper())
			end.again_pressed.connect(game.command_ready)
			end.menu_pressed.connect(game.leave_to_menu)
			end.ready.connect(game.fault.show_album.bind(end))
			var won: bool = VoyageState.flag(game.state, "won")
			Audio.music.sting(MusicBook.WON if won else MusicBook.LOST)
			return end
	return null


## The line that tells this player that somebody else bought a part, "" when there is no
## news. seen: the purchases of the voyage already told, -1 before the first state.
static func purchase_news(state: Dictionary, seen: int, my_slot: int) -> String:
	var buyer: int = VoyageState.number(state, "buyer")
	var id: String = VoyageState.text(state, "bought")
	if seen < 0 or VoyageState.number(state, "buys") <= seen or buyer == my_slot:
		return ""
	if ShopCatalog.index_of(id) < 0:
		return ""
	var names: PackedStringArray = VoyageState.strings(state, "names")
	var who: String = names[buyer] if buyer >= 0 and buyer < names.size() else "LOBBY_ROWER"
	return TranslationServer.translate("SHOP_BOUGHT_BY").format(
		{
			"name": TranslationServer.translate(who),
			"item": TranslationServer.translate(ShopCatalog.name_key(id))
		}
	)


## Says the purchase news in the boatyard, or as a toast when the yard is not open.
static func announce(panel: GamePanel, news: String, id: String) -> void:
	Audio.play_sfx(&"coin", 0.05)
	if panel is ShopPanel:
		var shop: ShopPanel = panel
		shop.announce(news, id)
	else:
		Events.toast_requested.emit(news)
