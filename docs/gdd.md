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
   stacked on the deck and they slide. Everybody hurries at the dock (40 percent faster), a crate
   can be thrown aboard from the edge, and one press sits down from anywhere on it. A duck in the crew
   throws a crate aboard every two seconds until eight are there. Sit at your oar to say you are
   ready; **whoever sits already hoists**: two strokes swing a crate aboard, so a full crew loads twice as fast as one
   that waits (up to eight crates, more only by hand). When every human sits and nobody hoists, a short countdown casts off. When half of
   the crew sits, the others have 20 seconds. Whatever is still on the pier stays.
2. **River.** Row down a river built from seeded segments: calm water, rock garden,
   rapids, narrow gorge, low bridge, waterfall. Hits damage the hull and throw cargo
   overboard. Crates float for a while and can be fished out by a swimmer.
3. **Delivery.** From the second leg on somebody had a secret errand; after the leg the river court shows up to three
   photographs and asks whose fault it was (`docs/whose-fault.md`). At the finish line the crates still on deck are paid by type and
   condition, plus bonuses for time, strokes rowed in sync and a dry crew. The crew has a
   moment first (a cheer at the finish line, or the boat going down with everybody aboard),
   then the pay slip comes with up to three crew awards that name players: who swam, who
   rowed too fast, who met the bridge, who pulled a friend out, who kept the beat, who rowed
   most and who enjoyed the view. The end of a voyage names the crew of the whole voyage.
4. **Boatyard.** Spend the coins on the next step of one of the two kits, on a repair or on a duck, then the next leg. The first who is ready starts a clock for the
   others (5 s on the pay slip, 15 s in the yard, 8 s more after a purchase), so nobody waits for a sleepy friend.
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
- **Pushing off.** A boat that leans on a bank or a rock for half a second is pushed free by the
  next stroke anybody starts, with no button of its own. It comes off whirling, not tidy. Another push
  in the same corner makes the rocks smaller for the boat, so nobody hangs there for long.
- A boat pinned on rocks for six seconds is still lifted over them by the river.
- Arrows on the water show where the boat goes if nobody touches an oar, red from the spot
  where it hits something. In the fog they know no more than the rower.
- The current swings a boat that lies across the river or points back up it around again, and
  hard rowing up the river hardly holds it. Hammering the button is a bad way to row, but it
  still gets down the river.

## Together

On thirteen of the 24 legs something stops the boat until every hand aboard does the same. It pays 10 coins, costs no hull, and gives way in the end also
to a crew that does nothing. (These are the first two of their kind; what comes to the boat and needs hands is the next big step, see plan.md.)

- **The jam.** The river is shut from bank to bank: beaver logs, lily pads, broken ice, the arm of something in Corkscrew Run. Only strokes in sync push,
  two to five of them, then it bursts. The first one waits half a minute after the first dock of the first river: it teaches rowing together with a wall
  instead of a sentence.
- **The edge** (Thunder Falls, second and last leg). The boat stops halfway over the waterfall and teeters. Everybody has to leave the oar and run to the
  bow, then it tips.

Alone the duck does its half.

## Trouble

Five characters live on the rivers and want something from the boat: beavers, a goose, a toll troll, two brothers in a
rival tub with a net, and Auntie, who is a kraken. One comes about every 45 seconds. Each has two answers: a crate over
the rail, which one person can do at once, or two jobs at the same time, which costs nothing but talking. They remember
how it ended. Everything about them is in [trouble.md](trouble.md).

## Forks and piers

From the second leg on the river splits around an island: a signpost with two pictures, five seconds to agree, and five
arms that each ask for something else. On piers clients wait for the crate with their mark, and it is thrown while the
boat passes. Gravel Gorge is the river of piers, Thunder Falls the river of forks. Everything about them is in
[forks.md](forks.md).

## Quiet water

Between the obstacles there is something every 15 seconds or so, and none of it changes how rowing works:

- **Lost ducklings** sit beside the lane, away from rocks, falls, fog and ice. Row close and one swims
  behind the boat; each that arrives pays 8 coins (at most 12 per leg). A hard knock scares the last one
  of the row away. The first leg explains it in one line.
- **Scenes on the bank** begin when the boat comes: an angler who catches a boot and falls in, a goose
  that chases a villager, a diver, a cow, a bear, penguins, frogs (`BankActs`). Only to be looked at, the
  same for everybody, every 33 m of open river.
- **The first leg forgives**: one knock throws half of the crates on board overboard at most, so the first
  pay does not hang on the first rock.
- **A gull** lands on somebody's head in calm water and leaves at the first knock.

## Boats

Five hulls, picked before a voyage (the crew screen or the solo voyage screen).
Each asks for another way of rowing. They are not equally good: four bots bring home 91 percent of
the crates in the tub, 89 in the dinghy, 78 in the barge, 75 on the raft and 60 in the shell (Mellow
Creek, three voyages each, the tub two), one bot alone between 31 and 63 percent. Each asks like this:

| Boat | How it rows | Opens |
| --- | --- | --- |
| Dinghy | turns when one side pulls, goes straight when both do | always |
| Washtub | round and deep: every stroke spins it, only a crew in rhythm goes straight; dodges on the spot, rocks hurt it less, crates sit tight | first voyage won |
| Barge | long, heavy, flat: strokes hardly turn it, it is steered by holding an oar in the water early; glides far, more hull, crates slide | four contracts done |
| Racing shell | long, light, fast, but it rocks: a stroke nobody answers tips it toward that side, an answered one steadies it. Rocked over, whoever stands goes into the river and the top of every stack too. Rowers pair up and call strokes | 300 strokes in sync |
| Log raft | logs tied together: slides sideways like on ice, so it is pointed down the river early; rocks hardly hurt it, but there is no rail, crates go over at the first shove | 15 swims |

The demo rows the dinghy only.

## Difficulty

Picked with the boat. Every step changes what the crew does, not only numbers:

- **Gentle**: soft rocks, the yard mends the whole hull for free, and the ducks steer the boat for
  the crew, in the fog too. For a first evening with friends who never played.
- **Normal**: the game as described here.
- **Wild**: no arrows on the water, so the crew reads the river itself; rocks bite harder, the yard
  patches nothing, and a stroke that nobody matches pulls with 80 percent. Every leg pays a
  quarter more.
- **High water 1 to 7**: the bell ringer opens it (`season.md`), a won step opens the next one for everybody aboard. Each step keeps the rules before
  it and adds one: a leaking hull, living cargo only, guests in pairs, no arrows, night, only strokes in rhythm pull fully, three quarters of the crates or nothing.
  Why this and not something else: `third-evening.md`.

## The season

A map takes a crew from the harbour to the sea in twelve stages of two legs. Each has a client, one rule that changes the evening, and three seals: arrive
with half of the crates, keep the client's wish, dare the crew's folly. Every third one ends with a big one. Everything about it is in [season.md](season.md).

## The open river

After the first big one a crew can leave the map: a voyage without an end, mixed out of rivers, client rules, big ones and guests. Two signposts at
every crossroads and everybody points at one, the water rises with every stretch, two lifebuoys. Everything about it is in [open-river.md](open-river.md).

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
- Hands on friends: the grab key takes a hat, puts the crate in your hands on a rower's head or throws a
  standing friend onto the bench; a honk right behind somebody costs the stroke. Three pranks a leg for each friend.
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
The first start asks once whether the player wants to talk, the first lobby asks whoever was not asked
there: no, while a key is held, or an open microphone. A test tone and a bar for the own voice are there
only after a yes, and the microphone is open only while that question is on the screen.

## Cargo

Eighteen crate types with a silly label, value, mass, grip and fragility. Eight just sit
there: rubber ducks, grandma's china, anvils, socks, pickles, fireworks, bees, soup. Fragile
crates crack on hard hits and pay less. Anvils barely slide but make the boat heavy. The
very last crate aboard is tied down, so nobody arrives with nothing.

Ten live (`CargoLife`). They join the draw one after the other from the second leg on (goat and soda
on the same one). Crates are drawn, not promised: on the first leg of its own a kind is there with a
chance of about 30 to 65 percent.

| Crate | What it does | What the crew does |
| --- | --- | --- |
| Bowling balls | roll with hardly any friction and crack what they hit | wedge them in |
| One goat | gets bored and hops, in the end over the side | somebody stands next to it |
| Soda | every knock adds pressure, then it shoots off | keep it still, row softly |
| Fresh ice | melts, pays by what is left, wets the deck | be quick, bail the water |
| Warm egg | cools down when nobody is near | keep it by a rower |
| Live fish | gasp and lose freshness in a dry boat | leave a little water in, do not bail it all |
| Flour | soaks up water above a low level, in the river at once | bail, keep it off a wet deck |
| One parrot | left alone it shouts the crew's last call again; the ducks obey it | somebody minds it, the crew checks who called |
| Hens | a spinning boat upsets them and they flap toward the rail | row straight, stand by them |
| Honey | sticky: crates next to it hardly slide | build the load around it |

Fish and flour pull the crew in two directions on the same boat: one wants water, the other
none. The parrot makes the crew say who called.

## Water in the boat

Hard hits, waterfalls, wild water, holes in the hull and melting ice fill the boat. Water makes it heavy, crates slide and a
full boat takes damage.
Standing on the deck with empty hands, hold the row button to bail, better at the pump. It is work for a person,
so somebody has to leave an oar (a duck bails too, slowly, when it is told to). In a dry boat the
bucket is just as busy and stays empty: a secret errand may ask for exactly that.
Somebody alone has no holes and no spray to run after.

## Four places besides the oars

Up from the bench, hold the row button and do what the place is for (`docs/stations.md`): the **pole** at the bow, the **pump**
behind the crates, the **tiller** at the stern, and both arms on the **cargo**. Whoever stays beside an empty bench has **both
oars**, each at 70 percent, and eases one with left or right. One place is taught per leg, when the river asks for it.

## Boatyard

A crew packs two of six **kits** before the voyage (`docs/stations.md`). The first step is aboard from the start, the yard
sells the second (150) and the third (280), and the third changes a rule. Beside them hang two things for every boat. Four cards,
each said in full. The first boatyard of the first river has no contracts. A wreck is patched to half of its hull for free, so
one bad leg does not doom the next.

| Kit | 1, aboard | 2 | 3, the rule |
| --- | --- | --- | --- |
| Racers | the drum: ducks (and bots) row to a beat, the sync bonus is a third | big blades and a small sail | one with both oars rows like two in time |
| Tinkers | the big pump, one pumps for two | plates, pumping a dry boat mends the hull, a hull of nine tenths pays 35 | a boat that breaks has 14 seconds to be pumped half dry, once a leg |
| Fishers | a long pole and a rope ladder | somebody at the bow: crates that swim by come in by themselves | the first three crates out of the river pay double |
| Icebreakers | the iron bow: cuts through floes, ice costs nothing | rubber on the bow, higher rails, and an anchor | a fast bow goes through a rock, which pays 20 (four a leg), the crates jump |
| Circus | two more animals and a deck with grip | jugglers: a thrown crate finds its catcher, and the horn | honk and every animal kicks the boat forward |
| Smugglers | the dearest crate goes into the hold, high rails | a second crate, and a deep keel | what is below pays double, but water over the half ruins it |

| For every boat | Effect | Price |
| --- | --- | --- |
| Repair | restores 50 hull | 40, any time |
| Spare oar and duck | one more rubber duck rows with you, as long as a seat is free: two for one or two players, one for three, none for four | 130 |

The daily river comes with two kits of its own, the same for everybody. Who has never brought a crate home is not asked: the first
voyage has the tinkers' and the fishers' kit. A voyage that was saved with parts of the old yard gets the kits most was paid for,
the steps that were paid for, and the rest in coins.

Prices are fixed and visible. Nothing is random and nothing costs real money.

Between two legs the board shows two of twenty-five **contracts**: one extra goal for the next leg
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
| Stern first | go backwards somewhere on the last 15 m before the finish (from the third leg); 0.3.0 asked for the finish line itself, which the current made nearly impossible |
| Not a scratch | the hull takes no hit |
| Polar dip | everybody aboard swims once (from the third leg) |
| Diver | fish two crates out of the water, however they got there (from the third leg) |
| Metronome | eight strokes in sync in a row |
| Scenic route | take a third longer than par, without missing the day |
| Blacksmith | three more anvils, all of them arrive |
| Fish market | three crates of live fish, two arrive fresh |
| Bakery | three sacks of flour, all arrive dry |
| Henhouse | three crates of hens, all arrive |
| Wet feet | arrive with the boat a third full of water |
| Forward only | not one back stroke by a person |
| Clean blades | no oar catches a crab |
| Pirouette | turn the boat a whole circle once, and arrive |
| Lookout | somebody stands on the deck through the last quarter of the river |
| Not a scratch on the ice | no floe touched (ice rivers only) |

## Rivers

Six rivers, each with four legs of rising difficulty: Mellow Creek, Murmur Marsh, Gravel
Gorge, Thunder Falls, Icebell Inlet, Corkscrew Run. Each won voyage unlocks the next river. The seed shuffles the
middle segments, stretches lengths and places rocks, so a leg is never quite the same;
host and guests build the same river from the same seed.

**Murmur Marsh** is the river that makes the crew talk. Lilac dusk, willows, reeds, lamps and
pads. In its fog nobody sees further than the bow, except one: the **wisp** sits on one rower
at a time and that player sees the stumps ahead. The fog has depth: drifting banks, a hidden
moon, lamps and willows as silhouettes. Those show where the banks are, never a stump; a
stump comes out of the fog about two boat lengths ahead. Every fog bank it picks another rower,
so everybody leads and everybody listens. When it picks a duck, the duck quacks the way. Tested
with bots: crews that call win, silent crews hit five to fifteen times as much.

**Icebell Inlet** is the river of rhythm on the ice. Cold blue water, snow banks, pale light.
Across the river lie doors of drifting ice that shut and open again. The doors of one stretch
share a beat and open one after the other like a green wave: a crew that keeps a steady stroke
meets every door open. Each door has a lamp on both banks, read from far away: green open, red
shut, blinking amber for the last moment before it changes, and a small bell rings when a door
ahead opens. A crew that stalls calls stop, everybody brakes at once, and goes together on the
bell; a crew that brakes on one side only turns into the ice. Ahead of a door the water squeezes
through the gap and draws the boat toward it, and a boat that leans on the ice slides along it
toward the door. Somebody has to call stop (on the gentle river the ducks wait by themselves). Only for a boat
with one person the ice gives way, see Alone. Floes cost hull on the first touch, an icebreaker bow cuts through. A decent crew rows
every leg in two to three minutes.

**Corkscrew Run** is the river of counter-rowing. Warm green water, sandy banks, orange
flowers. Whirlpools sit near the banks: they spin the boat and pull it toward the eye, and
the lane runs past them on the far side. To get out one side rows back while the other pulls,
against the spin, then both pull together. Crates and swimmers in the water circle the eye.
The last leg brings a waterfall and floes too.

### What a leg is remembered for

Every leg has one thing the crew talks about afterwards, and is named after it. It only plays, it never helps or hurts.

| River | Leg 1 | Leg 2 | Leg 3 | Leg 4 |
| --- | --- | --- | --- | --- |
| Mellow Creek | a sheep on the sails of a windmill | a duck as big as a house that looks after the boat | a bell so loud that the birds leave | a gate that falls shut right behind the boat |
| Murmur Marsh | three ghosts leave their wreck and row along | hundreds of lanterns at dusk | totems that turn their heads | the beam of a lighthouse in the fog |
| Gravel Gorge | a runaway mine cart overhead | a keyhole of rock | a giant who opens an eye | melons from a catapult |
| Thunder Falls | the bones of something big, with a jaw that chatters | two kings of stone who look down | a train that hangs over the edge | a drop twice as high, with a rainbow |
| Icebell Inlet | a snowman that waves | a choir of penguins | northern lights | a whale |
| Corkscrew Run | a pumpkin that laughs | balloons | fireworks at night | arms as thick as trees |

## Logbook

Forty entries (achievements) from lifetime stats kept in the save: deliveries, rhythm, streaks,
crabs, swims, friends pulled out, fished crates, calls and honks, waterfalls, bumps, clean legs,
full loads, contracts and every kind of contract, every river, gentle and wild, each boat, daily
rivers, goats, ice and eggs, a big payday. The logbook screen shows each with its progress, earned
first. The end panel names what is new in one line. Steam achievements carry the same names in
capitals; none is sent while the game runs as the Steam test app.

## Cosmetics

Forty-three things to wear or fly, all earned by play, never sold, nothing random:

- 24 hats. Three are free, the rest unlock from profile stats (crates delivered, swims,
  strokes in sync, voyages won, calls, waterfalls, ice, honey, eggs and parrots delivered, a
  streak, a big payday, the marsh, the ice river, every river, tickets of the river court). The pirate hat and the later
  ones need the full game.
- 12 paints for the whole boat: the hull's own colors and eleven more, from deliveries, legs,
  rhythm, rivers, boats, bumped floes and a big payday.
- 7 pennants at the stern (none, stripes, duck, skull, star, checkers, waves) from won voyages,
  rubber ducks, the raft, daily rivers, kinds of contracts and the third step of the high water and lunch with Auntie.

Paint and pennant are picked with the boat; guests see them. Cosmetics and stats are the
only things kept between voyages, plus one saved solo voyage and one saved crew voyage.
There is no lasting power: friends of different hours can always row together.

## The next voyage

The end panel says what the next voyage is good for: the river that just opened, or the
closest hat, paint or pennant and how much is missing. Everybody presses New voyage, guests too, and the crew is
back at the dock without a lobby. The captain picks the river there.

## The first river

On the first leg the game says only what is needed: an arrow over the crate, the deck and the
seat, one line about rowing together, and two buttons. After half a minute a beaver's dam shuts the river, and only rowing together opens it. Standing up, bailing and calls come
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
- **The captain may leave.** The crew stays together: a guest takes the helm by itself, a duck takes the empty seat, and the voyage goes on from
  the place where the boat was (at the dock, in the boatyard and at the end, too). Nobody presses anything. When the old captain comes
  back it is with the same crew, as a guest in the old seat. Since 0.17.0 nobody sees a stop: every machine rows on by itself until the new captain has the helm.
- Every end has a reason on the screen: line lost, thrown out, other version
  (with the number of the captain's version), crew full, closed.
- **The voyage is saved by everybody** after each leg. Whoever hosts next can go on with it,
  with more or fewer players.

## Alone

Solo is a full game, with one duck and the same rivers. The duck keeps the beat, listens to
the calls and shows the way in the fog when the wisp picks it.

One person cannot be a crew, so a boat with one person never stands for long. This holds only while nobody else
is aboard, also when the others dropped out; from two people on nothing changes:

- The current takes a slow boat along: the slower it goes down the river, the faster the water runs for it. Dead water carries nobody.
- Ice gives way: a shut door is a bump and a second, no wait. The floes are shouldered aside.
- A push off the land comes after a fifth of a second instead of half a one, and the boat goes off down the
  river instead of whirling.

## Demo and full game

Demo: the first river with two legs, ending on a friendly "wishlist / buy the full game"
screen. No store call is made from it yet. Full game: all rivers, four leg voyages and
the pirate hat. The demo is the same build with the `demo` feature tag (or `--demo`).

## Look, sound, feel

Low-poly 3D built in code, no imported art: chunky boat and oars, round sailors and ducks
with big eyes, brows and mouths that show what they feel (row, cheer in sync, panic when
tipping, shame after a slip), squash and stretch, cartoon foam, bunting at the finish.

The waterfall is the big moment of a leg, the one people clip. The river goes quiet, texts and keys leave, the crew holds
its breath and looks at you; the boat hangs over the edge, then falls away from the camera with arms, crates and
ducklings in the air, into a ring of water. All of it without shaking the picture.

Floating texts never overlap: equal ones count up ("CRACK! x3"), others move aside.
Sounds are synthesized (dipping blades, creaking wood, thunks, four sizes of splash,
quacking ducks, a screaming crew, a river bed that grows in rapids). Every river has a band
and a tune of its own, from a tuba that is always a little late to bells under the ice; one bar is
one good stroke, the drums get louder with the crew's rhythm, rapids add rolling toms, and at the
dock the tune is half asleep (`docs/music.md`). Splashes and coin
pops. A knock jolts the boat, the crew and the load, never the picture: the camera makes one
soft swing after a waterfall or when the boat tips over, and nothing freezes the game (0.12.1).
The own stroke is always heard: a wooden knock of its own that
nothing makes quieter, and the river steps back for a sixth of a second.
Reduced motion is respected, and nothing in the game moves the picture by itself. No cue is color alone: the lamps at the ice have two places (above: shut, below: open), the oar
ring fills and turns its arrow, names stand over the heads. Display font Titan One, text font Outfit (both OFL).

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
| Read the secret letter (hold) | Tab | View |

Seated, the walk keys shout left, right, row and stop. On the deck with empty hands the row
button bails.

Every action has a key (or mouse button) and a pad button of its own choice, side by side in the settings. For hands that cannot tap for an evening
there is "Hold the key to keep rowing".

| Other | Keyboard | Gamepad |
| --- | --- | --- |
| Pause | Esc | Start |
