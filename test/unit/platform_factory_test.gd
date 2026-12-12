extends GdUnitTestSuite


func test_no_steam_gives_null_backend() -> void:
	var backend: PlatformBackend = PlatformFactory.select(null, 480, "")
	assert_object(backend).is_instanceof(NullBackend)
	assert_str(backend.backend_name()).is_equal("null")


func test_working_steam_gives_steam_backend() -> void:
	var backend: PlatformBackend = PlatformFactory.select(FakeSteam.new(), 480, "")
	assert_object(backend).is_instanceof(SteamBackend)
	assert_str(backend.player_name()).is_equal("Fake Player")


func test_steam_that_fails_to_init_falls_back() -> void:
	var steam: FakeSteam = FakeSteam.new()
	steam.init_status = 1
	var backend: PlatformBackend = PlatformFactory.select(steam, 480, "")
	assert_object(backend).is_instanceof(NullBackend)
	assert_bool(steam.calls.has("steamInitEx")).is_true()


func test_no_steam_switch() -> void:
	assert_bool(PlatformFactory.steam_disabled(PackedStringArray(), "")).is_false()
	assert_bool(PlatformFactory.steam_disabled(PackedStringArray(["--no-steam"]), "")).is_true()
	assert_bool(PlatformFactory.steam_disabled(PackedStringArray(["--x"]), "1")).is_true()
	assert_bool(PlatformFactory.steam_disabled(PackedStringArray(["--x"]), "0")).is_false()


func test_test_runs_use_the_null_backend() -> void:
	# CI has no Steam client. Locally the runner sets NO_STEAM=1 (tools/run_tests.cmd)
	# so unit tests never touch the player's real Steam account.
	var disabled: bool = OS.get_environment(PlatformFactory.NO_STEAM_ENVIRONMENT) == "1"
	if not disabled and PlatformFactory.steam_available():
		# Started by hand with Steam allowed: nothing to assert about the real client.
		return
	assert_object(PlatformFactory.create(480, "")).is_instanceof(NullBackend)
	assert_object(Platform.backend).is_instanceof(NullBackend)
	assert_object(Platform.iap).is_instanceof(NullIap)
	assert_bool(Platform.entitlements.is_demo()).is_false()
