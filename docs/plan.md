# Who's Rowing? - plan

## Done in the first playable slice

- Deterministic sim in `src/sim` at 30 ticks per second: oars, boat, river, cargo, crew,
  scoring, voyage, bots and an AutoPilot used by tests, the menu backdrop and autoplay.
- Three rivers with four legs each from seeded segments; demo cut to one river, two legs.
- Solo voyage with bot rowers: dock, river, result, boatyard, win, loss, play again,
  continue a saved voyage, hats unlocked from stats.
- Host-authoritative multiplayer over a transport interface; ENet and Steam lobby
  transports; crew screen with Host / Join / Invite / hat / Cast off.
- HUD with oar rings, sync meter, contextual hints; result, boatyard and end panels.
- English and Slovak, keyboard and gamepad, 1280x800 and 1920x1080.
- Unit, integration and balance tests, two instance network test, scripted playtest.

## Done in the second round

- Guests predict their own oar and character, snapshots are buffered against jitter, inputs
  are sent three times. The network test runs up to 4 processes on a simulated bad line.
- Ducks have moods, focus and slips; the sync bonus pays for the share of strokes in time;
  a streak pulls harder. A balance test compares a coordinated with a chaotic crew.
- Round characters with faces and moods, chunky oars, foam and splashes, a waterfall with
  its own camera, flight and splashdown, texts that never overlap, corrected colours.
- New sounds of water, wood and ducks, a river bed that grows in rapids, no clipping.
- A pinned boat is lifted over the rocks (a test crew was stuck for nine minutes).
- Adaptive music rendered in code: a menu waltz, a river theme with five layers that follow
  rhythm and rapids, drum hits on the strokes, stings for waterfall, win and loss
  (`docs/music.md`).
- Crates left on the dock stay there (they used to sail along beside the boat).

## Measured (2026-12-13, desktop PC with a mid-range GPU)

- `tools\bench.cmd` (last leg of the hardest river, every add-on, vsync off): 3.4 ms
  average frame at 1920x1080 (p95 4.2 ms, worst 5.0 ms), 225 draw calls. One sim tick with
  four rowers: 113 microseconds.
- `tools\net_test.cmd --headless 1 3 120 20 2` (host and 3 guests in real time, 120 ms round
  trip, up to 20 ms jitter, 2 % loss, demo voyage of 257 s): voyage won on all four, the own
  stroke on screen after 2 frames at worst (555 strokes), the host's answer after about
  260 ms, 3 to 4 oar corrections per guest, own character off by 0.12 m at most. The boat on
  a guest's screen was 0.57 m on average and 0.94 m at worst from the host's at the same
  moment. The host sends 1.1 kB/s per guest, a guest 0.8 kB/s.
- `tools/sim_probe.gd`, 8 voyages per row on the first river:

| Crew | Won | Sideways | Bumps per leg | Cargo lost | In sync | Speed | Coins |
| --- | --- | --- | --- | --- | --- | --- | --- |
| solo and a duck, normal | 8/8 | 0 % | 3.9 | 16 % | 74 % | 3.8 m/s | 809 |
| solo and a duck, chaotic | 8/8 | 20 % | 23.0 | 43 % | 37 % | 2.6 m/s | 386 |
| 2 players, coordinated | 8/8 | 0 % | 1.2 | 9 % | 100 % | 4.2 m/s | 1133 |
| 2 players, chaotic | 8/8 | 13 % | 12.7 | 31 % | 29 % | 2.7 m/s | 434 |
| 4 players, coordinated | 8/8 | 0 % | 1.2 | 7 % | 100 % | 4.3 m/s | 1197 |
| 4 players, chaotic | 8/8 | 10 % | 9.0 | 25 % | 42 % | 2.8 m/s | 565 |

  On the third river 2 chaotic players win 3 of 6 voyages, a coordinated pair 6 of 6.
- `tools\steam_lobby_check.cmd` (2026-12-12): the Host button opens a real Steam lobby on
  app 480 and the session runs on a `SteamMultiplayerPeer`; the invite dialog call returns
  true.

## Known weak spots (honest list)

- Steam: hosting a lobby is checked on app 480. A guest joining through Steam is **not
  verified** (one account), and nobody looked whether the invite overlay really opened.
- The bad line is simulated on localhost. Nobody has played over a real internet route.
- The boat itself is not predicted: a guest feels the push of its stroke about a quarter of
  a second after the oar moved at 120 ms round trip.
- Balance was tuned with bots, not with four shouting humans. The bots' "chaos" is a guess.
- Sounds are checked by numbers (no clipping, loudness, loop seam), not by a listener. The
  same is true for the music.
- Characters have moods and squash, but no hand made animation. Collisions are 2D.
- No reconnect: a guest who drops is out until the next voyage; the host leaving ends it.

## Next

1. Playtest with 2 to 4 real people; tune stroke timing, damage, ducks and prices.
2. Verify Steam guest join and invites with a second account; move to an own app id.
3. Stats and achievements on the own Steam app (none are written to app 480).
4. More add-ons (cannon that fires crates, fishing net), boat hulls, a fourth river.
5. Emotes, gamepad rumble, ambience per river.
6. Store page material, demo build on Steam.

## Backlog: proximity voice

Not built. Planned shape so it can be added without touching the game rules:

```gdscript
class_name VoiceChannel
extends RefCounted

## Starts capturing and playing. Returns false when voice is not available.
func open(local_slot: int) -> bool
func close() -> void
## Called by the view each frame with positions from the shown snapshot.
func set_listener(position: Vector3) -> void
func set_speaker(slot: int, position: Vector3, in_water: bool) -> void
func set_muted(slot: int, muted: bool) -> void
func set_push_to_talk(enabled: bool) -> void
## 0..1, for a mouth or a ring in the HUD.
func level(slot: int) -> float
```

- `NullVoice`: does nothing, used in tests and solo.
- `SteamVoice`: `Steam.getVoice` / `decompressVoice` (Opus, about 2 to 4 kB/s per
  speaker), packets sent on an own unreliable channel of the existing peer, played by an
  `AudioStreamPlayer3D` per crew member so distance and direction come from the engine.
  Swimmers under water get a low-pass filter (comedy).
- Settings: voice volume, push to talk, mute per player. Text of the settings in CSV.
- Cost: about two days with a second machine to test; that is why it is not in the slice.
