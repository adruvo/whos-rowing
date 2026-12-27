extends GdUnitTestSuite
## How a crew gets from one leg and one voyage to the next.


func test_after_the_end_the_crew_votes_for_another_voyage() -> void:
	var voyage: VoyageSim = VoyageSim.new(0, 3, 11)
	voyage.set_ready(0)
	assert_bool(voyage.is_everyone_ready()).is_false()
	voyage.phase = VoyageSim.Phase.ENDED
	voyage.set_ready(0)
	voyage.set_ready(1)
	assert_bool(voyage.is_everyone_ready()).is_false()
	voyage.away[2] = 1
	assert_bool(voyage.is_everyone_ready()).is_true()
	voyage.away.fill(1)
	assert_bool(voyage.is_everyone_ready()).is_false()


## A guest clicked twice on the pay slip. The second click used to count as "done" in the boatyard.
func test_a_late_click_on_the_pay_slip_does_not_close_the_yard() -> void:
	var voyage: VoyageSim = VoyageSim.new(0, 2, 11)
	voyage.phase = VoyageSim.Phase.RESULT
	voyage.set_ready(0, VoyageSim.Phase.RESULT)
	voyage.set_ready(1, VoyageSim.Phase.RESULT)
	assert_int(voyage.phase).is_equal(VoyageSim.Phase.SHOP)
	voyage.set_ready(1, VoyageSim.Phase.RESULT)
	voyage.set_ready(0, VoyageSim.Phase.SHOP)
	assert_int(voyage.phase).is_equal(VoyageSim.Phase.SHOP)
	voyage.set_ready(1, VoyageSim.Phase.SHOP)
	assert_int(voyage.phase).is_equal(VoyageSim.Phase.LEG)


## Nobody has to wait for one person who is making tea: the pay slip waits five seconds for the
## others, the boatyard fifteen once half of the crew is done.
func test_the_crew_moves_on_without_the_last_one() -> void:
	var voyage: VoyageSim = VoyageSim.new(0, 4, 11)
	assert_bool(voyage.wait(1.0)).is_false()
	voyage.phase = VoyageSim.Phase.RESULT
	assert_bool(voyage.wait(100.0)).is_false()
	voyage.set_ready(2)
	assert_bool(voyage.wait(0.1)).is_true()
	assert_float(voyage.hurry).is_equal(VoyageSim.SLIP_PATIENCE)
	assert_bool(voyage.wait(VoyageSim.SLIP_PATIENCE - 0.1)).is_false()
	assert_bool(voyage.wait(0.2)).is_true()
	assert_int(voyage.phase).is_equal(VoyageSim.Phase.SHOP)
	assert_float(voyage.hurry).is_equal(-1.0)
	voyage.set_ready(0)
	assert_bool(voyage.wait(100.0)).is_false()
	voyage.set_ready(1)
	assert_bool(voyage.wait(0.1)).is_true()
	assert_bool(voyage.wait(VoyageSim.YARD_PATIENCE - 1.0)).is_false()
	# Somebody buys at the last moment and gets time to look at it.
	voyage.coins = 1000
	voyage.upgrades = KitDefs.pack(["circus", "racer"])
	assert_str(voyage.buy("circus", 3)).is_empty()
	assert_float(voyage.hurry).is_equal(VoyageSim.BUYER_PATIENCE)
	assert_bool(voyage.wait(VoyageSim.BUYER_PATIENCE + 0.1)).is_true()
	assert_int(voyage.phase).is_equal(VoyageSim.Phase.LEG)
	assert_int(voyage.leg_index).is_equal(1)


func test_somebody_alone_is_never_hurried() -> void:
	var voyage: VoyageSim = VoyageSim.new(0, 2, 11)
	voyage.phase = VoyageSim.Phase.SHOP
	voyage.away[1] = 1
	assert_bool(voyage.wait(100.0)).is_false()
	assert_int(voyage.phase).is_equal(VoyageSim.Phase.SHOP)


func test_the_panel_counts_down_for_the_last_one() -> void:
	TranslationServer.set_locale("en")
	var panel: GamePanel = auto_free(GamePanel.new())
	panel.add_waiting()
	var state: Dictionary = {"names": ["Anna", "Bob"], "ready": [1, 0], "hurry": 12.0}
	panel.refresh(state)
	assert_str(panel._waiting.text).is_equal("Waiting for Bob, 12 s")
	panel._process(3.5)
	assert_str(panel._waiting.text).is_equal("Waiting for Bob, 9 s")
	state["hurry"] = -1.0
	panel.refresh(state)
	assert_str(panel._waiting.text).is_equal("Waiting for Bob")


func test_the_yard_patches_a_wreck_for_free_but_only_to_the_half() -> void:
	for hull: float in [5.0, 90.0]:
		var voyage: VoyageSim = VoyageSim.new(0, 1, 11)
		voyage.phase = VoyageSim.Phase.RESULT
		voyage.hull = hull
		voyage.leg.boat.hull = hull
		voyage.set_ready(0)
		assert_int(voyage.phase).is_equal(VoyageSim.Phase.SHOP)
		var least: float = voyage.hull_max() * DifficultyDefs.yard_hull(DifficultyDefs.Level.NORMAL)
		assert_float(voyage.hull_now()).is_equal_approx(maxf(hull, least), 0.01)


func test_a_purchase_names_its_buyer_in_the_state() -> void:
	var voyage: VoyageSim = VoyageSim.new(0, 3, 11)
	voyage.phase = VoyageSim.Phase.SHOP
	voyage.coins = 1000
	voyage.upgrades = {"circus": 2, "racer": 1}
	assert_int(VoyageState.number(VoyageState.build(voyage, [], []), "buys")).is_equal(0)
	assert_str(voyage.buy("circus", 2)).is_equal("")
	assert_str(voyage.buy("circus", 1)).is_equal("SHOP_OWNED")
	assert_str(voyage.buy("racer", 9)).is_equal("")
	var state: Dictionary = VoyageState.build(voyage, [], [])
	assert_int(VoyageState.number(state, "buys")).is_equal(2)
	assert_int(VoyageState.number(state, "buyer")).is_equal(BoatSpec.MAX_SEATS - 1)
	assert_str(VoyageState.text(state, "bought")).is_equal("racer")
	# Who bought what is news for the crew, not part of the saved voyage.
	assert_bool(voyage.to_dict().has("buys")).is_false()
	# Every other player is told, the buyer is not.
	state["names"] = ["Anna", "Bob", "Cyril", "Dana"]
	state["buyer"] = 1
	assert_str(GamePanels.purchase_news(state, 1, 0)).contains("Bob")
	assert_str(GamePanels.purchase_news(state, 1, 1)).is_empty()
	assert_str(GamePanels.purchase_news(state, 2, 0)).is_empty()
	assert_str(GamePanels.purchase_news(state, -1, 0)).is_empty()
	state["bought"] = "nothing"
	assert_str(GamePanels.purchase_news(state, 1, 0)).is_empty()


## The captain's game can end anywhere: the copy of the first leg starts the voyage again, the
## copy of a later one opens the yard before it, with everything that was bought there.
func test_a_voyage_saved_on_the_river_goes_on_with_that_leg() -> void:
	var voyage: VoyageSim = VoyageSim.create(1, 3, 77, 0, 0, DifficultyDefs.Level.WILD)
	var first: Dictionary = JSON.parse_string(JSON.stringify(voyage.to_dict()))
	assert_bool(VoyageSim.can_resume(first, true)).is_true()
	var again: VoyageSim = VoyageSim.from_dict(first, 2)
	assert_int(again.phase).is_equal(VoyageSim.Phase.LEG)
	assert_int(again.leg_index).is_equal(0)
	assert_int(again.difficulty).is_equal(DifficultyDefs.Level.WILD)
	assert_float(again.leg.river.length).is_equal(voyage.leg.river.length)
	voyage.phase = VoyageSim.Phase.SHOP
	voyage._open_yard()
	voyage.coins = 500
	assert_str(voyage.buy("tinker")).is_empty()
	voyage.choose_contract(voyage.offers[0])
	var yard: Dictionary = voyage.to_dict()
	for slot: int in 3:
		voyage.set_ready(slot)
	assert_int(voyage.phase).is_equal(VoyageSim.Phase.LEG)
	assert_int(voyage.leg_index).is_equal(1)
	assert_dict(voyage.to_dict()).is_equal(yard)
	var next: VoyageSim = VoyageSim.from_dict(voyage.to_dict(), 2)
	assert_int(next.phase).is_equal(VoyageSim.Phase.SHOP)
	assert_int(next.leg_index).is_equal(0)
	assert_str(next.contract).is_equal(voyage.contract)
