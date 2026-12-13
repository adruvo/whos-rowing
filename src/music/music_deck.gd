class_name MusicDeck
extends RefCounted
## One theme that is playing: all its stems in one AudioStreamSynchronized, so they can
## never drift apart, and the fades of the layers and of the whole theme.

const SILENT_DB: float = -80.0

var theme: MusicTheme
var player: AudioStreamPlayer
## Loudness of the whole theme 0..1, moves towards fade_target.
var fade: float = 0.0
var fade_target: float = 1.0
var fade_seconds: float = 1.0

var _mix: AudioStreamSynchronized = AudioStreamSynchronized.new()
var _levels: PackedFloat32Array = PackedFloat32Array()
var _targets: PackedFloat32Array = PackedFloat32Array()


func _init(
	new_theme: MusicTheme, streams: Array[AudioStreamWAV], new_player: AudioStreamPlayer
) -> void:
	theme = new_theme
	player = new_player
	_mix.stream_count = streams.size()
	for index: int in streams.size():
		_mix.set_sync_stream(index, streams[index])
		_levels.append(theme.layers[index].start_level)
		_targets.append(theme.layers[index].start_level)
		_apply(index)
	player.stream = _mix


func stream() -> AudioStreamSynchronized:
	return _mix


func set_level(layer: StringName, level: float) -> void:
	var index: int = theme.layer_index(layer)
	if index >= 0:
		_targets[index] = clampf(level, 0.0, 1.0)


## The level a layer has right now (wanted = false) or is moving to.
func level(layer: StringName, wanted: bool = false) -> float:
	var index: int = theme.layer_index(layer)
	if index < 0:
		return 0.0
	return _targets[index] if wanted else _levels[index]


## Layers jump to their levels, for a theme that has not been heard yet.
func snap_levels() -> void:
	for index: int in _levels.size():
		_levels[index] = _targets[index]
		_apply(index)


func fade_to(target: float, seconds: float) -> void:
	fade_target = target
	fade_seconds = maxf(seconds, 0.02)


## Moves all fades. Returns false when the theme has faded out completely.
func advance(delta: float) -> bool:
	fade = move_toward(fade, fade_target, delta / fade_seconds)
	var step: float = delta / maxf(theme.layer_fade, 0.05)
	for index: int in _levels.size():
		if _levels[index] != _targets[index]:
			_levels[index] = move_toward(_levels[index], _targets[index], step)
			_apply(index)
	return fade > 0.0 or fade_target > 0.0


## Seconds since the last line of a grid that divides the bar into parts.
func since_grid(parts: int) -> float:
	var grid: float = theme.bar_seconds / float(maxi(parts, 1))
	return fposmod(position(), grid)


## Where in the loop the theme is, in seconds.
func position() -> float:
	if not player.playing:
		return 0.0
	return player.get_playback_position() + AudioServer.get_time_since_last_mix()


func _apply(index: int) -> void:
	var now: float = _levels[index]
	_mix.set_sync_stream_volume(index, linear_to_db(now) if now > 0.0001 else SILENT_DB)
