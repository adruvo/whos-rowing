# Who's Rowing? - game design

Online co-op physics comedy for 2 to 4 friends, playable alone with bot rowers.
PC only. Steam, planned price $5.99, with a free demo.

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
  get 30 percent more push and a coin. The HUD shows every oar as a ring so the crew can
  find a rhythm by eye, and a meter shows how in sync the last strokes were.
- A steering hint (arrow) shows which side must pull harder to stay in the deep lane.

## Crew

- Stand up, walk on the deck, fall in, swim, climb back at the hull, pull a swimmer
  aboard by standing next to them, grab a crate from the water and lift it on deck.
- A swimmer left far behind is brought back by a rubber duck after a few seconds, so
  nobody is out of the game.
- Solo and empty seats: bot rowers copy the rhythm of the humans. With no human rowing
  they keep a slow stroke of their own.

## Cargo

Eight crate types with a silly label, value, mass, grip and fragility: rubber ducks,
fine china, anvils, odd socks, pickles, fireworks, bees, hot soup. Fragile crates crack
on hard hits and pay less. Anvils barely slide but make the boat heavy.

## Boatyard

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

## Rivers

Three rivers, each with four legs of rising difficulty: Mellow Creek, Gravel Gorge,
Thunder Falls. Each won voyage unlocks the next river. The seed shuffles the
middle segments, stretches lengths and places rocks, so a leg is never quite the same;
host and guests build the same river from the same seed.

## Hats

Eight hats. Three are free, the rest unlock from profile stats (crates delivered, swims,
strokes in sync, voyages won). The pirate hat needs the full game. Hats and stats are the
only things kept between voyages, plus one saved solo voyage to continue.

## Multiplayer

Host-authoritative, 2 to 4 players, invite only, no own servers.

- The host simulates boat, cargo, crew and river. Guests send 7 bytes of input 30 times a
  second and get a snapshot under 260 bytes 15 times a second, which they interpolate.
- Transports behind one interface: ENet (direct address, also used by every automated
  test) and Steam lobbies with invites through the template's GodotSteam integration.
- Lobby: Host / Join / Invite, pick a hat, cast off.
- Proximity voice is not built. The planned interface is in [plan.md](plan.md).

## Demo and full game

Demo: the first river with two legs, ending on a friendly "wishlist / buy the full game"
screen. No store call is made from it yet. Full game: all rivers, four leg voyages and
the pirate hat. The demo is the same build with the `demo` feature tag (or `--demo`).

## Look, sound, feel

Low-poly 3D built in code, no imported art: chunky boat, round crew with squash and
wobble, stylized water shader with foam at rocks, banks and hull, bunting at the finish.
Sounds are synthesized (squeaky oars, thunks, splashes, horn). Screen shake, short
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
| Shout / honk | H | right stick click |
| Pause | Esc | Start |
