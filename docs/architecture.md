# Architecture

Godot 4.7.2 (standard build), GDScript only, statically typed everywhere. The rules below keep
the game rules testable, the network host-authoritative and store and platform code out
of the game.

## Layers

```
src/sim/        Pure rules. RefCounted only. No Node, no singletons, no engine time.
src/data/       Plain data and file formats: GameConfig, rivers, crates, hats, boatyard catalog,
                hulls, difficulties, daily river, logbook, save store + migrations, settings.
src/net/        NetSession (lobby roster, messages), NetTransport with EnetTransport and
                LobbyTransport (Steam), SnapshotCodec, GameSession (how the game was started),
                prediction and playback for guests, NetConditions (a simulated bad line).
src/core/       Engine helpers without game rules: object pool, juice, hit-stop,
                input glyphs, procedural sounds, dev tool hook.
src/music/      Music engine: themes as data, voices, renderer, cache, player (docs/music.md).
                Knows nothing about the game.
src/platform/   PlatformBackend interface, NullBackend (local), SteamBackend (GodotSteam adapter),
                PlatformLobby with LocalLobby (ENet on localhost) and SteamLobby (co-op).
src/store/      Entitlements and the IapBackend interface (NullIap, PlatformInventoryIap).
src/autoload/   Thin singletons that connect the layers to the engine.
src/ui/         Theme, screens and widgets.
src/game/       The game view. Reads input, steps the sim, draws, adds juice.
```

Allowed direction of dependencies: `game` and `ui` may use everything. `autoload` may use
`core`, `data`, `music`, `platform`, `store`. `data` may use `music` (the compositions are data). `sim` may use only `sim` (and plain data classes).
That is the rule, and no test checks it yet. Known breaks: `LegWonders` (data) asks `BankLife` (game) for places; `LegWonders`, `ContractDefs`,
`DailyDefs` and `SaveProfile` (data) use classes of `sim`, which uses data; `Settings` and `SceneRouter` (autoload) use `Look`, `Palette` and `Toast`.
Nothing outside `src/platform/steam_backend.gd` and `src/platform/steam_lobby.gd` may call
Steam. `tools/steam_check.gd` is the one tool that does, to check the adapter.

## The sim rule

Everything that decides the outcome of the game lives in `src/sim/` as `RefCounted` classes:

- no `Node`, no autoload access, no `Input`, no `Time`, no global `randi()`;
- randomness only through `SimRng` (seeded, state can be saved and restored);
- time only through `step()` calls. The view turns frame time into steps with `FixedTick`.

This makes a run reproducible from its seed (daily runs, replays, bug reports) and lets unit
tests run thousands of ticks in milliseconds. 

## The game

```
VoyageSim            legs, coins, upgrades, hull between legs, boatyard, save dictionary
  LegSim             one leg: dock -> river -> done; collects SimEvents; makes LegSnapshot
    River            centre line, width, current, rocks, falls, bridge, fog, floe doors,
                     whirlpools (from RiverGen + seed)
    BoatSim          rigid body in 2D: oar forces at oar positions, current, drag, hits
    OarSim x seats   stroke phases; RhythmMeter finds strokes in sync
    CargoSim         crates on the dock, on deck (sliding), overboard, sunk
    CrewSim          walking, sitting, carrying, swimming, climbing, rescue
    Station          the four places of the boat, which job somebody does where (pure functions)
    StationSim       pump, pole and cargo one tick at a time, what leaks in, the hand on the tiller
    PolePush         what the pole finds and how it shoves the bow
    DoubleOar        who has both oars, how strong they are, easing one
    KitRules         what the third steps of the kits change (KitDefs: tables, parts, old saves)
    CrewMotion       walking and swimming as pure functions, shared with the guest prediction
    CargoLife        crates that do something: roll, hop, fizz, melt, get cold, gasp,
                     soak, shout, flap, stick
    Bilge            water in the boat: mass, grip, damage, buckets
    RowBot           a duck at an empty seat: mood, focus and slips, the drum beat
    DeedSim          what only the whole crew can do: break a jam, tip the boat over an edge
                     (places: Deeds)
    TroubleSim       who makes trouble on the river right now (docs/trouble.md): at most two Trouble,
                     each writes its whole state into a TroubleRecord
                     (places: TroubleDealer when the river is made, table: TroubleDefs)
    ArmSim           what an arm of an island asks (docs/forks.md): signpost, miller and gate, the dark
                     (places: ForkGen when the river is made, shape: RiverFork)
    ThrowSim         crates in the air (ThrowRecord) and where they come down (aim: ThrowAim)
    Mail             which crate has which mark, which pier was served and what it paid
    BankPush         notices a boat that leans on the land; the next stroke pushes it off
    DockHand         ducks throw and seated players hoist crates aboard, says when the boat casts off
    LegResume        a leg that goes on from its last picture, for a guest who becomes captain
    Ducklings        where the lost ducklings sit, who joins, a bit per duckling in LegSim
  WhoseFault         errands, pictures, court and bucket of a voyage (docs/whose-fault.md)
    ErrandSim        who has which secret errand and how far it is (ErrandDefs)
    IncidentLog      what happened to whom; picks the pictures of the court (Incident)
    CourtSim         pictures and pointing, the verdict, the letters, tickets, the bucket
    Pranks           (in CrewSim) hats, crates on heads, flights to the bench, honks in ears
    ErrandPilot      an AutoPilot that does its errand (tools)
  LegHazards         floe doors the crew waits for, the shell that rocks and tips, a duck at the tiller,
                     what the lookout and stern first contracts watch
  LegScoring         LegResult: cargo pay and bonuses, the tally for the logbook
    CrewLog          per player: strokes, strokes in time, crabs, swims, pulls, bonks, crates
CrewAwards           up to three awards from a CrewLog, mishaps first, one per player first
    Contract         the extra goal of a leg and whether it still can be met
StationPilot         where an AutoPilot goes and when (part of AutoPilot)
AutoPilot            plays a seat like a person (tests, menu backdrop, tools)
```

Choices of a voyage live in `VoyageSim` and travel in its save dictionary and the voyage state:

- `boat_type` (`HullDefs`) and `difficulty` (`DifficultyDefs`) go into `BoatSpec.from_upgrades`:
  inertia, drag, brace strength (`brace_scale`), damage per hit (`damage_scale`), the push of a
  stroke nobody matched (`off_beat`). `LegSim.difficulty` lets ducks steer on the gentle river.
  `VoyageSim.has_arrows()` is published as `arrows`; the view hides the course line without it.
- `VoyageSim.on_stage(stage, ...)` rows a stage of the season (docs/season.md): `StageDefs` is the table, `StageRules`
  what its rule changes on a leg, `Folly` and `Contract` the two seals that are not the arrival. `leg_index` stays the leg of
  the river, so the river, its light and its tune are the usual ones; `River.stage` tells every machine the rule. `Season`
  reads and writes the seals in the save: names of stages, never numbers, so a stage can move on the map later. The captain's plan and
  the voyage state name the stage, every machine credits its own save when the voyage ends (`VoyageKeeper.new_seals`).
- `VoyageSim.create(..., daily)` builds the daily river: `DailyDefs` turns a day number (the
  caller reads the clock, the sim never does) into river, seed and twist. The twist replaces the
  crate weights or takes the arrows away.
- `LegSim.tally()` (`LegScoring.tally`) counts what the logbook wants (falls, crabs, pulls, fished crates, calls,
  kinds of delivered crates...). `VoyageSim.tally` adds the legs up, the voyage state carries it,
  so every machine of a crew records its own lifetime stats. `VoyageKeeper.finish` adds the
  tally and `SaveProfile.voyage_facts` to `SaveProfile.counts`; `AchievementDefs` reads one stat
  per entry, so an achievement needs no own save. Steam gets `unlock_achievement` and the daily
  score through `Platform.backend`, which refuses every write on app 480.

`Game` (`src/game/game.gd`) owns the `VoyageSim` when it is the host or solo. Each tick it
collects one `PlayerInput` per human (local from `Input`, guests from the network), steps
the voyage, turns `LegSim.events` into feedback and keeps the last two `LegSnapshot`s; the
`WorldView` draws a blend of the two, so 30 ticks look smooth at any frame rate. A guest
runs the same `Game` without a sim: snapshots and the voyage state dictionary arrive from
the host and are shown the same way.

Fog: `River` knows the fog banks, `LegSim.wisp_seat` is the one seat that sees. Only the view
hides things (`RiverAir.sight`), the snapshot carries the seat. A guest with a changed game
could look through the fog; among friends that is fine. A player who stands at
the bow sees too (`CrewPose.perched`), and with somebody there the ducks row as if they saw.

Floes and whirlpools: `River.floe_gates` are doors of ice that open and shut on a clock
(`River.clock`, the leg's tick, so host and guests agree without sending floes); `floes_near`
gives the floes at any tick, `BoatSim` collides with them and `BoatCourse` predicts them.
`River.whirls` add a swirl and a pull to `water_velocity` and a turn (`swirl_at`) to the boat.
The doors of one floe stretch share a period and their phases follow `RiverGen.FLOE_WAVE_SPEED`
(a green wave). Ahead of a door `water_velocity` draws toward the gap and `BoatSim` slides a
boat that leans on the ice toward it (`FLOE_FUNNEL`). `RiverHazards` (view) lights a lamp per
door from the same clock and rings the bell. `LegHazards.floe_wait` says when a door will be
shut on arrival; ducks of a lone rower and `AutoPilot` hold the boat then, back off the ice and
line up with back strokes. `LegHazards.helm` gives the tiller of a lone rower to a duck, and `AutoPilot` rows to the drum when one is aboard. The racing shell has a `roll` (in the snapshot): `LegHazards.rock`
adds to it on an unanswered stroke, at 1 the boat tips. Parts of a kit are flags on `BoatSpec`
(`has_pump`, `has_drum`, ...) read where their rule lives.

Messages (`NetSession`, formats in `NetWire`, one byte type first): HELLO, ROSTER and BYE (who is
in, why somebody is out), PING and PONG, VOYAGE (state dictionary, reliable, on every phase
change or purchase), SNAPSHOT (binary, unreliable, every second tick), STILL (a snapshot sent reliably, see below), INPUT (a running
number and the last three inputs, unreliable, every tick), COMMAND (ready, buy, contract),
CALL (reliable), VOICE (unreliable) and PLAN (the voyage picked on the crew screen, reliable, sent on
every change and to every guest who sits down; `NetWire.read_plan` clamps it). Guests rebuild the river from the seed in the voyage
state; it is never sent.

**The harbour** (protocol 19): no packet changed, the rules did. `VoyageRiver.make(river, leg, seed, stage, level, day)` is the only
way to the river of a leg: it lays the pair of a daily river, the pairs and the night of the high water on what `RiverGen` made, from numbers
every machine has. `Harbour` (data) reads the season of a save: what is open (`has`, `kits`, `bits`) and who lives there. `GameSession.gifts`
takes the bits of the captain into `VoyageSim.gifts`; `HarbourCrowd` (view) shows everybody the harbour of their own save.

**The crossroads** (protocol 22): `VoyageSim.Phase.CROSSROADS` comes after the yard of an open voyage. `Crossroads` (sim) holds who points where and
the clock, the state of the voyage carries it as `points`, and the contract command of a guest is its arm. `LabelCheck` (tools) fails every walk in
which a text leaves its card. **Photographs**: `PhotoBooth` has one 3D viewport and copies it on the graphics card into the paper of each `Photo`;
`PhotoAlbum` keeps the best, `AlbumFile` (core) is the only place that writes pictures, on a thread.

**The open river** (protocol 21, [open-river.md](open-river.md)): `MixCode` (data) packs a stretch into one number that stands where a stage
stands, so `StageDefs.rule`, `big_kind`, `weights` and `needed` answer for both. `Mixer` (sim) draws the two ways, `OpenRun` is the state of such
a voyage, `OpenWater` what `VoyageSim` does differently while `open` is set, `VoyageSave` writes and reads every voyage. The state of a voyage has
an `open` part (`OpenRun.to_state`), the plan of the captain says 254 (this evening) or 253 (the week) in place of a stage. In the save the season keeps
`open_best`, `week`, `week_best` and `met`; the version stays 9, because an older file only lacks them. View: `WayBoard`, `OpenNews`,
`CustomsActor`, `CatfishActor`, `VisitorActor` (with `VisitorKit` and `VisitorProps`).

**The season** (protocol 18): the plan of the captain is version 3 and names the stage in one byte (-1 for a long voyage or the
daily river), the voyage state carries `stage` and `seals`. No packet of a leg changed: the four big ones are four more kinds of
`TroubleRecord`, and the shut door of the ice bell is read from its record on every machine (`TroubleBell.show`).

**Stations and kits** (protocol 15): `SnapshotCodec` version 8 says in the state of a player that they pump, pole or hold something;
which of two it is follows from the place (`Station.place_of`), so nothing else is sent. Two new fields: a bit per crate that pays
twice, and the seconds, the used chance and the ready hop of the kits. PLAN carries the two kits. Nothing about a station is kept
between two ticks, so a late guest, somebody who leaves and a new captain need no words about it. A guest predicts the hands on every
station and both oars, and `TillerLead` turns its picture of the boat by the own hand at once: the turn of the inputs the captain has
not used yet, less as they arrive. The view shows it with `BoatStations` (tools), `StationShow` and `CrewHands` (poses).

**Secrets, stolen hats and the court** (protocol 14): `SnapshotCodec` version 7 says in two bits per player who wears the hat, `PRANK` is a new event,
LETTER brings everybody the own errand and nothing else, POINT is a new command, and the voyage state carries `court` and `bucket`. A guest predicts an
empty bucket too.

**Forks and piers**: a `River` holds its islands (`RiverFork`), made by `ForkGen` from the seed on every machine. The
river itself knows the arm the boat is in (`River.side`) and answers lane, edges and current for it, so rules and
pilots that ask the river need not know about islands. Snapshots carry the marks of the crates, the served piers,
gate, miller and signposts in one number, how far the arms of a thrower are back and, only while a crate flies, eight
bytes per `ThrowRecord`. `THROW`, `CATCH`, `ARM`, `SIGNPOST` and `MILLER` are events. The view: `ForkLand` builds the land in
the steps of the scenery, `ForkView` moves what moves, `PierClient` is whoever waits on a pier, `MarkKit` draws the three
marks for boards and crates alike, `ForkFeedback` has the words and `ForkHint` the one line above.

**Trouble on the river** (protocol 15): `SnapshotCodec` carries zero to two `TroubleRecord`s, ten bytes each, and a byte
for broken oars, and `TROUBLE` is a new event: its value is the kind times 16 plus the beat (`Trouble.Beat`), its `who` packs
whom it happened to and who did it. A new character needs a row in `TroubleDefs`, rules (`Trouble`), a view (`TroubleActor`)
and words, and no change of the packets as long as ten bytes are enough. Every machine deals the same troubles from the seed of
the voyage; only the captain's rules decide how they go. How everybody parted is in the voyage state (`moods`) and in the
captain's save. The view: `TroubleView` keeps one actor per record, `TroubleStage` is what an actor may see of the world,
`Puppet` the body with a face and arms they share, `TroubleFeedback` the words and `TroubleAdvice` the key over the head.

**What the crew does together** (protocol 13): `SnapshotCodec` version 6 carries the state of the deeds of a leg in two more bytes
(`DeedSim.packed`), `DEED` and `HEAVE` are new events, and everybody keeps the own seat when the captain changes.

**The crew has a plan for a captain who is gone** (protocol 12): WILL is new (see "When the captain is gone"), HELLO and ROSTER carry the
door of a player, the voyage state carries `hurry`, and `HOIST` is a new event.

**A boat with one person** (protocol 11): no packet changed, the rules did (`LegSim.is_lone`, see `gdd.md`), so a
crew never has two opinions about where the boat should be.

**A push off the bank and ducklings** (protocol 10): `SnapshotCodec` version 5 carries 12 bits of
ducklings and one bit "leaning" in two more bytes per snapshot. `SHOVE`, `DUCKLING`, `DUCKLING_LOST` and
`DUCK_LOAD` are new events.

**READY says which panel it was for** (protocol 9): a second click on the pay slip that is still on its
way when the boatyard opens does not count there (`VoyageSim.set_ready`).

**The end of a leg is sent reliably** (protocol 8). A lost SNAPSHOT is replaced by the next one 67 ms
later, but nothing follows the last one of a leg. So the host sends the picture of the end (and of
a sunk boat) as STILL, before the VOYAGE that opens the panel. Until 0.10.0 it was one loose packet:
with loss a guest saw the boat stop short of the line, without the cheer or the sinking, for about
2.5 s until the panel came. The numbers in the panel were always right, they travel in VOYAGE.
The voyage state also counts the starts, so a guest knows the same leg rowed again from a new one.

### Seats, not connections

```
CrewRoster     host: who sits where. A seat belongs to an identity, a peer id only fills it.
               Says why somebody may not come in (kicked, closed, not invited).
LinkWatch      both: pings, round trip, silence. 3 s = quiet, 12 s (guest) or 30 s (host) = lost.
CrewLines      both: the open connections. The only place that reads and sends; a peer that is
               gone is taken out before anybody else hears of it, so nothing is sent to it.
NetSession     HELLO with protocol, identity and name -> seat -> ROSTER. A guest that loses
               the line retries every 1.5 s with the same identity.
CrewInputs     host: one InputQueue per guest that is here, reset when somebody comes back.
VoyageState    the voyage dictionary with type checked getters, bytes from the net are untrusted.
               Ready after the end of a voyage is a vote for another one.
CrewNews       what the players read about it: the calm notice, who is quiet, gone or back.
VoyageKeeper   saves the solo or crew voyage in the own profile, on every machine.
```

- `NetWire.PROTOCOL` goes up with every change of a message or the snapshot. A guest with
  another number is told the host's version and leaves.
- Over ENet the identity is a random token from the save, over Steam the Steam id that the
  lobby knows. The token is a seat number between friends, not a password.
- **A machine that stands still is not a lost one.** ENet gives up after 5 s without an answer, so
  one long frame of the captain used to throw everybody out. `NetTransport.be_patient` gives every
  ENet connection 60 s. After 3 s of silence the seat is *quiet*: a duck rows, nobody waits for it in
  the boatyard, a guest reads that its seat is safe, and the first packet ends all that. Nothing is
  joined again, everything reliable that was sent meanwhile arrives in order.
- A guest that heard nothing for 12 s cuts the line itself and dials again, because its own line may be
  broken. The host keeps a silent guest for 30 s; whoever dials with the same identity has the seat at once.
- **What ENet does behind our back.** It is polled once per frame, so its numbers come from our frames, and
  three of its habits hurt a crew. After long frames it throws loose packets away on purpose, at worst 31 of 32
  for seconds (`throttle_configure` turns that off). After a freeze it believes in a round trip of seconds, and one
  lost datagram then holds up all reliable news for 10 to 20 s: `CrewLines.settle` keeps the news back until 24 pings
  have put the number right (`NetTransport.is_settled`, `ask`), at most 400 ms. And the system keeps 64 KB for a
  machine that stands still: 15 s of snapshots filled it and the news that the seat is gone fell out, so a
  quiet peer gets one loose packet per second.
- A guest that itself stood still for as long as the host waits (30 s) does not wait for that news: it dials again
  at once (`LinkWatch.given_up_msec`).
- A connection that is lost while ENet is polled is only noted (`CrewLines.lose`) and worked off after
  the poll. Before, the news about the first of three lost guests was sent to the other two.
- `NetSession` never blames a guest for the own gap: after a frame over 1.5 s all silences start again.
- A seat of a lost guest is kept for 90 seconds, then a new player may take it. A voyage
  in progress never shrinks: `LegSim` marks the member as away and a duck rows.
- A leaving host waits up to 250 ms for its guests to read the goodbye
  (`NetTransport.see_off`), else ENet throws the packet away with the connection.
- Who may come in is a property of the platform lobby (`PlatformLobby.Visibility`, data key
  `access`), read by `CrewDoor` in the crew screen and the pause menu.

### A secret between two machines

`SecretLetter` (4 bytes, `NetWire` LETTER) is the only message that must not be seen by the crew. The host sends one to
every guest at the same moment, empty or not (`CrewTalk.send_letter`, to one peer, never relayed). The
errands are drawn from `WhoseFault.secret`, a number from the system's random source that is in no
packet and no save. The court (`state["court"]`) says who *has pointed* at first, at whom only with the
verdict, and which errands there were only with the letters. `FaultDesk` is the scene's side of all this.

### When the captain is gone

```
CrewWill       what everybody has to know beforehand: who sits where, which door each one has, the term of this captain
CaptainWatch   says WAIT, DIAL (somebody else is captain, there) or TAKE (it is your turn). Two kinds:
  DoorWatch      by direct address: silence, no heartbeat, then the guests take turns by seat
  LobbyWatch     over Steam: the owner of the lobby is the captain, Steam names a new one
Pulse          the heartbeat of a captain, a thread of its own, on the hosting port + 100
PulseRound     asks the doors of the crew who is captain there
CrewSearch     the way back after a restart: all doors of the last crew at once
HelmChange     the game scene: a guest's scene becomes the captain's, or the other way round
Caretaker      the guest's own LegSim that rows on while there is no captain
CaptainDesk    what a captain's scene does for its guests: their inputs, commands and seats
NetLog         one line in the log file for every turn of a session, with the time of day
```

- **Dead or only frozen?** The heartbeat runs in a thread that no long frame can stop. No packets and no heartbeat for 4.5 s: gone. No packets but
  a heartbeat: it stands still, everybody waits as before (28 s at most). A captain that leaves says so and nobody waits at all.
- **A crew ends with the game.** Closing the window sends `Events.game_closing` while platform and sockets still work, and the session says goodbye. It
  also has to stop the heartbeat there: a script on a thread that is still running while the engine takes the scripts apart brings the process down.
- **One new captain.** The guests take turns by seat, 2.5 s each, and look at every door before they open their own. Should two boats of one crew
  exist (the old captain was cut off, not dead), the one with more people stays, then the lower term, then the lower door; the other
  captain steps down and rows there as a guest.
- **The voyage goes on from the last picture** every guest has (`LegResume`): place, speed, hull, crates, crew. Not in a snapshot and so
  new: random numbers, the plans of the ducks and what was counted for the awards of this leg.
- **Nobody sees a stop.** When the last picture of the captain has been played, every guest rows on by itself (`Caretaker`): the last picture becomes a
  `LegSim`, the own input rows the own oar, `AutoPilot`s row the others. Hull, crates, the clock of the dock and the finish line cannot change in it, nothing
  may be won or lost while nobody decides. The new captain goes on with exactly this leg, the others slide from their own boat to the new pictures within
  about a second. At most 12 s, and 1.5 s when the captain is only frozen (its heart beats, and what it rows on with counts).
- **Everybody keeps the own seat**, the captain sits where it sat as a guest. The save of every guest holds the way to all doors.
- **What it cannot do**: a guest behind another router cannot be reached by direct address, then the others end in the menu with "Take the helm" as before.
  By direct address everybody in the crew learns the addresses of the others, there is no other way to find each other without the captain.
  Over Steam there are no addresses. A guest who came in less than a moment ago has no will yet.

### Calls and voice

`CrewCalls` turns the wheel, the walk keys and pointing into a call (`CallDefs`), sends it
and shows it. The host puts it into `LegSim.call_out`, so ducks hear it. `VoiceChat` asks
`PlatformVoice` (`SteamVoice` or nothing) for pieces while `may_record` allows it, sends them
as VOICE and plays them through an `AudioStreamPlayer3D` per seat on the Voice bus. Nothing is
written to disk, and `DevTools.is_automated` keeps the microphone shut in every tool and test.

### A guest on a slow line

```
host   InputQueue        one input per tick and guest: sorts out repeats, bridges gaps
guest  FrameClock        the true length of a frame: the engine cuts the delta of a long one
       SnapshotBuffer    plays snapshots back evenly, the delay follows the measured jitter
       GuestPredictor    own oar and character: runs the sim classes ahead of the host
       GuestView         buffer + predictor + events at the moment they come on screen
```

- After a freeze the boat glides to where it should be: half of the way in 70 ms, never backwards.
  Over 2 s of difference it is set there at once.
  The time of a freeze is given to the buffer before the packets are read (`pass_time`), so what
  waited in the socket is not taken for jitter. When the host stands still the picture drifts on for
  `MAX_GUESS` ticks and stops. Events older than a second are not played after a freeze.
- Each snapshot carries the number of the last input the host used per player
  (`player_ack`). The predictor restarts from that state, replays the newer inputs and
  fades out what is left of the difference. A stroke that the host confirms within
  `OAR_SLACK` ticks is never corrected, so the oar does not jump.
- Events the guest has already played from its prediction (`is_own_event`) are skipped when
  the host's copy arrives.
- A fresh press of an oar button starts the next input tick early (`FixedTick.rush`), so
  the answer takes at most 2 frames at any frame rate, not a whole 30 Hz tick.
- The own oar is predicted at the dock too, where it hoists crates.
- Only the own oar and character are predicted. The boat is not, and that was measured (`tools/stroke_probe.gd`: a leg is rowed twice,
  the second time without one stroke). About 250 ms pass at 120 ms round trip before a guest sees the captain's answer. In that time
  the own stroke has moved a boat of four by 1 cm (3 cm at most) and 0.4 to 0.8 degrees, a boat of two by 2 cm (4 at most) and 1.2 degrees
  (2.2 at most). A boat is heavy: the push comes later, and by then the captain's word is there. More could only be shown
  by guessing the strokes of the others, and then rocks, ice and crates would be hit on one screen and not on the other. So a
  prediction would add a correction to every stroke and show nothing that anybody can see.
- `NetConditions` in `NetSession.conditions` adds delay, jitter and loss for tests.

#Crew awards: `LegSim.crew_log` counts per player slot (ducks never), `VoyageSim.leg_crew` is the
log of the last leg and `voyage_crew` the sum of the voyage. Both travel in the voyage state as
`crew_leg` and `crew_voyage` (protocol 6), not in the save: a voyage continued another day
counts from there. `CrewLog.from_dict` cuts and clamps what comes from the network, and every
machine picks the same awards from the same log (`CrewAwards.pick`, ties to the lower slot).
Somebody alone gets `CrewAwards.pick_alone` on the pay slip: one award about the leg itself first.

## The view

`WorldView` places everything from a `LegSnapshot`. `RiverScenery` builds the river and the
banks (`ground` gives the real height of the bank mesh): `RiverGround` the land, `RiverWater`
the surface, `RiverFalls` the waterfalls with their mist (`spume.gdshader`), `GorgeWalls` the broken rock,
ledges, fallen blocks, nests and shafts of light between gorge walls, `RiverProps` docks, houses and bridges, `RiverWoods` the
trees of each river (`LeafKit` shapes the plants from cards), `BankDress` the small things along
the water per river (pebbles, grass, flowers, reeds, ferns, logs, boulders, snow, ice slabs) as
MultiMeshes in 32 m pieces, `BankLife` the hamlet, farms, fences, villagers, sheep, ducks, fish,
birds and one landmark per leg (`Landmarks`). Small things are drawn only near the camera.

The rock of a gorge is one surface per side and 16 m of river: beds of uneven thickness (hard ones
stand out, soft ones are worn back), cut into pieces of uneven length, shifted by faults and opened by
gullies, with the blocks that broke off in heaps at the foot (`MeshKit.shard`). `RiverScenery.softness`
is 1 on a river of meadows (Mellow Creek): its gorge is a grass valley and rock shows only where
`RiverScenery.outcrop` says so. Everything that stands on a bank asks both.

To save triangles, things come in pieces of river that are culled on their own, trees change to a
light mesh (`LeafKit.mesh(plant, true)`) after `RiverWoods.CLOSE`, and small things and animals end
at a distance, sooner on LOW. `tools\bench.cmd 200 1280x800 --quality=0 --census` lists what is left.

`RiverScenery.steps` gives the same build
in pieces of a few milliseconds; `LegLoader` holds a build in progress and runs one piece per
frame, the scenery first, then the crew (one rower or duck per frame, then they board). When a
leg is done `WorldView` builds the next leg hidden behind the result panel and `setup_leg` swaps
it in; the main menu backdrop prepares its next river the same way and hides behind a picture of
itself (`assets/art/start.webp`) until its first river is built and a few frames passed without a new shader. The first leg of a voyage
is built behind a dark `LoadCurtain`: `WorldView` is in the `world_loading` group meanwhile,
`SceneRouter` keeps the screen dark until the group is empty, `Game` starts its HUD, music and
the river sounds (`Audio.prepare_river`, one per frame) on separate frames and does not tick
the voyage until the river is built. `RiverCamera` keeps the horizon still: it follows
the calm surface of the water and not the waves, never comes closer for a mishap, turns at most
`TURN_MOST` and tilts at most `TILT_MOST`, and makes one soft swing to the side with more water at a
waterfall (`mishap_show_test` measures it on a rough leg). `RiverGuests` groups what is only there to be looked at:
`BankActs` (scenes on the bank, planned from the river and so the same for everybody, figures in
`ActFigures`), `DucklingRow` (reads the bits in the snapshot) and `GullGuest`. `RiverEffects` throws drops, sheets of water and fine spray (each kind is
one `SprayField`, a MultiMesh used as a ring buffer and moved by its shader). What stays on the surface is not
laid on top of it: `WaterMarks` paints the wake, the rings, the whirl an oar leaves and the foam into a map of the water around
the boat, seen from above (40 m wide, 640 pixels, 384 in Low; red is air in the water, green and blue which way it leans), and
`water.gdshader` reads it. So a wave of the wake bends the light like every other wave, and foam tears into lace, then threads, in the
texture the rest of the foam uses. The map moves in whole pixels (or it would shimmer), its place is the shader global `marks_place`,
and it is drawn only while a mark is alive. The wake is one piece (`WakeRibbon`): the last places of the boat, moved on with the current, are the
spine of two waves that open from the bow and of the churned trail, so its length, width and foam tell the speed through the water. It is worked out at most every
14 ms (`REDRAW`); a faster screen only moves it with the map in between. `CharacterModel` animates the crew: `CrewBody` shapes one of four builds and the clothes, `CrewHair`
the hair and beards, `LimbRig` bends arms and legs of two bones so that hands hold the oar and feet
stand on the stretcher, `FaceModel` blinks, looks and changes between moods, `CrewExtras` adds stars,
steam, breath, drips and the wet or frosted clothes (poses in `CrewPose`; the
hats are modelled in `HatModel` and `RiverHats` with the shapes of `HatKit`), `Hop`
carries crates and people in an arc when their state changes, `CargoView` the crates, `PopBoard` places floating
texts and keeps them off the crew (`WorldView.crew_on_screen`). `RiverAir` sets light and fog per river and keeps a third of the light in the shadows of a night,
`FogBackdrop` paints what is behind the solid fog (a wall around the camera that covers
everything farther away, then shapes that come only from the banks),
`CourseLine` draws the way of the boat (`BoatCourse` in the sim folder computes it),
`CrewTags` names, the own arrow and the arrow of `DockGuide`, `OarRing` the button beside the own
oar, `GameHints` picks the words (none while a panel is open), `HintRest` takes the line of keys away when
it has been read. `GameFeedback` puts the same small thing in words every 6 seconds at most. `Hud` breaks a banner longer
than `BANNER_WIDTH` into even lines. `GameFeedback` lets words for the same mishap take turns
and rocks the crew (`CharacterModel.wobble`) and the crates on every knock. `GamePanels` builds the panel of a phase;
`ArrivalHold` keeps the result or end panel back for `ArrivalHold.SECONDS` after the end of the
leg came on screen (a guest waits for its snapshot, at most `ArrivalHold.WAIT`), so the cheer at
the finish or the boat sinking (`WorldView`, from `outcome` in the snapshot) is seen;
`RiverCamera` rises over the finish meanwhile. `GamePanel.add_awards` puts the awards in a
column beside the panel, the waiting line names who is not ready. In a crew a mishap pop names
the player (`GameFeedback`, "Anna: SPLASH!"). `VoyageSim.buy` records the buyer; the voyage state
carries `buys`, `buyer` and `bought` and every other machine shows it in the boatyard
(`GamePanels.purchase_news`, `ShopPanel.announce`). `FinishLine` builds the buoys, the striped
posts with pennants (a dithered distance fade keeps them out of a close camera) and the delivery
dock `FinishLine.DELIVERY_AHEAD` past the line, where `BankDress`, `RiverWoods` and `FenScenery`
leave room.
`BoatModel` builds one of five hull shapes with the paint and pennant from `CosmeticDefs`:
`BoatLivery` paints the pattern of the paint along the hull (`CosmeticDefs.PAINT_PATTERNS`),
`PennantModel` the pole, line and waving flag with its figure.
`RiverHazards` draws the floes (one MultiMesh, moved from the smoothed clock) and turns the
driftwood in the whirlpools; the funnel with its arms of foam and the ring at the radius of the
pull is part of the water (`RiverWater`, `WaterShape.dip`). `VoyageChoice` (river or daily river, boat,
difficulty) is shared by `VoyageScreen` (solo) and the crew screen; `DailyScreen` and
`LogbookScreen` are `MenuModal`s of the main menu. A logbook card shows "Earned" or the count and
a thin bar of how far it is; in the demo the entries only the full game can earn
(`AchievementDefs.needs_full_game`, from the demo rules of rivers, legs, hulls and crates) stand
last and say "Full game". `VoyageChoice` shows a sample of the paint (`BoatModel.HULL_PAINTS`
for the classic one), how many paints and pennants are earned and the closest one to earn
(`VoyageChoice.closest_look`, `CosmeticDefs.next_goal` with a kind). `PauseMenu.describe` turns
the voyage state into the line under "Paused" (river, leg, boat, difficulty, contract).
`EndPanel` puts the last leg (it has no pay slip of its own) and its contract at the top of the
side column and picks its words with `EndPanel.reason_key`; its wishlist button opens the store
page of `GameConfig.STEAM_APP_ID` unless that is the test app.
`FenScenery` dresses the marsh, `CrateExtras` are the living parts of crates, `WispLight` shows
who sees. `RiverSynth` makes the sounds of water, wood and ducks at start.
`StagePicture` renders a small stage into a panel: the rower on a short pay slip, every part on
the boat in the boatyard (drawn once), the river, boat, paint and pennant picked on the New voyage
screen. `MedalBadge` draws the medal of a logbook card.
`RiverEffects` draws every kind of spray, the wake and the steam once behind the curtain of the first
river (`_rehearse`): the first drop used to stop the game while its pipeline was built.

### Pictures for the court

`PhotoBooth` has six small `SubViewport`s that share the world of the game and draw a single frame each: when
an event of the leg may become a picture (`Incident.of`) a second camera close to the face takes it a moment
later. Nothing is drawn between two pictures. Every machine takes its own; the court only says what, who and
when, and `picture()` finds it. `PhotoEye` looks for the place of the camera and refuses a bad picture; the captain
asks the booth (`WhoseFault.has_picture`) which moments have one. A picture of a prank is also shown at once:
`PrankFeedback` gives it to `PrankPoster`, and `PrankShow` holds the big props in the boat. `CourtPanel` shows them, `CourtStage` the row of the accused, `HatRack` who wears
whose hat, `PrankHint` what the grab key would do, `ErrandNote` the letter in the corner. The court sits
in front of the pay slip: `GamePanels.phase_of` gives it a phase of its own, the voyage already stands in
RESULT or ENDED.

### The one thing of a leg

Every leg is remembered for one thing. `LegWonders` (data) says which and where, from the river and so the same
for everybody; the rules know nothing of it. `LegWonder` starts it when the boat comes near and tells
the camera how far to look up (`look_up`, `RiverCamera.marvel_up`), `WonderSpan` plays what goes over the river,
`WonderWatcher` what stands on a bank or beside the boat, `WonderShow` the rest. Models are in `WonderKit` and
`SpanKit`, voices in `WonderSynth`, what glows in `glow.gdshader` (lanterns, sparks) and `beam.gdshader`
(beam, rainbow, northern lights). A thing that needs no landmark (`LegWonders.FREE` and `SPANS`) keeps away from
falls: after one the camera still looks down. Some legs have a light of their own (`RiverAir.LATE`). `LegCard`
shows the name of the leg when the crew has cast off. A new one: an id in `LegWonders.IDS`, `WONDER_*` in both
languages, a case in one of the three players, and a look at `tools\look.cmd 1280x720 wonders --rivers=N --legs=N`.

### A waterfall

The sim lets the boat fly for `BoatSim.AIR_TICKS` and knows a drop of `River.FALL_DROP`. What is seen is higher
(`RiverScenery.fall_drop`, the last one of Thunder Falls twice as high). `BoatRide` moves the hull: it hangs over
the edge, tips and falls, lands deep and comes up. `FallShow` is the clock of it (near, breathless, falling,
landed), read from the snapshot; `FallCrew` gives the crew its faces and arms, `FallFeedback` the sounds and
texts. The camera takes its place at the edge before the boat is there, stays up while the boat falls away from it,
and follows late. No shake, no zoom, no flash, no slow motion: `mishap_show_test` holds the limits, `fall_show_test` the order.
While the crew holds its breath the texts, the ring and the line of keys are gone (`Hud.hold_pops`).
See it with `--film=3 --leg=3 --fall=0` (`tools/film.gd`).

### Nothing between camera and boat

`Veil` tells every shader of the world where camera and boat are (two globals). `veiled()` in `look.gdshaderinc`
opens a round, dithered hole in whatever stands between them, and thins out what is right before the lens. Leaves and
living things always ask; what is drawn with `MeshKit.solid` asks only after `Veil.cover(node)`, which gives scenery a
copy of the material and never changes the shared one: the hull, the crew and the crates use that and stay whole. Rocks in
the river (group `Veil.KEEP`) and what lies lower than the gunwale never open, a gorge wall only where it really covers
the crew, and at the dock nothing does. A new shader for something tall has to call `veiled()` too.

### Renderer

The game uses **Forward+** since 0.10.0, before it was Compatibility. Measured on river 6 with the
scene of 0.9.7, 600 frames at 1920x1080 without vsync, RTX 3070 Ti:

| Renderer | mean | p95 |
| --- | --- | --- |
| Compatibility | 2.42 ms | 3.29 ms |
| Mobile | 1.55 ms | 2.02 ms |
| Forward+ | 1.74 ms | 2.25 ms |

Forward+ was faster than Compatibility here and brings contact shadows between things (SSAO),
glow in HDR and softer sun shadows. Mobile is a little faster and lacks SSAO. A PC without Vulkan or Direct3D 12
falls back to Compatibility by itself (Godot's `fallback_to_opengl3`), and CI draws on the
processor with `--rendering-method gl_compatibility --rendering-driver opengl3`; the driver
argument alone aborts a Forward+ project. So every shader has to work in both: test a changed
one with `--rendering-method gl_compatibility` too. Compatibility adds the sun in display colors, so
light burns out and shade goes black there, and the energy of light from the sky has no effect.
`RiverAir` gives it less sun and an even light in the colors of the sky (`PLAIN_SUN`, `PLAIN_SKY`).
`calm()` in `look.gdshaderinc` holds pale colors down, or snow and foam run out into one flat white:
every shader of the world writes `ALBEDO = calm(...)`. Contrast and saturation are lower there too.
Snowy pines keep a green of their own there: the cards under the snow got no light from the sky and were black.
Leaves have a part of their own there (`leaves.gdshader`): the core and the side in the shade are
lifted, or trees go black. Look at the shaded wall of Gravel Gorge, the pines of Mellow Creek and the snow
after a change.

### Materials and the graphics level

- `look.gdshaderinc` holds what the shaders share: the clock `flow_time`, the waves (`wave()`, the
  same formula as `WaterShape.wave`: change both), light along edges, depth.
- `Look` makes the materials and knows the level LOW, MEDIUM or HIGH. A shader with the line
  `//QUALITY` gets a second version with `LOW` defined (no depth or screen texture in the water).
  `Settings` picks the level from the graphics card (`Look.level_for`: own card HIGH,
  everything else LOW, because a wrong LOW still looks good and a wrong HIGH stutters) or from "Graphics" in the settings, and applies it at once. LOW also
  turns off SSAO, glow and antialiasing (Compatibility keeps two samples, it has nothing else
  against jagged edges), draws the 3D picture at 75 percent (a Steam Deck
  at 100: `Look.is_deck`, its screen is small and a soft picture shows) and halves leaves and spray.
- `MeshKit.solid` is the material of nearly everything: vertex color, grain, gloss
  (`MeshKit.glossy` keeps it in the alpha), wetness, a waterline and a cover of moss or snow.
- `WaterShape` tells the shaders where the hull is, so no water stands in the boat, and gives the
  view the height of the waves. The waves are view only: the sim knows a flat river.
- The pictures in `assets/art/` are made by `tools/bake_art.py` (numpy, scipy, Pillow), nothing is
  downloaded.

### The start

The engine shows `assets/icon/splash.png`, then the menu opens over the same picture without words,
and the live river fades in when it is built. The menu works before that, because it does not load
the game with it: a GDScript pulls in every class it names, and compiling all of them with their shaders
took over two seconds. `MenuBackdrop` knows the river only as `MenuLive` and lets a thread load
`MenuRiver`; the buttons go through `MenuDoors`, which loads `MenuRooms` (the screens, the rules, the
net) after the river, or at the first press. `test/unit/menu_start_test.gd` fails when the menu names a
class that needs the game. `Audio` makes its sounds on
a worker thread; one that is asked for before its turn is made at once (`Audio._stream_of`). `SoundCrowd` keeps
four oars, ducks and a crash from being one noise: the same sound twice at once is one, and a loud one is alone for a moment. While
nobody sees the world, `LegLoader.run_behind_curtain` builds for most of every frame instead of one piece: the more
the PC is busy elsewhere, the bigger the share it takes. Meshes that are always the same (parts of the crew, faces)
are kept (`MeshKit.kept`). The first seconds of the menu river are rowed on a thread while the scenery is
built (`MenuRiver`), and the sounds wait until that river is on the screen (`Audio.make_sounds`). `BootClock`
notes the steps: `tools\hitches.cmd 0 1920x1080 --start`, or a release build with `-- --boot-clock`.

The icon is drawn in code (`tools/icon_art.gd`, `tools\build_icon.cmd`), the two start pictures are
taken from the game (`tools\build_splash.cmd`). The logo of the engine is shown nowhere:
`test/unit/app_icon_test.gd` guards the project and the export presets.

## Autoloads

Order in `project.godot` matters (later ones use earlier ones).

| Name | File | Job |
| --- | --- | --- |
| `Events` | `src/autoload/events.gd` | Signal bus only. No state. |
| `Settings` | `src/autoload/settings.gd` | Loads `user://settings.cfg` into `SettingsData`, applies it at boot and on change. |
| `Platform` | `src/autoload/platform.gd` | Owns `backend`, `iap`, `entitlements`. Pumps SDK callbacks. |
| `Save` | `src/autoload/save.gd` | Holds the loaded save dictionary; files are handled by `SaveStore`. |
| `Audio` | `src/autoload/audio.gd` | Pooled SFX and UI players, `music` (a `MusicPlayer`), ducking, automatic button sounds. |
| `InputHints` | `src/autoload/input_hints.gd` | Tracks the last used device for glyph hints. |
| `SceneRouter` | `src/autoload/scene_router.gd` | Scene changes with a fade, global toast, dev tools hook. |

None of them contain game rules. Each keeps its logic in a plain class that is unit tested
(`SettingsData`, `SaveStore`, `SaveMigrations`, `InputGlyphs`, `PlatformFactory`, ...).

Accessibility and first launch: `SettingsData.flashes` off sets `Juice.calm_flashes` (no
blinking lamps); `color_safe_palette` also switches shirts and blades to
`CharacterModel.SAFE_SHIRTS` (Okabe-Ito hues) through `CharacterModel.shirt_of`; `ui_scale`
is the text size. `SettingsData.welcomed` false opens `WelcomeScreen` on the main menu once
(language, size, motion, flashes, colors). `CreditsScreen` lists the licenses of the engine,
the fonts and GodotSteam. `InputGlyphs.pad_style` (set by `InputHints` from
`Input.get_joy_name` and the `SteamDeck` environment variable) names pad buttons for Xbox,
PlayStation, Nintendo and Steam Deck pads; a moved stick is always "LS" or "RS", never "L3". A
second pad plugged in gets a toast once: there is no local co-op, every pad moves the one rower of
the machine. `BoatTrim` adds close-up detail to every hull.
`InputHints` was added to the list in the original brief because device tracking needs
`_input` and fits none of the others.

## Platform and store

```
game code
   |  Platform.entitlements.is_full_game() / owns_dlc(id) / owns(product)
   |  Platform.iap.purchase(product) / request_products()
   |  Platform.backend.unlock_achievement / set_stat_int / submit_score / fetch_top ...
   |  Platform.backend.lobby().create / join / create_host_peer / create_client_peer
   v
Entitlements ----> IapBackend ------------> NullIap                (editor, tests, no SDK)
     |                  \-----------------> PlatformInventoryIap   (Steam Inventory Service)
     v                                              |
PlatformBackend <-----------------------------------/
     |---- NullBackend    local JSON: achievements, stats, leaderboards, inventory
     \---- SteamBackend   GodotSteam through Object.call(), only if the extension is loaded

PlatformLobby (base: not available)
     |---- LocalLobby     NullBackend: two instances on one machine, ENet on localhost
     \---- SteamLobby     Steam lobby + SteamMultiplayerPeer (Steam networking)
```

- `PlatformFactory.create()` uses `SteamBackend` only when `ClassDB.class_exists("Steam")`,
  the singleton exists, Steam was not switched off (`--no-steam` or `NO_STEAM=1`) and
  `steamInitEx` reports success. Otherwise `NullBackend`.
- The GodotSteam 4.24 GDExtension is in `addons/godotsteam/`; its binaries are fetched by
  `tools\fetch_godotsteam.cmd`, not committed. The adapter is checked against the real
  Steam client with `tools\steam_check.cmd`. Details: `docs/steam-integration.md`.
- Every tool script runs with `NO_STEAM=1`, so tests never touch a real Steam account.
- `PlatformBackend` covers: achievements, stats (int and float), DLC ownership,
  leaderboards (`submit_score`, `fetch_top`, `fetch_around_player`) and the hosted item store
  (`list_store_items`, `start_purchase`, `owned_items`), the store page
  (`open_store_page`), rich presence and the co-op lobby (`lobby()`). Answers that need the
  network arrive as signals. Connect before calling: `NullBackend` emits before the call
  returns, `SteamBackend` on a later `tick()`.
- Co-op: `lobby()` gives a `PlatformLobby` whose `create_host_peer()` /
  `create_client_peer()` return a `MultiplayerPeer` for Godot's high-level multiplayer.
- Cloud saves are Steam Auto-Cloud: configured in Steamworks, no code.
- `ISteamMicroTxn` is deliberately not used. It needs an own web server.
- No paid random rewards. Every `StoreItem` / `StoreProduct` has fixed, listed content.
- Business models (`Entitlements.Model`):
  - `PREMIUM` (desktop): the purchase is the unlock. The demo is a separate export with the
    feature tag `demo` (`OS.has_feature("demo")`). DLC is asked from the platform.
  - `FREE_WITH_UNLOCK` (mobile): free download, one non-consumable product
    (`GameConfig.FULL_UNLOCK_PRODUCT`) unlocks the full game through the `IapBackend`.
- In `NullBackend` and `NullIap` purchases succeed only in debug builds
  (`simulate_purchases`), so a release build without a real store never hands out paid items.

Game code asks `owns(...)` and never calls a store SDK.

## Save

`SaveStore` (JSON):

- every file has an integer `version`; `SaveMigrations.migrate()` upgrades step by step
  (`_v1_to_v2`, `_v2_to_v3`, ...) and fills keys that are missing;
- atomic write: write `save.json.tmp`, parse it back, move the old file to `save.json.bak`,
  rename the temp file over `save.json`;
- recovery: broken main file is moved to `save.json.corrupt` and the backup is used; with
  no usable backup the game starts with defaults; a file from a newer build is kept as
  `save.json.newer` and never overwritten in place;
- `SaveStore.last_status` tells what happened, `Save` turns it into a toast.

To change the format: bump `CURRENT_VERSION`, add one migration step, add
`test/fixtures/saves/vN.json` and a test. Old steps are never edited. Version 7 (0.4.0) adds
the paint and pennant of the profile. Version 8 (0.22.0) adds the season: seals by stage id, and `free`, how many stages
are open because their river was won before there was a map. Version 9 (0.23.0)
marks a save from before the harbour (`season.had`), which keeps all kits, all errands and high water.

## Settings

`SettingsData` holds the values; `Settings` applies them: master / music / SFX volume (the
UI bus follows SFX), window mode, vsync, graphics level, UI scale (`content_scale_factor`), language,
reduced motion, color-safe palette flag and input bindings. Bindings
are stored as `InputEvent` objects in the config file, only for actions the player changed.
`Settings.rebind` never leaves one key on two actions: the other action gets this one's old key
(`InputGlyphs.same_input`), and the settings screen says so in a toast. The screen shows the key
and the pad button of every action side by side under "Keyboard" and "Gamepad", and the voice
volume only while voice chat is on. `SettingsScreen._show_row` keeps the row of the focus and its
neighbours whole in view.
`ui_*` actions are not rebindable so menus always work.

## UI

- Base size 1920x1080, stretch mode `canvas_items`, aspect `expand`. 1280x800 (Steam Deck),
  16:10 and ultrawide get more space instead of bars. Layout uses containers and margins,
  never fixed screen positions.
- The smallest font in the theme is 24 px, which is 16 px on a 1280x800 screen. A test
  enforces it.
- `ThemeBuilder` builds the theme in code from `Palette`; `tools/build_theme.cmd` saves it
  to `src/ui/theme/main_theme.tres`, the project default theme. Font: Outfit (OFL). Panels are
  painted planks in a rope frame with brass corners (`assets/art/panel.png`), the small plates on
  the river one board with a brass line (`board.png`), both nine patches.
- `GlyphCap` draws a prompt: keycaps, colored pad buttons with letters or signs, sticks, d-pad,
  shoulders and triggers. Its text comes from `InputHints` as before.
- Every screen works with keyboard, gamepad, mouse and touch: a first focus is set on
  open, focus states are visible, `UiOverlay` locks the screen below a modal and gives the
  focus back on close.
- `ui_accept` and `ui_cancel` are overridden in `project.godot` to add gamepad A and B.
  Godot's defaults have no gamepad button for them.
- In a window under 1200x675 the interface is drawn bigger by itself (`SettingsData.scale_in`), so the small text never falls under 15 pixels.
- Texts are translation keys from `locale/strings.csv` (en, sk). No literal UI text in code.
- Motion goes through `Juice` presets and respects the reduced motion setting.

## Dev tools

`DevTools` reads arguments after `--` and attaches a tool node from `tools/`:
`--autoplay=smoke` (scripted playtest with screenshots), `--netplay=host|guest1` (network
test with 2 to 4 processes), `--trouble=...` (crash and kick test) and `--bench=N` (performance bench).
The `tools/`, `test/`, `docs/`, `ci/` folders and gdUnit4 are excluded from exports.
