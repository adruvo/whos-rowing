class_name DailyScreen
extends MenuModal
## Today's daily river: which river and twist, the own best of the day, the crew board, and
## the button to row it. The board is read from the platform; nothing is written to it while
## the game runs as the Steam test app.

const BOARD_ROWS: int = 6

var _board: VBoxContainer
var _today: int = 0


func _ready() -> void:
	name = "DailyScreen"
	_today = DailyDefs.day_of(int(Time.get_unix_time_from_system()))
	frame("MENU_DAILY_TITLE", 900.0)
	var full: bool = Platform.entitlements.is_full_game()
	var twist: String = DailyDefs.twist_of(_today)
	var river: Label = add_text(
		(
			"%s - %s"
			% [
				tr(RiverDefs.name_key(DailyDefs.river_of(_today, full))),
				tr(DailyDefs.name_key(twist))
			]
		),
		"SectionLabel",
		false
	)
	river.name = "River"
	add_text(DailyDefs.description_key(twist), "")
	add_text(DailyScreen.pair_text(_today), "AccentLabel", false).name = "Pair"
	add_text(DailyScreen.kits_text(_today), "", false).name = "Kits"
	add_text("MENU_DAILY_TEXT")
	var best: int = SaveProfile.daily_best(Save.data, _today)
	var tries: int = SaveProfile.daily_tries(Save.data, _today)
	var mine: String = tr("MENU_DAILY_NONE")
	if tries > 0:
		mine = tr("MENU_DAILY_BEST").format({"score": best, "tries": tries})
	add_text(mine, "AccentLabel", false).name = "Best"
	var caption: Label = add_text("MENU_DAILY_BOARD", "SectionLabel")
	caption.name = "BoardTitle"
	_board = VBoxContainer.new()
	_board.name = "Board"
	_board.add_theme_constant_override("separation", 4)
	column.add_child(_board)
	if not _shared_board():
		add_text("MENU_DAILY_BOARD_OFF").name = "BoardOff"
	var row: Button = add_button("MENU_DAILY_ROW", true)
	row.name = "Row"
	row.pressed.connect(_on_row)
	var back: Button = add_button("COMMON_BACK", false)
	back.name = "Back"
	back.pressed.connect(close)
	finish()
	UiOverlay.focus(row)
	Platform.backend.leaderboard_received.connect(_on_board)
	Platform.backend.fetch_top(DailyDefs.board(_today), BOARD_ROWS)


## "Out today: Bartholomew, and Lady Gertrude".
static func pair_text(day: int) -> String:
	var pair: Vector2i = DailyDefs.pair_of(day)
	return (
		TranslationServer
		. translate("MENU_DAILY_PAIR")
		. format(
			{
				"first": TranslationServer.translate(TroubleDefs.name_key(pair.x)),
				"second": TranslationServer.translate(TroubleDefs.name_key(pair.y)),
			}
		)
	)


static func kits_text(day: int) -> String:
	var kits: PackedStringArray = KitDefs.of_day(day)
	return (
		TranslationServer
		. translate("MENU_DAILY_KITS")
		. format(
			{
				"first": TranslationServer.translate(KitDefs.name_key(kits[0])),
				"second": TranslationServer.translate(KitDefs.name_key(kits[1])),
			}
		)
	)


## True when the scores of other crews can be on the board: a real Steam app, not the test one.
static func _shared_board() -> bool:
	return Platform.backend.backend_name() == "steam" and GameConfig.STEAM_APP_ID != 480


func _exit_tree() -> void:
	if Platform.backend.leaderboard_received.is_connected(_on_board):
		Platform.backend.leaderboard_received.disconnect(_on_board)


func _on_board(board: String, entries: Array[LeaderboardEntry], success: bool) -> void:
	if board != DailyDefs.board(_today) or not success:
		return
	for child: Node in _board.get_children():
		child.queue_free()
	for entry: LeaderboardEntry in entries.slice(0, BOARD_ROWS):
		var line: HBoxContainer = HBoxContainer.new()
		var who: Label = Label.new()
		who.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		who.text = "%d.  %s" % [entry.rank, entry.player_name]
		who.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		who.clip_text = true
		line.add_child(who)
		var score: Label = Label.new()
		score.theme_type_variation = &"AccentLabel"
		score.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		score.text = str(entry.score)
		line.add_child(score)
		_board.add_child(line)


func _on_row() -> void:
	Audio.play_ui(&"ui_confirm")
	var full: bool = Platform.entitlements.is_full_game()
	GameSession.start_solo(DailyDefs.river_of(_today, full))
	GameSession.choose(0, DifficultyDefs.Level.NORMAL, _today)
	SceneRouter.go_to_game()
