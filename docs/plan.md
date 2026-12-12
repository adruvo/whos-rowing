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

## Measured (2026-12-12, desktop PC with a mid-range GPU)

- `tools\bench.cmd` (last leg of the hardest river, every add-on, vsync off): 1.9 ms
  average frame at 1920x1080 (p95 2.7 ms, worst 3.3 ms), 193 draw calls; 2.4 ms at 1280x800
  windowed. One sim tick with four rowers: 74 microseconds.
- `tools\net_test.cmd "" 1` (two players, real time, demo voyage of 254 s): host sends
  2.65 kB/s per guest, a guest sends 0.24 kB/s. Received boat positions identical; the
  boat on the guest's screen was 0.14 m on average and 0.67 m at worst from the host's at
  the same moment (localhost, so this is interpolation delay only).
- `tools\steam_lobby_check.cmd`: the Host button opens a real Steam lobby on app 480 and
  the session runs on a `SteamMultiplayerPeer`; the invite dialog call returns true.

## Known weak spots (honest list)

- Steam: hosting a lobby is checked on app 480. A guest joining through Steam is **not
  verified** (one account), and nobody looked whether the invite overlay really opened.
- Guests have no client side prediction: their own character and oar answer after one
  round trip. Fine on a LAN, will feel soft above about 120 ms.
- Characters are simple shapes with procedural wobble, no real animation.
- Collisions are 2D (circle against rocks and banks); the waterfall is a scripted hop.
- Balance was tuned with bots, not with four shouting humans.
- No reconnect: a guest who drops is out until the next voyage; the host leaving ends it.

## Next

1. Playtest with 2 to 4 real people; tune stroke timing, damage and prices from that.
2. Verify Steam guest join and invites with a second account; move to an own app id.
3. Client side prediction for the own character and oar.
4. Stats and achievements on the own Steam app (none are written to app 480).
5. More add-ons (cannon that fires crates, fishing net), boat hulls, a fourth river.
6. Characters: arms that hold the oar, faces, emotes.
7. Gamepad rumble, more music, per river ambience.
8. Store page material, demo build on Steam.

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
