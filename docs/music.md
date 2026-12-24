# Music

All music is composed for this game, written as data and rendered by code. There are no audio
files in the repository. `src/music/` is a module that does not know the game; `MusicBook`
(`src/data/music_book.gd`) holds the compositions and `RiverMood` turns the state of the game
into layer levels.

```
MusicBook -> MusicTheme -> MusicRenderer -> MusicStem -> AudioStreamWAV (QOA) -> MusicCache
 (notes)     (layers,       (MusicVoices,    (samples)    one per layer         user://music
              parts)         room, balance)                    |
                                                    MusicDeck (AudioStreamSynchronized)
                                                               |
                          RiverMood levels ---------> MusicPlayer ---> Music bus
```

| Theme | Where | Key, tempo, length | Layers |
| --- | --- | --- | --- |
| `mooring` | menu, crew screen | C major, slow waltz, 49.1 s | bed, tune |
| `crooked` | the voyage | C major, 6/8, 51.2 s | bed, tune, bells, drums, rapids |
| `falls` | over the edge of a waterfall | sting, 2.4 s | |
| `won`, `lost` | end of the voyage | stings, 5 s | |
| `stroke_left`, `stroke_right` | every oar stroke | one drum hit | |

One bar of `crooked` is 32 ticks, the stroke of a steady crew (`AutoPilot.BEAT`), so a crew in
rhythm rows with the band. The strokes themselves are drum hits: `Audio.stroke` puts each on the
next half eighth, at most 90 ms later, and both oars of a synced stroke fall on one line. The
tempo does not bend to the crew. `RiverMood` turns the sync meter into `drums` and `bells` and the
roughness of the water into `rapids`; it reads only what a guest also sees, so the music works in
every mode.

Four rowers, splashes and thunks at once can exceed full scale (they did before there was music),
so the Master bus has a hard limiter at -0.5 dB.

## How it plays

- `Audio.music` is the `MusicPlayer`. Every screen calls `Audio.music.play(id)`; asking for the
  theme that already plays does nothing, so a scene change never restarts it. Two themes
  crossfade.
- `set_levels({layer: 0..1})` fades layers. All layers of a theme run in one
  `AudioStreamSynchronized`, they cannot drift apart.
- `sting(id)` plays a theme that does not loop on top and ducks the music. `hit(id, parts)`
  plays a one-shot on the next line of a grid of the bar.
- `duck(depth, seconds)` makes room for loud sounds. `Audio.DUCKS` lists which ones do it.
- While the tree is paused the music goes on at 40 percent.
- Fades use real time and streams ignore `Engine.time_scale`: game speed changes nothing.
- Volume: the Music bus, driven by the existing music setting.

## Rendering

The first `play()` starts an own low priority thread (not the `WorkerThreadPool`, the game needs
that). It reads the theme from `user://music` or renders it, up to four layers at once but never
more than a quarter of the processor threads, then does the rest of the book. The theme fades
in when it is ready: on the first start the menu is silent for a few seconds.

No stroke begins hard: a plucked string is set swinging with its own overtones (not with noise) and rises in 5 ms, a mallet in 3, a drum in 2.5. Anything shorter
is heard as a tick, and so is one wrong sample, so two tests look at the biggest step between two neighbouring samples.

A loop is rendered as a circle: notes and reverb that run over the end continue at the start, so
nothing is faded at the seam. `MusicRenderer` scales the stems so that the full mix has the
loudness the theme asks for and no mix of layers can exceed 0.9 of full scale.

Without a sound device (`Dummy` driver: headless runs, tests, CI) `Audio` gives the player no
themes and nothing is rendered. So the CI playtest does not cover music inside the game; run
`tools\autoplay.cmd` on a computer with sound for that.

The cache key holds the whole composition and `MusicCache.VERSION`. **Raise `VERSION` after
changing a voice, the reverb or the mixing.** Wrong or damaged files are rendered again.

Measured on the development machine (16 threads, editor build, shared with other work):

| What | Value |
| --- | --- |
| Render all themes | about 12 s in the background (menu theme 5 s), once |
| Memory and disk | 8.0 MB (QOA; 16 bit samples would be 40 MB) |
| Mixing five layers | about 0.5 percent of one core |
| Start to the menu, before / first start / later starts | 3.28 s / 3.26 s / 2.55 s |
| Frame on the busiest leg, before / after, two runs each in turn | 1.79, 1.73 ms / 1.79, 1.80 ms |

A phone or a two core computer renders one layer at a time and needs several times longer. It
is one time work in the background, but it was not measured on such a device.

## Writing music

```gdscript
var theme: MusicTheme = MusicTheme.create(&"name", 50, MusicTheme.DORIAN)  # root is a MIDI note
theme.tempo(76.0, 4.0)            # beats per minute, beats per bar
theme.steps_per_bar = 16
theme.bar_count = 16
theme.chords = [0, 0, 3, 3]       # scale step of the chord root per bar, repeats
var part: MusicPart = MusicPart.of(&"kalimba", 1, 0.4, ["0 . . 2 . . 4? . . 2 . . 3 . . ."])
part.chordal().placed(0.3).wet(0.45)
theme.layers = [MusicLayer.of(&"melody", [part])]
```

The notation is explained at the top of `music_part.gd`. Numbers are steps of the scale, so a
note outside of it cannot be written. Voices: `pluck`, `banjo`, `kalimba`, `marimba`,
`xylophone`, `bell`, `pad`, `reed`, `bass`, `tuba`, `drone`, and the percussion `thump`, `tom`,
`wood`, `tick`, `shaker`, `brush`.

Write your own tunes. Do not copy or imitate an existing one.

```
tools\music_export.cmd [theme]     out\music: WAV per theme, a tour of the layers, spectrograms,
                                  loudness, peak, biggest step, offset, quiet gaps and seam of every layer
```

## What is checked, and what is not

`music_engine_test.gd` (the module) and `music_book_test.gd` (the compositions) check: notation,
every note in the scale, tuning of the voices within six cents, no clipping at any layer mix,
loudness, no constant offset, no holes, no step that would be heard as a click, a smooth loop point (also through the engine's own
mixer), the same result on every run, the cache, layers, ducking, pause, no restart.

Nobody has listened to the music while it was made. Numbers and spectrograms find clicks,
silence and wrong notes, they do not tell whether a tune is nice, whether an instrument sounds
cheap or whether a loop gets on your nerves. That needs ears.

## Putting it into another game

1. Copy `src/music/`, `tools/music_analysis.gd`, `tools/music_export.gd`,
   `tools/music_export.cmd`, `test/unit/music_engine_test.gd` and
   `test/unit/music_book_test.gd` (without the `.uid` files), and this document.
2. Write `src/data/music_book.gd` with `class_name MusicBook` and
   `static func themes() -> Array[MusicTheme]`. The theme of the first screen comes first.
3. In `src/autoload/audio.gd` replace `_music`, `play_music()` and `stop_music()` with
   `var music: MusicPlayer = MusicPlayer.new()`; in `_ready()` after the buses exist:
   `add_child(music)` and, unless `AudioServer.get_driver_name()` is `Dummy`,
   `music.setup(MusicBook.themes())`. The autoload must have
   `PROCESS_MODE_ALWAYS`. Call `music.duck(...)` for loud sounds in `play_sfx()`.
4. Call `Audio.music.play(MusicBook.MENU)` in the menu and `play(MusicBook.GAME)` in the game.
5. Write a small plain class like `RiverMood` with a test and call
   `Audio.music.set_levels(...)` a few times per second.
6. Adapt the test of `play_music` in `autoloads_test.gd`, run `tools\music_export.cmd`, look at
   the pictures, listen to the WAV files.

The project needs a bus named `Music`. Nothing else of the template is used.
