extends GdUnitTestSuite
## The part of a game scene that hears of a new captain goes away with the scene.


func test_a_session_does_not_hold_the_scene_it_was_rowed_in() -> void:
	var game: Game = Game.new()
	var net: NetSession = NetSession.new()
	var helm: HelmChange = HelmChange.new(game, net, false)
	var here: WeakRef = weakref(helm)
	helm = null
	assert_object(here.get_ref()).is_null()
	var session: WeakRef = weakref(net)
	net = null
	assert_object(session.get_ref()).is_null()
	game.free()
