class_name LeaderboardEntry
extends RefCounted
## One row of a leaderboard, the same shape for every backend.

var rank: int = 0
var player_id: String = ""
var player_name: String = ""
var score: int = 0
var details: PackedInt32Array = PackedInt32Array()
var is_local_player: bool = false


static func create(
	entry_rank: int, id: String, display_name: String, entry_score: int, is_local: bool
) -> LeaderboardEntry:
	var entry: LeaderboardEntry = LeaderboardEntry.new()
	entry.rank = entry_rank
	entry.player_id = id
	entry.player_name = display_name
	entry.score = entry_score
	entry.is_local_player = is_local
	return entry
