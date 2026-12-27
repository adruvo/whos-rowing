# What brings a crew back on the third evening

**Since 0.23.0** the bell ringer opens high water and its seven steps are rules, see [season.md](season.md). What follows is how it began.

Correction (0.17.0): this was written for a third evening, but all six rivers take a crew that wins about one and a half
hours. High water opens after three won voyages, so already on the first evening.

When a crew has seen all six rivers, it knows the crates and has a favorite boat. Hats and paints are nice, but nobody
calls three friends for a hat. What the games these friends also play do about it:

| Game | What is new on the third evening | What it costs the players |
| --- | --- | --- |
| Overcooked | stars on every kitchen; a level that was scraped through asks to be done well | nothing, but it is a score, and one person wants it more than the others |
| [PEAK](https://peak.wiki.gg/wiki/Ascents) | ascents: a won climb opens the next one, each keeps all rules before it and adds one (lethal falls, more hunger, heavier items, cold nights) | nothing: the same mountain is a new problem |
| Lethal Company | a quota that rises until the crew breaks | the run always ends in a loss, which is the joke there |
| [Sea of Thieves](https://www.seaofthieves.com/news/milestones-update) | captaincy: a named ship, a logbook and milestones without an end | hours, and friends who play less fall behind |

## Candidates

1. **High water**: seven steps on the rivers we have. A won step opens the next one, each keeps the rules before it and adds one. *For*:
   the crew has a sentence to call each other with ("we are at three, the hull leaks now"), some rules change
   who does what in the boat, nobody gets stronger than a friend. *Against*: needs a crew that wins now and then.
2. **The crew's book**: who rowed when, how often the boat sank, the best moment of every evening. *For*: funny, personal. *Against*: read once, it
   brings nobody back by itself. Good beside 1, not instead of it.
3. **Stars per leg**, as in Overcooked. *For*: cheap, clear. *Against*: rewards the clean run, and our best evenings are the messy ones.
4. **Endless river** until the boat sinks, with a crew record. *For*: a run of any length. *Against*: ends in a loss every time, and our rivers live
   from their one remembered place on every leg, which an endless one does not have.
5. **A weekly river** with a board of friends. *For*: a date in the week. *Against*: the daily river does it already, and boards wait for the own Steam app.

## Chosen: high water (built in 0.16.0)

It opens after three won voyages in the list of the difficulties. The captain picks it; **everybody aboard**
keeps a won step, so any of them can be captain next time.

| Step | New rule | What the crew has to do about it | Pays |
| --- | --- | --- | --- |
| 1 | 25 s at the dock | share the loading: who hoists, who carries | +5 % |
| 2 | rocks cost 30 % more hull | talk about the line | +10 % |
| 3 | the hull leaks | somebody leaves the oar and bails, again and again | +15 % |
| 4 | no free patch in the yard | money for repairs or for parts | +20 % |
| 5 | only living cargo | somebody minds the goat | +25 % |
| 6 | no arrows on the water | read the river and call | +30 % |
| 7 | a stroke nobody matches pulls with 75 % | keep the beat with all of the above | +40 % |

The end panel names the step that has just opened and its rule, that is the line the crew leaves with. Step three gives a pennant with waves, so other
crews see who has been there. Rules in `DifficultyDefs`, tests in `test/unit/tide_test.gd`.

## What it is worth (measured for 0.17.0)

Four bots, one voyage on each of the six rivers, crates of 192 that arrived. They repair, buy nothing else, and win every voyage:

| normal | 1 | 2 | 3 | 4 | 5 | 6 | 7 |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 145 | 145 | 136 | 138 | 138 | 144 | 144 | 131 |

So the steps are hardly harder than one another, and 1, 4 and 6 change nothing for a bot (bots do not read arrows, people do). One voyage per river is too
few for small differences. Two rules could be bought or were thinner than they said: the bilge pump removed four times the leak and now takes half of it, and
"only living cargo" used five of the ten kinds and now uses all. The steps that are only a number are to be replaced by rules, see plan.md.
