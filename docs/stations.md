# Stations and kits

Until now everybody had one job, and getting up was a cost without a prize. From 0.21 on the boat has
four places besides the benches. Each is one step from a bench and has one button: **hold the row
button, and you do what the place is for.** Whoever stays beside an empty bench takes **both oars**.

A station has to pass three questions: what does somebody shout because of it, what goes wrong when
nobody does it, and what is there to do in the first five seconds. One that is only stood at is not a
station.

## The four places

| | Where | Holding the button | Somebody shouts | Nobody there |
| --- | --- | --- | --- | --- |
| **Pole** | bow | plants the pole on the next rock, floe or bank in reach and shoves the bow away from it; a crate that swims in reach comes aboard on the hook. From here one sees through the fog | "Rock left, push!", "I have the green one!" | the bow takes the hit, what fell in stays in, in fog all row blind |
| **Pump** | behind the cargo | throws water out, half as much again as a bucket. Two at it are twice as fast. | "We are filling up, who pumps?" | every hole in the hull leaks and wild water comes over the rail: the boat gets heavy, the deck slippery, the crates go, in the end the boat |
| **Tiller** | stern | left and right turn the boat, with the oars or against them. It pushes nothing | "Row, both of you, I steer!" | one turns with oars only, so somebody has to stop rowing for every bend |
| **Cargo** | beside the crates | leans on every crate in reach: they stay through a knock and a fall, nothing cracks, animals calm down | "Fall! Hold the cargo!" | a fall and a hard knock throw a part of it over the rail, the goat goes for a walk |

The bucket stays for a wet place without a crate or a pump beside it. None of the four is a waiting
room: the pole has a rock every few seconds, the tiller is always worth something, and pump and cargo
are places one runs to and leaves again.

**Both oars.** When the friend beside you gets up, both oars are yours at once, without a button. Each
pulls at 70 percent and nobody is in time with you; left and right ease one of them, so one person
alone can still steer. So two carry the boat while two work, and a crew in time with all four oars is
still the fastest thing on the river. A duck does the same beside an empty bench.

**What the troubles want from the places** (`trouble.md`): the pole unhooks the Haddocks' net and
fends off their tub, the tiller rams it, the pump answers the beavers who pulled the plug, and a crate
somebody holds can neither be hooked nor carried off.

## By number of players

- **4:** two and two is what the river asks for most of the time. Before a fall three work and one rows.
- **3:** one works, the other two row. Who works moves: pole in the rocks, pump after a fall.
- **2:** one rows with both oars, the other works, and they change. Holes leak half as much.
- **1:** the ducks row on when you get up and one of them keeps a foot on the tiller. No holes and no
  spray to run after. No station is ever needed to arrive, each one saves something.

## Learning by doing

Since 0.24.0 every line comes once in the life of a player, whether they went there or not, and on the map the
first three stages teach one place each at most (nothing, the crates, the pump). One place per leg, when the river asks for it, with one line and one key: Mellow 1 only rows. After
that the first of these that comes up: a fall (cargo), water in the boat (pump), a rock (pole), and
from the second river on a bend (tiller). Who already did it does not get the line.

## Six kits, two per voyage

The captain packs two kits before the voyage, the crew sees them in the plan. The first step is
aboard from the start, the yard sells the second and the third. The third changes a rule of the game.

| | 1, aboard | 2 | 3, the rule | Shouted |
| --- | --- | --- | --- | --- |
| **Racer** | the drum: ducks keep time, and the bonus for rowing in time is a third | big blades and a sail | **One is two:** both oars of one person pull in full and count as in time | "Take both, I go forward!" |
| **Tinker** | the big pump: one pumps for two | tar and plates: pumping a dry boat mends it, and a shiny hull (nine tenths) pays 35 | **Not today:** a boat that breaks swims on for a moment. Pump it half dry and it lives, once a leg | "Everybody to the pump!" |
| **Fisher** | the long pole, and a ladder | the net: with somebody at the bow, crates come in by themselves | **The river pays back:** a crate that was fished out is worth double, three a leg | "Throw it in, I fish it out!" |
| **Icebreaker** | the iron bow: floes cost nothing | rubber on the bow, higher rails, and an anchor | **Straight through:** a fast bow breaks the rock and its stone pays 20, four a leg. The crates feel it | "Faster! And hold the cargo!" |
| **Circus** | two more animals aboard, straw under them | jugglers: a thrown crate finds whoever can catch it, on a pier or on deck, and the horn | **Hop:** honk, and every animal kicks the boat forward | "Honk! No, not now!" |
| **Smuggler** | the hold: the dearest crate goes below, nobody loses or steals it. High rails | a second crate below, and a deep keel. Whoever is bought off wants two crates | **Hot goods:** what is below pays double, but water to the knee ruins it | "Keep it dry down there!" |

The eighteen parts of the old yard are in there or on every boat: tiller, short pole and lookout belong
to every boat, spare oar (a duck that rows along) and repair stay in the yard as they are.
**Dropped** as things to buy on their own: plates, rails, deck, blades, keel, because they only changed
a number; they come along with a step that somebody does something with.

**An old voyage keeps its worth.** A saved one counts what was paid for the parts of each kit, packs the
two kits with the most in them, gives the steps that were paid for and pays the rest back in coins.

## Where only one place helps

The bots were at the pump and at the pole for less than five percent of the time, because something else did the job as well.
Two moments of the season (`season.md`) belong to them alone: **only the pump puts the burning wedding cake out**, and
**only the pole opens the door the ice bell has shut** and takes the hook of the regatta tub off the bow. In "Shh" the pump is
the quiet way to send beavers home, because a horn wakes the freight.

## Over the net

The captain's rules decide, as always. A guest predicts walking, both oars and the hands on every
station. The tiller also turns the picture of the boat at once: the guest adds the turn of the inputs
the captain has not used yet and lets it go as they arrive, so 150 ms are not felt in the hand.
Nothing about a station is remembered between two ticks except where somebody stands: late joiners,
leavers and a new captain find every place as it is. Whoever drops out leaves a duck on the bench.

## Measures

Bots, on top of the troubles and the islands of 0.20 (`tools/station_probe.gd`, `tools/kit_probe.gd`, `tools/sim_probe.gd`). Read them as sizes.

| | Goal | Measured |
| --- | --- | --- |
| The 15 pairs of kits, coins a leg | within 15 % | 272 to 310, 14.0 % |
| Four players, each away from the oar | 25 to 60 % of a leg | 30, 29, 27 and 25 % |
| The rarest place, four players | 5 % of the time | pole 4.8, pump 4.8: just short; cargo 21, tiller 43 % |
| Crates lost, four players, with the places and with oars only | | 3.9 % and about 42 % |
| Voyages of two, crates lost and coins | not harder than 0.20 | 14.3 % (it was 16.7), 964 coins (819) |
| Voyages of three | not harder than 0.20 | 8.3 % (22.5), 1092 coins (807) |

A tick of the rules costs 0.37 to 0.40 ms with four bots at the places, it was 0.20 to 0.26. A frame on High took 3.62 ms against
3.61 ms in 0.20.0; two rounds before, with other work on the PC, said 4.6 against 3.7 ms.
