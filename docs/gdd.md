# Who's Rowing? - game design

Online co-op physics comedy for 2 to 4 friends, playable alone with bot rowers.
Desktop only. Steam, planned price $7.99, with a free demo. What 1.0 holds and what is done
of it: [plan.md](plan.md).

References: How to Fish, RV There Yet?, PEAK, Chained Together, Moving Out.

## Hook

One boat. Every player has exactly one oar. Nobody rows in rhythm, so the boat spins,
slams into rocks and the cargo flies overboard.

## The loop

1. **Dock.** Crates stand on the pier. Carry them aboard (grab, walk, put down). They are
   stacked on the deck and they slide. Sit at your oar to say you are ready; when every
   human sits, a three second countdown casts off. Whatever is still on the pier stays.
2. **River.** Row down a river built from seeded segments: calm water, rock garden,
   rapids, narrow gorge, low bridge, waterfall. Hits damage the hull and throw cargo
   overboard. Crates float for a while and can be fished out by a swimmer.
3. **Delivery.** At the finish line the crates still on deck are paid by type and
   condition, plus bonuses for time, strokes rowed in sync and a dry crew.
4. **Boatyard.** Spend the coins on a boat part or a silly add-on, then the next leg.
5. A voyage is 4 legs (2 in the demo), about 15 to 20 minutes. The hull carries over
   between legs. A sunk boat ends the voyage; coins and stats earned so far count.

## Rowing

- Press the row button to dip and pull one stroke (16 ticks at 30 ticks per second),
  release to lift the blade. On a gamepad trigger a half press is a shallower, weaker stroke.
- Keep holding after the pull and the blade drags in the water: a brace that brakes
  and turns the boat toward that side.
- Pressing again before the blade has recovered "catches a crab": no push, lost time.
- The second button rows a back stroke (back-paddle).
- An oar pushes at its own position, so one oar alone turns the boat. Left and right
  seats alternate along the hull.
- Two oars that enter the water within a few ticks of each other are **in sync**: both
  get 30 percent more push, and 4 percent more for every further stroke of the streak (up
  to 8). A meter shows how in sync the last strokes were.
- **Whose oar is it?** The blade has the color of the rower's shirt, ducks have plain ones. An
  arrow stays over the own head, names show at the dock and on the first strokes.
- A ring floats beside the own oar: the button, the moment it is ready again, and an arrow
  for the way this oar turns the boat.
- The sync bonus of a leg (up to 90 coins) pays for the **share** of strokes in sync, from
  30 percent to 95 percent, not for rowing long.
- A boat pinned on rocks for six seconds is lifted over them by the river. Nobody has to
  restart because the boat got stuck.
- Arrows on the water show where the boat goes if nobody touches an oar, red from the spot
  where it hits something. In the fog they know no more than the rower.
- The current swings a boat that lies across the river or points back up it around again, and
  hard rowing up the river hardly holds it. Hammering the button is a bad way to row, but it
  still gets down the river.

## Boats

Three hulls, picked before a voyage (the crew screen or the solo voyage screen). None is better,
each asks for another way of rowing:

| Boat | How it rows | Opens |
| --- | --- | --- |
| Dinghy | turns when one side pulls, goes straight when both do | always |
| Washtub | round and deep: every stroke spins it, only a crew in rhythm goes straight; dodges on the spot, rocks hurt it less, crates sit tight | first voyage won |
| Barge | long, heavy, flat: strokes hardly turn it, it is steered by holding an oar in the water early; glides far, more hull, crates slide | four contracts done |

The demo rows the dinghy only.

## Difficulty

Picked with the boat. Every step changes what the crew does, not only numbers:

- **Gentle**: soft rocks, the yard mends the whole hull for free, and the ducks steer the boat for
  the crew, in the fog too. For a first evening with friends who never played.
- **Normal**: the game as described here.
- **Wild**: no arrows on the water, so the crew reads the river itself; rocks bite harder, the yard
  patches nothing, and a stroke that nobody matches pulls with 80 percent. Every leg pays a
  quarter more.

## Daily river

One river a day (UTC), the same for every crew: river, seed, crates and one **twist** come from the
date. Three legs, the dinghy, normal difficulty. Twists change what the crew looks after: zoo day
(only living cargo), glass day (china, pickles, soup, eggs), heavy day (anvils and bowling balls),
blind day (no arrows). The menu shows the twist, the own best of the day and the crew board. The
board is one Steam leaderboard per day; while the game runs as the Steam test app nothing is
written there and the screen says so. A crew can row the daily river too (river list of the crew
screen).

## Crew

- Stand up, walk on the deck, fall in, swim, climb back at the hull, pull a swimmer
  aboard by standing next to them, grab a crate from the water and lift it on deck.
- A swimmer left far behind is brought back by a rubber duck after a few seconds, so
  nobody is out of the game.
- Solo and empty seats: rubber ducks copy the rhythm of the humans, badly. Every duck has
  a personality: the **eager** one jumps the beat (and rows alone when nobody else does),
  the **late** one lags behind, the **dreamy** one watches butterflies and misses strokes.
  Now and then one pulls backwards.
- Ducks have focus. A steady human beat raises it and they slip less, hectic rowing makes
  them worse, a shout wakes them up. Solo with one duck reaches about 75 percent in sync.

## Calls

Everything the crew must say can be said without a voice, in any language.

- **Seated**, the walk keys shout: left, right, row, stop. Both hands stay on the oar.
- **The wheel** (hold, push, let go) has eight calls: row, look there, right, sorry, stop,
  bail, left, nice one. A call is a bubble over the head, a whistle with its own tune and a
  pose. Ducks obey left, right, row and stop.
- **Look there** puts a marker on the spot in the river the player points at.
- A crew member can be muted: no calls and no voice from that person on this machine.

## Voice

Voice of the crew from where they sit, dull when they swim. Off by default; then push to
talk, an open microphone is the player's own choice. Works only over Steam, pieces are
passed on at once and never stored. Automated runs never open the microphone.

## Cargo

Thirteen crate types with a silly label, value, mass, grip and fragility. Eight just sit
there: rubber ducks, grandma's china, anvils, socks, pickles, fireworks, bees, soup. Fragile
crates crack on hard hits and pay less. Anvils barely slide but make the boat heavy. The
very last crate aboard is tied down, so nobody arrives with nothing.

Five live (`CargoLife`), and come one at a time, from the second leg on:

| Crate | What it does | What the crew does |
| --- | --- | --- |
| Bowling balls | roll with hardly any friction and crack what they hit | wedge them in |
| One goat | gets bored and hops, in the end over the side | somebody stands next to it |
| Soda | every knock adds pressure, then it shoots off | keep it still, row softly |
| Fresh ice | melts, pays by what is left, wets the deck | be quick, bail the water |
| Warm egg | cools down when nobody is near | keep it by a rower |

## Water in the boat

Hard hits, waterfalls and melting ice fill the boat. Water makes it heavy, crates slide and a
full boat takes damage.
Standing on the deck with empty hands, hold the row button to bail. It is work for a person,
so somebody has to leave an oar (a duck bails too, slowly, when it is told to).

## Boatyard

The panel recommends four parts that help now, what the crew can pay for first. "All parts"
opens the rest. The first boatyard of the first river has no contracts. A wreck is patched to
half of its hull for free, so one bad leg does not doom the next.

| Item | Effect | Levels |
| --- | --- | --- |
| Repair | restores 50 hull | any time |
| Hull plates | 40 more hull | 2 |
| High rails | crates need a harder hit to go overboard | 2 |
| Grippy deck | crates slide less | 2 |
| Big blades | stronger strokes | 2 |
| Keel | less spinning, also less turning | 1 |
| Lazy anchor | stop rowing and the boat holds against the current | 1 |
| Tiny sail | a small push forward, all the time | 1 |
| Spare oar and duck | one more rubber duck rows with you | 2 |
| Horn | your shout becomes a honk | 1 |

Prices are fixed and visible. Nothing is random and nothing costs real money.

Between two legs the board shows two of sixteen **contracts**: one extra goal for the next leg
for a fixed pay. Taking one is free and failing costs nothing, so a weak crew is never punished
for trying.

| Contract | Goal |
| --- | --- |
| Handle with care | no crate gets a crack, two crates of china more |
| Express | a little faster than par |
| Dry socks | nobody falls in |
| The whole load | every crate of the dock arrives |
| Show rowers | six strokes of ten in sync |
| Goat farm | three more goats, two arrive |
| Cold drinks | three blocks of ice, two arrive at half size |
| Tower | three crates on top of each other at the finish |
| Library run | not one call and not one honk on the river: row by looking |
| Stern first | cross the finish backwards (from the third leg) |
| Not a scratch | the hull takes no hit |
| Polar dip | everybody aboard swims once (from the third leg) |
| Diver | fish two crates out of the water, however they got there (from the third leg) |
| Metronome | eight strokes in sync in a row |
| Scenic route | take a third longer than par, without missing the day |
| Blacksmith | three more anvils, all of them arrive |

## Rivers

Four rivers, each with four legs of rising difficulty: Mellow Creek, Murmur Marsh, Gravel
Gorge, Thunder Falls. Each won voyage unlocks the next river. The seed shuffles the
middle segments, stretches lengths and places rocks, so a leg is never quite the same;
host and guests build the same river from the same seed.

**Murmur Marsh** is the river that makes the crew talk. Lilac dusk, willows, reeds, lamps and
pads. In its fog nobody sees further than the bow, except one: the **wisp** sits on one rower
at a time and that player sees the stumps ahead. The fog has depth: drifting banks, a hidden
moon, lamps and willows as silhouettes. Those show where the banks are, never a stump; a
stump comes out of the fog about two boat lengths ahead. Every fog bank it picks another rower,
so everybody leads and everybody listens. When it picks a duck, the duck quacks the way. Tested
with bots: crews that call win, silent crews hit five to fifteen times as much.

## Logbook

Forty entries (achievements) from lifetime stats kept in the save: deliveries, rhythm, streaks,
crabs, swims, friends pulled out, fished crates, calls and honks, waterfalls, bumps, clean legs,
full loads, contracts and every kind of contract, every river, gentle and wild, each boat, daily
rivers, goats, ice and eggs, a big payday. The logbook screen shows each with its progress, earned
first. The end panel names what is new in one line. Steam achievements carry the same names in
capitals; none is sent while the game runs as the Steam test app.

## Hats

Eight hats. Three are free, the rest unlock from profile stats (crates delivered, swims,
strokes in sync, voyages won). The pirate hat needs the full game. Hats and stats are the
only things kept between voyages, plus one saved solo voyage and one saved crew voyage.
There is no lasting power: friends of different hours can always row together.

## The next voyage

The end panel says what the next voyage is good for: the river that just opened, or the
closest hat and how much is missing. Everybody presses New voyage, guests too, and the crew is
back at the dock without a lobby. The captain picks the river there.

## The first river

On the first leg the game says only what is needed: an arrow over the crate, the deck and the
seat, one line about rowing together, and two buttons. Standing up, bailing and calls come
when they are needed or on the second leg.

## Multiplayer

Host-authoritative, 1 to 4 players, no own servers.

- The host simulates boat, cargo, crew and river. Guests send their last three inputs 30
  times a second and get a snapshot of about 300 bytes 15 times a second.
- A guest's own oar and character answer at once (predicted), everything else is played
  back smoothly a moment later. Tuned for a round trip of 120 ms with some loss.
- **Who may come in** is chosen by the host and can be changed at any time: friends
  (default), only with an invite, closed. There is no public lobby list, so no strangers.
- **A lost guest keeps the seat.** A duck rows for them, the game tries to get back by
  itself, and after a crash the menu offers the way back to the crew. The seat is theirs for
  90 seconds, after that also when nobody else took it.
- **Late guests** come in at the dock, on the river or in the boatyard.
- The host can throw a player out; they stay out until the crew ends.
- Every end has a reason on the screen: captain left, line lost, thrown out, other version
  (with the number of the captain's version), crew full, closed.
- **The voyage is saved by everybody** after each leg. Whoever hosts next can go on with it,
  with more or fewer players.

## Alone

Solo is a full game, with one duck and the same rivers. The duck keeps the beat, listens to
the calls and shows the way in the fog when the wisp picks it.

## Demo and full game

Demo: the first river with two legs, ending on a friendly "wishlist / buy the full game"
screen. No store call is made from it yet. Full game: all rivers, four leg voyages and
the pirate hat. The demo is the same build with the `demo` feature tag (or `--demo`).

## Look, sound, feel

Low-poly 3D built in code, no imported art: chunky boat and oars, round sailors and ducks
with big eyes, brows and mouths that show what they feel (row, cheer in sync, panic when
tipping, shame after a slip), squash and stretch, cartoon foam, bunting at the finish.

The waterfall is the big moment of a leg: the camera swings to the side, the crew looks
into it screaming, the cargo lifts off the deck, then a crown of water at the landing.

Floating texts never overlap: equal ones count up ("CRACK! x3"), others move aside.
Sounds are synthesized (dipping blades, creaking wood, thunks, four sizes of splash,
quacking ducks, a screaming crew, a river bed that grows in rapids). The band is a tuba that is
always a little late, banjo, squeezebox and xylophone; one bar is one good stroke, the drums
get louder with the crew's rhythm and rapids add rolling toms (`docs/music.md`). Screen shake, short
hit-stop (solo only), splashes and coin pops; reduced motion and screen shake settings
are respected. Display font Titan One, text font Outfit (both OFL).

## Controls

| Action | Keyboard | Gamepad |
| --- | --- | --- |
| Row (press in rhythm, hold to brace) | Space | A or right trigger |
| Back-paddle | Shift | X or left trigger |
| Walk / swim | WASD or arrows | left stick or D-pad |
| Sit down / stand up | E | Y |
| Grab / put down | F | B |
| Calls: hold, push, let go | Q | LB |
| Look there | C or middle mouse button | right stick click |
| Talk (when voice is on) | V | left stick click |
| Shout / honk | H | RB |

Seated, the walk keys shout left, right, row and stop. On the deck with empty hands the row
button bails.

| Other | Keyboard | Gamepad |
| --- | --- | --- |
| Pause | Esc | Start |
