class_name MusicPlayer
extends Node
## Plays MusicThemes: loops with layers that fade with the game, crossfades between themes,
## stings on top, ducking under loud sounds. While the tree is paused the music goes on
## quietly, so nothing restarts after a pause.
##
## Themes are rendered on an own low priority thread the first time they are needed and
## then read from MusicCache. play() never blocks: the theme fades in when it is ready.
## All fades use real time, so game speed and hit-stop do not change the music.

signal theme_ready(id: StringName)

const BUS: StringName = &"Music"
const STING_PLAYERS: int = 2
const HIT_PLAYERS: int = 4
const DUCK_ATTACK: float = 0.05
const DUCK_RELEASE: float = 0.7
const DIM_SECONDS: float = 0.35
const DIM_LEVEL: float = 0.4
## A one-shot that comes this shortly after a line of the grid plays at once.
const GRID_SLACK: float = 0.045

var cache: MusicCache = MusicCache.new()
## Milliseconds the last theme took to read or render, and where it came from.
var last_load: Dictionary[String, Variant] = {}

var _themes: Dictionary[StringName, MusicTheme] = {}
var _streams: Dictionary[StringName, Array] = {}
var _order: Array[StringName] = []
var _wanted: StringName = &""
var _wanted_fade: float = 1.0
var _levels: Dictionary[StringName, float] = {}
var _deck: MusicDeck
var _leaving: Array[MusicDeck] = []
var _stings: Array[AudioStreamPlayer] = []
var _next_sting: int = 0
var _hits: Array[AudioStreamPlayer] = []
var _next_hit: int = 0
## Seconds until a one-shot plays.
var _waiting: Array[float] = []
var _waiting_ids: Array[StringName] = []
var _duck: float = 0.0
var _duck_target: float = 0.0
var _duck_hold: float = 0.0
var _dim: float = 1.0
var _last_usec: int = 0
var _thread: Thread
var _lock: Mutex = Mutex.new()
## Themes the thread still has to load. Shared with the thread, like _busy: use _lock.
var _queue: Array[StringName] = []
var _busy: bool = false
## Themes that were handed to the thread at any time.
var _asked: Dictionary[StringName, bool] = {}
var _renderer: MusicRenderer = MusicRenderer.new()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_last_usec = Time.get_ticks_usec()
	for index: int in STING_PLAYERS:
		_stings.append(_make_player())
	for index: int in HIT_PLAYERS:
		_hits.append(_make_player())


func _exit_tree() -> void:
	_renderer.cancelled = true
	_join()


func _process(delta: float) -> void:
	var now: int = Time.get_ticks_usec()
	var passed: float = minf(float(now - _last_usec) / 1000000.0, 0.1)
	_last_usec = now
	# The movie writer runs on its own clock.
	if not Engine.get_write_movie_path().is_empty():
		passed = delta / maxf(Engine.time_scale, 0.01)
	advance(passed)


## Gives the player its music. Nothing is rendered before the first play() or prepare().
func setup(themes: Array[MusicTheme]) -> void:
	for theme: MusicTheme in themes:
		_themes[theme.id] = theme
		_order.append(theme.id)


## Makes this the theme that plays. Does nothing when it already plays, so every screen can
## ask for its theme without restarting it. The old theme plays on until this one is ready.
func play(id: StringName, fade_seconds: float = 1.6) -> void:
	if id == _wanted or not _themes.has(id):
		return
	_wanted = id
	_wanted_fade = fade_seconds
	_levels.clear()
	if _is_on_deck() or _return_to(id, fade_seconds):
		return
	if _streams.has(id):
		_start(id)
	else:
		prepare(id)


func stop(fade_seconds: float = 1.0) -> void:
	_wanted = &""
	_retire(fade_seconds)


## Id of the theme that plays or is about to, empty when the music is off.
func current() -> StringName:
	return _wanted


## True when the current theme can be heard (its stems are ready).
func is_sounding() -> bool:
	return _is_on_deck() and _deck.player.playing


## Steps in a bar of the theme that is heard: the lines something played by hand falls on.
func steps() -> int:
	return _deck.theme.steps_per_bar if _deck != null else 1


## Loudness 0..1 a layer of the current theme fades to.
func set_level(layer: StringName, level: float) -> void:
	_levels[layer] = level
	if _is_on_deck():
		_deck.set_level(layer, level)


func set_levels(levels: Dictionary[StringName, float]) -> void:
	for layer: StringName in levels:
		set_level(layer, levels[layer])


## The level a layer has at the moment, or the one it fades to.
func level(layer: StringName, wanted: bool = false) -> float:
	if not _is_on_deck():
		return _levels.get(layer, 0.0) if wanted else 0.0
	return _deck.level(layer, wanted)


## Plays a theme that does not loop over the music, which steps back meanwhile.
func sting(id: StringName, duck_depth: float = 0.75) -> void:
	if not _streams.has(id):
		prepare(id)
		return
	_next_sting = _play_once(_stings, _next_sting, id)
	if duck_depth > 0.0:
		duck(duck_depth, _themes[id].seconds())


## Plays a short one-shot on the next line of a grid with that many parts per bar, so
## something the player does lands in time with the music. Two calls for the same line are
## one hit.
func hit(id: StringName, grid_parts: int) -> void:
	if _waiting_ids.has(id):
		return
	if not _streams.has(id):
		prepare(id)
		return
	var wait: float = 0.0
	if _deck != null and _deck.player.playing:
		var grid: float = _deck.theme.bar_seconds / float(maxi(grid_parts, 1))
		var since: float = _deck.since_grid(grid_parts)
		wait = grid - since if since > GRID_SLACK else 0.0
	_waiting.append(wait)
	_waiting_ids.append(id)


## Lowers the music by depth (0..1) for a moment, under a sound that has to be heard.
func duck(depth: float, seconds: float) -> void:
	_duck_target = maxf(_duck_target, clampf(depth, 0.0, 1.0))
	_duck_hold = maxf(_duck_hold, seconds)


## Everything that scales the music right now except its own fades.
func loudness() -> float:
	return _dim * (1.0 - _duck)


func is_ready_to_play(id: StringName) -> bool:
	return _streams.has(id)


## The stems of a theme, empty while it is not ready. For tests and tools.
func streams_of(id: StringName) -> Array[AudioStreamWAV]:
	var found: Array[AudioStreamWAV] = []
	if _streams.has(id):
		found.assign(_streams[id])
	return found


## Puts a theme first in the queue of the render thread; all others follow after it.
func prepare(id: StringName) -> void:
	if not _themes.has(id) or _streams.has(id):
		return
	_lock.lock()
	if _queue.has(id) or not _asked.has(id):
		_queue.erase(id)
		_queue.push_front(id)
		_asked[id] = true
	for other: StringName in _order:
		if not _asked.has(other) and not _themes[other].on_demand:
			_queue.append(other)
			_asked[other] = true
	var start_thread: bool = not _busy and not _queue.is_empty()
	_busy = _busy or start_thread
	_lock.unlock()
	if start_thread:
		_join()
		_thread = Thread.new()
		_thread.start(_work, Thread.PRIORITY_LOW)


## One step of all fades. Called every frame with real seconds.
func advance(delta: float) -> void:
	var paused: bool = is_inside_tree() and get_tree().paused
	_dim = move_toward(_dim, DIM_LEVEL if paused else 1.0, delta / DIM_SECONDS)
	_duck_hold = maxf(_duck_hold - delta, 0.0)
	if _duck_hold <= 0.0:
		_duck_target = 0.0
	var pace: float = DUCK_ATTACK if _duck_target > _duck else DUCK_RELEASE
	_duck = move_toward(_duck, _duck_target, delta / pace)
	_play_waiting(delta)
	if _deck != null:
		_deck.advance(delta)
		_deck.player.volume_linear = _curve(_deck.fade) * loudness()
	for index: int in range(_leaving.size() - 1, -1, -1):
		var old: MusicDeck = _leaving[index]
		if old.advance(delta):
			old.player.volume_linear = _curve(old.fade) * loudness()
		else:
			old.player.queue_free()
			_leaving.remove_at(index)
			_forget(old.theme)


func _play_waiting(delta: float) -> void:
	for index: int in range(_waiting.size() - 1, -1, -1):
		_waiting[index] -= delta
		if _waiting[index] <= 0.0:
			_next_hit = _play_once(_hits, _next_hit, _waiting_ids[index])
			_waiting.remove_at(index)
			_waiting_ids.remove_at(index)


func _play_once(players: Array[AudioStreamPlayer], next: int, id: StringName) -> int:
	var player: AudioStreamPlayer = players[next]
	player.stream = streams_of(id)[0]
	player.play()
	return (next + 1) % players.size()


## Equal power, so a crossfade has no hole in the middle.
static func _curve(fade: float) -> float:
	return sin(fade * PI * 0.5)


## False while the theme before the wanted one plays on because the wanted one is not ready.
func _is_on_deck() -> bool:
	return _deck != null and _deck.theme.id == _wanted


## Takes the stems of a big theme that has faded out from the memory.
func _forget(theme: MusicTheme) -> void:
	if not theme.on_demand or theme.id == _wanted:
		return
	_streams.erase(theme.id)
	_lock.lock()
	_asked.erase(theme.id)
	_lock.unlock()


func _retire(fade_seconds: float) -> void:
	if _deck == null:
		return
	_deck.fade_to(0.0, fade_seconds)
	_leaving.append(_deck)
	_deck = null


## Takes back a theme that is still fading out instead of starting it again.
func _return_to(id: StringName, fade_seconds: float) -> bool:
	for old: MusicDeck in _leaving:
		if old.theme.id == id:
			_retire(fade_seconds)
			_leaving.erase(old)
			_deck = old
			_deck.fade_to(1.0, fade_seconds)
			return true
	return false


func _start(id: StringName) -> void:
	_retire(_wanted_fade)
	var player: AudioStreamPlayer = _make_player()
	player.volume_linear = 0.0
	_deck = MusicDeck.new(_themes[id], streams_of(id), player)
	for layer: StringName in _levels:
		_deck.set_level(layer, _levels[layer])
	_deck.snap_levels()
	_deck.fade_to(1.0, _wanted_fade)
	player.play()


func _make_player() -> AudioStreamPlayer:
	var player: AudioStreamPlayer = AudioStreamPlayer.new()
	player.bus = BUS
	add_child(player)
	return player


func _join() -> void:
	if _thread != null and _thread.is_started():
		_thread.wait_to_finish()


## Runs on the thread: reads or renders one theme after the other until the queue is empty.
func _work() -> void:
	while not _renderer.cancelled:
		_lock.lock()
		var id: StringName = &"" if _queue.is_empty() else _queue.pop_front()
		_busy = id != &""
		_lock.unlock()
		if id == &"":
			return
		var theme: MusicTheme = _themes[id]
		var started: int = Time.get_ticks_msec()
		var streams: Array[AudioStreamWAV] = cache.read(theme)
		var cached: bool = not streams.is_empty()
		if not cached:
			streams = render_streams(theme, _renderer)
			if streams.is_empty():
				return
			cache.write(theme, streams, MusicRenderer.frames_of(theme))
		_on_loaded.call_deferred(id, streams, Time.get_ticks_msec() - started, cached)


static func render_streams(theme: MusicTheme, renderer: MusicRenderer) -> Array[AudioStreamWAV]:
	var streams: Array[AudioStreamWAV] = []
	for stem: MusicStem in renderer.render(theme):
		streams.append(stem.to_stream(theme.loops))
	return streams


func _on_loaded(
	id: StringName, streams: Array[AudioStreamWAV], milliseconds: int, cached: bool
) -> void:
	_streams[id] = streams
	last_load = {"id": id, "ms": milliseconds, "cached": cached}
	if id == _wanted and not _is_on_deck():
		_start(id)
	theme_ready.emit(id)
