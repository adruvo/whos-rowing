class_name DevTools
extends RefCounted
## Starts development tools from user command line arguments (after "--"):
##   --autoplay=smoke   scripted visual playtest with screenshots (tools/autoplay.gd)
##   --tour=progress    what a returning player sees, with screenshots (tools/tour.gd)
##   --pages=ways       every crossroads and album that can come, as pictures (tools/page_tour.gd)
##   --deck=evening     a Steam Deck evening with the pad only (tools/deck_tour.gd)
##   --first=7          the first minutes of a new player (tools/first_minutes.gd)
##   --evening=10       a crew of four in one window (tools/crew_evening.gd)
##   --look=all         the same moments of every river, to compare builds (tools/look_tour.gd)
##   --moments=0        the funny moments of a river as frame sequences (tools/moments.gd)
##   --meet=goose       somebody who makes trouble, as frames (tools/trouble_film.gd)
##   --fork=mill        an arm of an island or a pier, as frames (tools/fork_film.gd)
##   --film=3           a rough leg as pictures and numbers of the camera (tools/film.gd)
##   --court=0          four players with errands and the river court after it (tools/court_film.gd)
##   --photos=3         a voyage of four and its photo album (tools/album_film.gd)
##   --places=0         four players at the places of the boat (tools/station_film.gd)
##   --netplay=host     network playtest, also =guest1 to =guest3 (tools/netplay.gd)
##   --trouble=host     crashes, late guests, kicks (tools/net_trouble.gd)
##   --handover=ann     the captain is gone (tools/net_handover.gd)
##   --stalls=host      frozen machines and cut lines (tools/net_stalls.gd)
##   --bench=2000       performance bench with N pooled objects (tools/bench.gd)
##   --hitches=3        load times and frames over 50 ms (tools/hitches.gd)
##   --splash           takes the pictures of the start (tools/build_splash.gd)
## The tools folder is not exported, so release builds ignore these arguments.

const TOOLS: Dictionary[String, String] = {
	"--autoplay": "res://tools/autoplay.gd",
	"--tour": "res://tools/tour.gd",
	"--voyage": "res://tools/voyage_tour.gd",
	"--pages": "res://tools/page_tour.gd",
	"--first": "res://tools/first_minutes.gd",
	"--evening": "res://tools/crew_evening.gd",
	"--deck": "res://tools/deck_tour.gd",
	"--look": "res://tools/look_tour.gd",
	"--moments": "res://tools/moments.gd",
	"--meet": "res://tools/trouble_film.gd",
	"--fork": "res://tools/fork_film.gd",
	"--film": "res://tools/film.gd",
	"--court": "res://tools/court_film.gd",
	"--photos": "res://tools/album_film.gd",
	"--places": "res://tools/station_film.gd",
	"--netplay": "res://tools/netplay.gd",
	"--trouble": "res://tools/net_trouble.gd",
	"--handover": "res://tools/net_handover.gd",
	"--stalls": "res://tools/net_stalls.gd",
	"--bench": "res://tools/bench.gd",
	"--hitches": "res://tools/hitches.gd",
	"--splash": "res://tools/build_splash.gd",
}

## Tests set this so a window that loses focus does not open the pause menu mid-test.
static var force_automated: bool = false


## Value of "--name=value" in the arguments, "" when absent. "--name" alone gives "1".
static func argument(arguments: PackedStringArray, name: String) -> String:
	for raw: String in arguments:
		if raw == name:
			return "1"
		if raw.begins_with(name + "="):
			return raw.substr(name.length() + 1)
	return ""


## True when a script drives the game instead of a player: a dev tool from the command
## line, or a test that set force_automated. The game then does not pause itself when
## the window loses focus.
static func is_automated() -> bool:
	if force_automated:
		return true
	var arguments: PackedStringArray = OS.get_cmdline_user_args()
	for flag: String in TOOLS:
		if not argument(arguments, flag).is_empty():
			return true
	return false


static func attach_if_requested(host: Node) -> void:
	var arguments: PackedStringArray = OS.get_cmdline_user_args()
	for flag: String in TOOLS:
		var value: String = argument(arguments, flag)
		if value.is_empty() or not ResourceLoader.exists(TOOLS[flag]):
			continue
		var script: GDScript = load(TOOLS[flag])
		var tool_node: Node = script.new()
		tool_node.set("argument", value)
		host.add_child.call_deferred(tool_node)
