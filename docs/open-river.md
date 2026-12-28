# The open river (0.25.0, crossroads 0.26.0, visitors 0.27.0)

The season is over after twelve stages. What then? A critic asked for "a reason for evening three", and this is
it: a voyage that never ends, never repeats itself and only rises. It is made of parts the game already had,
mixed in ways nobody wrote down.

It opens once a crew has met the first big one of the season, won or lost (`Season.has_open_water`), in the full
game, under "How to row" beside the stages and the long voyages.

## A stretch

One leg of one river, with

- **the rule of a client**: fragile, post, animals, ice, night, hush, pairs (`MixCode.RULES`), with that client's
  cargo;
- **a big one, or none**: the cake, the regatta, the ice bell, the kraken's lunch, and two that live only here;
- **the guests**: whoever the river brings, or a pair that comes together;
- **a prize**: 120 coins, the next part of one of the two kits aboard (the post says which one and what it does), a mended hull or a lifebuoy.

All of it is one number (`MixCode`), and that number stands where the stage of the season stands: in the river, in
the voyage, in the save, on the wire. So every machine makes the same stretch from it, and every rule that asks
"which stage is this" works without knowing about the open river.

## The crossroads

After the yard the crew stands before **two signposts** on a page of its own (`CrossroadsPanel`, `WayBoard`), each with a
picture of that river with its big one (`WayPicture`), one risk, one reward. **Everybody points**: the own rower lifts an arm at
a post and the name hangs under it.

- Most arms win. In a tie the wearer of the bucket decides, and without a bucket the duck does, which likes trouble: the
  way with the big one. So one vote is worth talking about, and the bucket is worth something (`Crossroads`, sim).
- When everybody has pointed there are 4 seconds to change one's mind, after a change 2.5. Whoever says nothing for
  20 seconds has no vote. Somebody alone points and goes.
- The two ways are drawn by `Mixer`:

- One way is quiet, the other has a big one and a prize. That is the question: a safe stretch, or the prize.
- Every third stretch has a big one on both ways.
- New pairs of a rule and a big one wait at these gates: the braver way always has one, the other one at the
  first gate and half of the time later. All other ways are made of what the crew knows, so there is something new on the tenth evening too.
- A lifebuoy is only drawn on every fourth stretch.
- What a crew has met is kept in the save of everybody aboard (`Season.met`). Never the same leg twice in a row, and the last three stretches are avoided.
- The two posts never show the same river or the same pair of guests, and neither do two crossroads in a row (`Mixer.AGAIN`).

## How it rises and how it ends

| Stretch | The water (`Mixer.level`) | Crates that have to arrive |
|---|---|---|
| 1 | normal | half |
| 2 to 8 | high water 1 to 7, a step for each | half, from 3 on 8 percent more for each |
| 9 and on | high water 7 | up to 95 percent |

Somebody alone needs half of these shares and has three crates tied down, two people need four fifths of them.

A crew has **two lifebuoys**. Too few crates, a sunk boat or a big one that wins costs one: the boat is raised
with half a hull, and the crew stands at a new crossroads as far down the river as before. Without a lifebuoy the
voyage is over. What counts is how many stretches lie behind the crew.

**This evening** is a new river every time. **The river of the week** is the same for every crew in the world
from Monday to Sunday, and it does not look at what the crew has met. No server is asked: the week is the seed.

## The two big ones

**The river customs.** A blue launch rows ahead of the boat, and the inspector writes in his book. The lamp
is green: row. It turns yellow, he lifts his telescope: 1.4 seconds. It turns red: **no oar in the water and
nobody walks about**, while the current carries the boat wherever it likes. One mark for every look at which
somebody moved. Four marks (five for three and four people) and he takes the dearest crate and the stretch is
lost. A crate over the rail is a present, and he forgets two marks. What it is for: a crew that has learned to
row together has to learn to stop together.

**Old Gustav, the catfish.** He takes the rope at the bow and pulls to one side, then to the other. **Only the
oars of the side he pulls to tire him**, the others help him. So half of the crew rows and the other half keeps
its hands still, and every few seconds they change. Somebody with both oars steers against him. A crate over the rail
is a quarter of the way, a waterfall helps. After a minute he swims off with the rope.

## Visitors

All pairs of a rule and a big one take a crew twelve hours, and near the end of them it once waited 83 minutes for a new one. So
after **five stretches without anything new** (`OpenRun.dry`, kept in the save as `open_dry`) somebody floats by whom nobody
has met: fourteen of them (`VisitorDefs`), each once. The signpost says "Somebody you have never met". When all are old
friends, one of them comes again.

Each wants one thing, says so in one shout, and nobody is worse off for not doing it:

| Wants | Who | Gives |
|---|---|---|
| some honks | a moose that dreams, a frog at a piano | its wave, a tip |
| everybody honks at once | the bathtub admiral, a shark, a diva | a tip, a push, a tip |
| not a sound until the boat is past | a granny who counts stitches, the big duck | a mended hull, a dry boat |
| no oar in the water for 2.5 seconds | a bear asleep, a tortoise in a race | whole crates, a push |
| a hand at the rail | a phone that rings, the smallest lighthouse, a penguin in a fridge | a tip, a dry boat, whole crates |
| a crate | a hungry sheep, a vending machine | 80 coins and a mended hull, 125 coins |

A visitor is a trouble (`TroubleVisitor`, `VisitorActor`) with the number of its owner in the count of the record, so it travels,
is adopted by a new helm and is seen by a late guest like all others. Who comes stands in the `MixCode`. It has the water to
itself: whoever would come less than 64 m away stays at home (`TroubleDealer._welcome`). Nobody comes to a big one that has the
leg to itself, to guests in pairs, and nobody who wants noise to a cargo that sleeps. Whoever loses the stretch before the visitor
is in sight has not met it.

## Measured

`godot --headless --path . -s res://tools/open_probe.gd -- [runs] [players] [stretches] [trace]` rows it with bots
that know every place of the boat. The numbers are in [plan.md](plan.md).
