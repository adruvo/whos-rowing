# Trouble on the river

A rock asks one rower to steer. Trouble asks the crew to talk: somebody has to leave the oar, somebody
has to say who. Five characters live on the rivers and all of them want something from this boat.

Two rules hold for every one of them, so a crew that has met one can guess the next:

- **A crate over the rail buys everybody off.** One person can do that alone, at once, and everybody
  sees who threw what.
- **The better answer takes two jobs at the same time** and costs nothing but talking.

Whoever does nothing loses something anyway, and it looks like a joke, not like a number.

## Who comes

| | The crew sees | It has to decide | Two jobs | One crate | Nobody does anything |
| --- | --- | --- | --- | --- | --- |
| **Nibble & Sons**, beavers | heads with yellow teeth swim across from the bank | who gets up, who rows on | one honks: they freeze with their paws on their ears. One throws them out while they do. A beaver that is not frozen slips away and slaps | they jump after it and thank you | halfway the crate cracks, then they carry it off, and it floats down the river as a lodge with a smoking chimney |
| **Lady Gertrude**, a goose | a shadow circles over one bench | who distracts, who grabs | she stares at whoever honked last and bites whoever stands before her. Grab her from behind | put it on the deck beside her: she hatches it and the bench is free | she rows. Backwards. Then she leaves with the lightest crate and drops it in the river far ahead |
| **Bartholomew**, the toll troll | a rope with flags from bank to bank, a troll on a stone with a baton | sing, pay or ram | he points at one of the crew: that one honks, all others are quiet, then all together at the end. A wrong voice costs a note | he waves you through | he takes the dearest crate himself and hands over a receipt |
| **the Haddock brothers**, a rival tub | a horn from behind, a tub with a hook comes up on one side | hold on to the crate or steer into them | one tears the hook off the crate, or the others ram the tub. Once they flee with the crate: catch them up, stroke by stroke | hit the tub with it: both crates swim | they wave with it, and next time they sit on it |
| **the Haddocks' net** | a row of floats with a gap on one side | round it, or through it | all row back until it hangs loose, one at the bow unhooks. Forward strokes pull it tight | they haul in their catch and forget the boat | a brother paddles up, picks a crate, lifts the net and tips his hat |
| **Auntie**, the kraken | the water goes dark, bubbles, one very large eye | who helps whom | an arm holds one oar. The rower alone can only hold it, strokes in sync with a second one win it back, a third may tickle the arm | she eats it, burps, and a crate that was lost today comes up again | the oar snaps. Half its strength until the yard, and Auntie has a toothpick |

**Merged:** the snag was only an obstacle, nobody was behind it. It is the Haddocks' net now: the same
rule (row back, unhook), but somebody sits beside it with popcorn. **Dropped:** hull damage as the price
of beavers, holding the boat still for the troll (eight seconds of nothing), throwing back at the kraken.

## A place on the boat is an answer too

Since 0.21.0 the boat has places (`stations.md`), and each of the six gives one of them something to do.
The old answers stay, whoever is nearest does what is nearest.

| | A place that helps |
| --- | --- |
| **Beavers** | the pump hoses those at the plug, as good as a honk. A crate in somebody's arms is not carried off |
| **Goose** | takes no crate that somebody holds |
| **Troll** | cannot take a crate that somebody holds, he takes the next dearest |
| **Haddocks** | the pole fends the tub off in three pushes, the tiller rams it, a held crate does not hang on the hook |
| **Net** | the pole at the bow loosens it, while the others row back |
| **Auntie** | the pole tickles the arm from the bow |

## The big ones

Four more kinds end the chapters of the season (`season.md`): the troll wedding, the Haddock regatta, the ice bell
and Auntie's lunch. They are built like the others, with the same record and an actor each, but `StageRules` deals
them, never `TroubleDealer`: they start at once, a crate over the rail does not buy them off, and a stage is only won
when the big one is beaten. A line under the river bar (`SeasonNews.river_line`) says how it stands. Two more live only on the
open river: the river customs and old Gustav, the catfish (`open-river.md`). Kind 13 is a visitor of the open river, one of fourteen.

## By number of players

- **1:** the ducks do the second job. A duck quacks at the goose so that she looks away, the ducks sing
  the troll's notes in between, they stop rowing in the net, they pull with you against the kraken.
  Timers are a third longer, one beaver, no pair of troubles ever.
- **2:** exactly one for each job. The boat stands still or turns meanwhile, that is the price.
- **3, 4:** two do it, the others keep the boat off the rocks and know better. The troll points at
  anybody, three beavers instead of two.

## What changes

- **By river** (`TroubleDefs.WEIGHTS`): beavers, goose and troll are at home on Mellow and Gravel, the Haddocks say hello at the end of Mellow, the
  net lies in the fog of Murmur, the tub likes the fast water of Thunder. In the cold of the Floes
  beavers stay frozen longer. On Corkscrew Auntie waits before the end.
- **By twist** (two per character): beavers go for a crate or for the plug in the hull; the goose
  stays on her bench or tries another one every nine seconds; the troll points at one after the other
  or begins with a chord; the tub hooks from the left or the right; the net's gap is near the middle
  or hard at the bank. Auntie takes the oar of anybody.
- **By memory.** Everybody remembers how it ended the last time, also in the next voyage of the same
  captain (`SaveProfile.moods`). Beavers who were thrown out come with ear muffs (deaf: grab them at
  once, from any side), fed ones with a bib, after a win with golden helmets. A goose that was thrown
  wears a colander, one that hatched well brings a gosling, one that got away wears a captain's hat.
  The troll who got his song or his crate has a bow tie, sits on it and needs a note less; rammed, he
  has a bandage and a chain for a rope; after a win a crown. The brothers have plasters, cooking pots
  or your crate as a bench. Auntie keeps a napkin or the oar as a toothpick.

That is the fifth voyage: the same six, in another order, with another twist, and with a grudge.

## The dealer

`TroubleDealer` places them when the river is made, from the seed of the voyage, so every machine knows
the places and only the captain's rules know the rest.

- One comes about every hundred meters, that is what a crew rows in 45 seconds; the first river has
  more room. What is left of a leg is shared out evenly, so its end is not empty. Never before a waterfall, in its pool or before a jam, and rocks around those who stand
  in the river are cleared away.
- Never the same character twice in a row, not over a yard either. Never two at once: one that is due
  while another is aboard waits, and the troll falls asleep with the rope down. After each the river
  is quiet for eight seconds, and for 24 after somebody was paid with a crate: generous crews are
  left alone, so paying is dear but never worse than looking away. The price stands over the water.
- One pair is meant: from the third river on, on a last leg, the goose may come while the troll wants
  his song.
- The first leg begins with one little beaver and has the goose, the second brings the troll and the
  last one of the first river the Haddocks. Their net is on Murmur from the second leg on. A first meeting is a third slower, and shows one picture of a key over the person who can act.
- Auntie comes on the last leg of Corkscrew Run, and otherwise once in about eight voyages from Gravel
  on, never twice in one.
- Nothing begins on the last 50 meters.

## How it is built

`TroubleDefs` is the table, `Trouble` the base of the rules, `TroubleSim` steps at most two of them.
Every trouble writes its whole state into the same record: kind, twist, phase, place, way, whom it
means, a crate, a count, progress, and how it ended last time. The snapshot carries zero to two of these
records, ten bytes each, and one general event. A new trouble is a row in the table, a rule file, a view file and its words:
no new packet, no new protocol. A guest who takes the helm goes on from the record.

## What it feeds

Every trouble names whom it happened to and who did something about it, or something stupid. The court
(`Incident`) gets a photograph with both in it, the face and the character: bitten, slapped, the wrong
note, pulled at a tight net, hugged by Auntie, and the theft with everybody who only watched. Three errands
(`ErrandDefs`) need them: buy somebody off, sing when it is not your turn, be bitten.
Doing nothing is never a photograph of one person: the character is in the picture.
