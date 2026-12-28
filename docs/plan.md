# Who's Rowing? - plan

## Roadmap to 1.0

Own designs only: no level, name or art of another game. What is there today is about one evening: all
24 legs are about 54 minutes of water, and bots finish the six rivers in about 62 minutes. The goal is a
first playthrough and at least ten more hours, that is what the next steps are for.

| Part | 1.0 | Now |
| --- | --- | --- |
| Rivers, four legs each | 6 | 6 |
| Cargo types | 18 | 18 |
| Hulls | 5 | 5 |
| Kits, two on a voyage, three steps each | 6 | 6 |
| Contracts | 25 | 25 |
| Difficulties | 3 and high water | 3, and seven rules of high water |
| Daily river with a crew leaderboard | yes | yes, board writes wait for the own app |
| Cosmetics | 40 | 43: 24 hats, 12 paints, 7 pennants |
| Achievements | 40 | 40, local; Steam writes wait for the own app |
| Crew: reconnect, late join, kick, saved voyage | yes | done, see below |
| Calls without voice, voice over Steam | yes | done, voice untested between people |

Price $7.99, desktop only (Windows, Linux, Steam Deck), free demo.

**Not planned**, on purpose: lasting power or a long grind (it splits friends by hours
played), eight players, player against player, a public lobby list.

Milestones:

1. **Crew that holds together** (this one): connection, calls, second river, contracts,
   living cargo, solo.
2. **Reasons to come back**: daily river with one shared seed, three difficulties, two new
   hulls that row differently, 8 more contracts, own Steam app with stats and achievements.
   Before it: an evening with 2 to 4 real people on real lines.
3. **Content** (done in 0.4.0): rivers five and six, five cargo types, eight add-ons, cosmetics.
4. **Release**: balance from playtests, store page, demo on Steam, Steam Deck check.
   0.9.0 is the release candidate of the game itself; the store side waits for the owner.
   0.9.1 is a polish round on look, words and feel; the owner judges the game not ready for 1.0.
   0.9.2 closes the weak spots of 0.9.1: the first leg built at once, plain hats, a slow CI job.
   0.9.3 is a fresh-eyes audit of the four player evening: who does what, and the comedy.
   0.9.4 closes what that audit left open: the crew screen, whirlpools, the boatyard, the finish.
   0.9.5 is a fresh audit of the late game, the logbook, the looks, settings, pause and the demo.
   0.9.6 closes the three things that audit left open: the wild last legs, the demo logbook, settings.
   0.9.7 is a pad-only evening at Steam Deck size, a Slovak pass and the first launch of a new player.
   0.10.0 is the look: a new renderer, water, light, banks, splashes, crew, crates and panels.
   0.11.0 is the crew with real arms and faces, falls, gorges, and an end of a leg that always arrives.
   0.12.0 is broken rock, weak hardware, a fast start, an own icon and mishaps worth watching.
   0.13.0 is a calm picture, quiet water with something in it, a way off the bank and a menu in half the time.
   0.13.1 is a crew that stays together when a machine stands still.
   0.14.0 is a waterfall worth a clip, one thing to remember on every leg, and nothing between you and the boat.
   0.15.0 is water that behaves like water, a line that forgives a freeze, and a boat alone that never stands.
   0.16.0 is a crew that rows on when its captain is gone, a wake that tells the speed, a quick dock and seven steps of high water.
   0.17.0 is a boat that never stops while the helm changes hands, a night one can read, and controls for more hands and eyes.
   0.18.0 is a secret errand for somebody, hands on friends, a court after the leg that asks whose fault it was, and a tune for every river.
   0.19.0 is trouble on the river: six characters who want something from this boat, and need two of the crew to be sent away.
   0.20.0 is a river that asks: islands with two arms, piers, and crates that fly.
   0.21.0 is something to do beside rowing: four places on the boat, both oars for whoever stays, and six kits that change a rule.
   0.22.0 is a season: a map from the harbour to the sea, twelve different evenings, three seals for each, and four big ones.
   0.23.0 is a harbour that grows with every client, seven rules of high water and a pair of guests a day.
   0.24.0 is a first evening that holds: a soft start, a map that never closes, and big ones for one, two or four.
   0.25.0 is a reason for evening three: the open river, which never ends, never repeats itself and only rises.
   0.26.0 is faces and proof: photographs worth keeping, an album to take home, and a crossroads the crew argues about.
   0.27.0 is somebody you have never met: fourteen visitors for the long evenings, an album without repeats, and a hand on the friend beside you.

## Where the work stopped (hand-over)

After 0.27.0 this game pauses until another one of ours has its candidate for 1.0. An independent audit of the whole game comes after the pause. What is
open, by what it is worth to a player:

1. **An evening with real people** has never happened. Every number in this file comes from bots: whether anybody laughs, reads the letter, uses the bench for
   the hat, hears the voice over Steam or finds the kits is not known.
2. **A pair waits longer than a crew of four** (see the table below). The hat from the bench is the only repair so far; most of what happens
   on a river still comes from more hands than two.
3. **The regatta** is decided by one to four seconds. Nobody but bots has ever rowed it for half of the tries.
4. **The parked shop window** (trailer, pictures of the store, demo page) lies on the local branch `next/window`, commit 3529e33, in the clone
   `E:\godot-work\whos-rowing\second`. It is not on GitHub. It is made only once, when the game is finished.
5. **After 33 hours nothing on the open river is new**: 37 pairs and 14 visitors are the whole list.
6. Small: in one of six voyages of a pair the very first stroke of the guest, pressed in the moment of the cast off, showed after 0.9 seconds. All other
   strokes of all voyages showed within two frames. Not found.

## Done in the round of the visitors (0.27.0)

Protocol 23 (it was 22): the visitors are a new trouble, the plan of a mix has room for them, and hats can be taken from the bench, so everybody needs the new
build. Old saves load.

**Visitors** ([open-river.md](open-river.md)): when five stretches brought nothing new, somebody floats by whom nobody has met. By paper (200 crews, 84
hours) the longest wait for something new in the first ten hours is 22 minutes instead of 83, and none is over 25.
**The album** takes every kind of moment once, and twice only where fewer than six kinds happened, with a second line of its own; no "Again". A picture without a
readable face stays out: from behind, upside down, behind the own arms or the stones of a bridge. Five voyages were looked at in English and Slovak.
**The regatta**, 12 voyages each with bots that know the boat (`tools/stage_probe.gd`). The tub won by one to five seconds, the other half was lost by
crates on the two legs. It rows a little slower now (0.72 instead of 0.75, 0.86 instead of 0.9, 0.9 instead of 1 for two, three and four), and seven tenths of the usual crates are enough:

| Rowers | won before | won now | lost now by |
|---|---|---|---|
| 2 | 5 of 12 | 6 of 12 | the tub 3, crates 2, sunk 1 |
| 3 | 6 of 12 | 6 of 12 | the tub 3, crates 3 |
| 4 | 4 of 12 | 8 of 12 | crates 2, the tub 2 |

**The ten resources at the end** of every network voyage were a circle: a lambda of `HelmChange` hung on a signal of the session, held the `HelmChange`, and that
held the session. So the session of every voyage stayed until the game was closed. Methods instead of lambdas; a test watches it.
**Two players**, six whole voyages at 120 ms, 20 ms jitter and 2 percent loss: all six won, 83 minutes of water, nothing left at the end, and
in one of them a first stroke that showed late (see above), so that run counts as failed. What a pair misses, by twelve voyages each without the network
(`tools/crew_probe.gd`), in ten minutes:

| | 2 rowers | 4 rowers |
|---|---|---|
| a hand on a friend | 0 | 1.8 |
| somebody hits a bridge | 0.3 | 2.2 |
| somebody falls in | 4.5 | 11.4 |
| strokes in time | 67 | 218 |
| longer than 15 seconds without anything | 22 % of the time | 16 % |

The first row was the largest hole: whoever teased a friend had to leave the oar, and that is half of the boat. **Grab at the oar now takes the hat of whoever
sits on the same bench**, or the own one back, and no oar stops ([whose-fault.md](whose-fault.md)). In the six voyages that is 4.9 times in ten minutes. The
waits did not get shorter by it (20 % of the time).
**Speed against 0.26.0** (median, p95, worst frame in ms; 1920x1080, uncapped, interleaved, on a busy machine): High 5.57, 7.6, 13 against 5.54, 7.7, 15;
Low 3.86, 6.2, 10 against 3.78, 5.5, 9; Compatibility 5.79, 8.3, 13 against 6.30, 8.5, 13. The first single rounds of Low (5.94 against 4.70) and of
Compatibility (one frame of 81) did not come again.

## Next: content first

An independent audit of 0.16.0 found that the game has about one evening of new things: the river never acted, and beside rowing nearly everything is
optional. Five passes follow, in this order: trouble on the river (events that need hands), stations and kits, forks and piers, whose fault was it, a season. Whose fault
was it came first (0.18.0), trouble on the river second (0.19.0), forks and piers third (0.20.0), stations and kits fourth (0.21.0), the season fifth: its map in
0.22.0, the harbour, seven rules of high water and the daily pair in 0.23.0.

## Done in the round of faces and proof (0.26.0)

Protocol 22 (it was 21): the crossroads is a phase of its own and everybody points, so everybody needs the new build. Old saves load.

**The crossroads** has a page of its own after the yard: two signposts with a picture of the river and its big one, one risk, one reward. Every player
points, most arms win, the wearer of the bucket breaks a tie, and without a bucket the duck does and likes trouble ([open-river.md](open-river.md)).
A prize says which part of which kit it is and what it does. No river and no pair of guests twice in a row.

**No text leaves its card**: every walk looks at every label and fails (`tools/label_check.gd`), and a test hangs all risks, prizes and pairs on the
signposts and all captions into the album, in English and Slovak.

**Photographs** are 960 by 720 with smooth edges, a face is at least a third of the height, and they hang large on the screen when it happens. The hands that
looked dotted were the old 512 by 384 without smoothing. No caption says who did it.
**The album** lies on top of the numbers at the end of a voyage: six pictures, one press saves the page into the own folder of pictures, nothing is sent
([whose-fault.md](whose-fault.md)). A goose that bites six times took all the frames at first; another one of the same is worth a third now.

| Voyage of four with bots (`tools/album_film.gd`, High, 1920x1080, real speed) | pictures | face over a third | slowest frame with a picture |
|---|---|---|---|
| Stage 4, the post is late | 20 | 20 | 9 ms, and one of 153 ms that was this tool writing a file |
| The same after the last change, saved with the button of a pad | 16 | 16 | 13 ms |
| Stage 10, hush | 14 | 14 | 7 ms |
| Stage 8, the night shift (1280x800) | 6 | 6 | 9 ms |

**What the label check found** in the crew screen: with two buttons in the row the captain could not read the longer names, and nothing at all of the name of
somebody who had lost the line. The oar and the line stand below the name now, and a long name is written smaller until it fits.
**The holder of the 200 resources at the end** was one word: `RegattaActor.race_flag` inside of `RegattaActor`, a class that extends another actor. By its bare
name nothing is left.
**A won stretch over the network**: four machines at 120 ms, 20 ms jitter and 2 percent loss brought enough crates home on three rivers out of three (6, 6 and 12 of 6), pointed at
the way on and sailed. All runs before were lost by the tool: its guests thought they still held a parcel and put it down and up for ever.
**All six rivers at 120 ms**: 1, 2, 4 and 5 were rowed to the end by four machines at real speed and won, no frame over 250 ms; 0 and 3 were in 0.25.0.
**Speed against 0.25.0** (median, p95, worst frame in ms; 1920x1080, uncapped, interleaved, on a busy machine): High 3.78, 5.2, 11 against 3.83, 5.3, 45;
Low 2.97, 4.2, 8 against 3.28, 5.0, 10; Compatibility 4.63, 6.5, 11 against 4.62, 6.5, 14.
**The price of the crossroads**: because no river comes twice in a row, the last of the 37 pairs is met after 12.6 hours instead of 8.5, and one wait in the
first ten hours is 83 minutes long (the others stay under 30). Six voyages with good bots end after 4 to 6 stretches.

## Done in the round of the third evening (0.25.0)

Protocol 21 (it was 20): the plan of the captain, the offer in the yard and the stretch of a river are new, so everybody needs the new build. Old saves load.

**The open river** ([open-river.md](open-river.md)) is a voyage without an end: rivers, client rules, big ones and guests mixed anew, two ways
at every crossroads, high water as its ladder, two lifebuoys, and a river of the week that is the same for every crew.
**Two new big ones** live only there: the river customs, before whom nobody may move, and old Gustav, who is tired only by the oars of the side he pulls to.

Ten voyages with four bots that know every place of the boat (`tools/open_probe.gd`), stopped at the tenth stretch at the latest:

| | first try | now |
|---|---|---|
| Lifebuoys | 3 | 2 |
| Crates that have to arrive | half, from stretch 5 on 5 percent more | half, from 3 on 8 percent more |
| High water from | stretch 3 | stretch 2 |
| Stands at stretch 6 | 6 of 6 | 8 of 10 |
| Has stretch 6 behind it | 5 of 6 | 4 of 10 |
| Has stretch 10 behind it | 2 of 6 | 0 of 10 |

17 of 20 lifebuoys went for too few crates, two for the cake and one for the regatta. Somebody alone has 5 to 8
stretches behind them when it is over, two people 3 to 6 (five voyages each).

**Something new.** There are 37 pairs of a rule and a big one. Handed out as fast as possible they were gone after five hours, so they wait at every third crossroads
now. On paper (`open_probe.gd -- paper 60`: 60 voyages, 25 hours of
rowing) nobody waits longer than 26 minutes for a new one until the last is met after 8.5 hours, and no voyage has two stretches in a row that one of the ten before it had.

**The highest step of high water** asks for three quarters of the crates now, no longer for half: four good bots won it on 1 of 12 voyages (in the evening of the critic it was won at the first try).

**Gustav first swam behind the boat**, where the camera is, and nobody ever saw him. Now he takes the rope at the bow and drags in front of everybody.

## Done in the round of the first evening (0.24.0)

Protocol 20 (it was 19): no packet changed, but the first stages, the regatta, the bell and the lunch play by other numbers, so 0.23.0 and 0.24.0 do
not row together, everybody needs the new build. Old saves load.

A critic had the season rowed by crews that know nothing: four of them won the first stage in 5 of 12 evenings and the second in 1 of 12, and a lost stage kept
the map shut. Alone the season ended at the sixth stage, and the regatta was won by nobody.

**A soft start.** The first three stages teach one thing each and count no crates. White water takes two of them at most, one or two guests come instead of four.
**A map that never closes**: a lost stage opens the next one, only its seal is missing. **Numbers by crew** for the four big ones, and alone the last
three crates are tied down ([season.md](season.md)).

**The regatta** was broken: the tub rowed 1.26 m/s over the water, held a lead of ten meters into the last stretch, and threw its hook at a boat *behind* it, so
the only way past was a ram. Now the hook flies at a boat that overtakes.

Won, of evenings with crews of bots (`tools/stage_probe.gd`):

| Crew that has read nothing | alone | two | four | before (1, 2, 4) |
|---|---|---|---|---|
| Parcels, stage 1 | 12 of 12 | 12 of 12 | 12 of 12 | 7, 4, 5 of 12 |
| Grandma, stage 2 | 12 of 12 | 11 of 12 | 10 of 12 | 6, 3, 1 of 12 |

**Alone**, with pilots that know every place of the boat: every stage can be won. Parcels, grandma, the wedding, the post, the king, the night nurse and the pairs 3 of
3, the vet, the regatta and the night shift 6 of 6, the bell and the lunch 5 of 6 (before: the regatta and the bell 0 of 3). The regatta is still the hardest evening for a crew:
two won it 1 of 6 times and four 2 of 6, and most of the others lost it by crates, not by the tub.

**The voice** is asked about once, on the welcome screen or in the first lobby, in plain words, with a bar that moves and a tone to hear the others by. It
stays off until somebody says yes. **The picture never moves by itself**: the shake, its slider and its setting are gone from the code. "Too fast", the hasty
award and the name of the culprit under the court's photographs are gone as well.

**Pictures**: the night was black over 45 percent of the picture (all channels under 30 of 255), now under 0.1 percent; the fire on the cake burns orange in the fog; no island and no signpost stand before the table of Auntie.

**The start.** 7.6 seconds were measured from the source with a tool that loads all other tools. The exported 0.23.0 draws its menu after 1.85 s and
the living river behind it after 4.0 s (`-- --boot-clock`, twice). Nothing was changed.

**What is left at the end.** A game stopped with `--headless --quit-after` names about 200 resources that are still in use. It has done so since the commit that brought the
big ones to the screen (`b120569`; the one before it names none), most of them are scripts, and taking any one of the four actors out does not free them. The number is
the same after 600 and after 6000 frames (203 to 206), so nothing piles up while playing. Which script holds which was not found.

## Done in the second half of the season (0.23.0)

Protocol 19 (it was 18): no packet changed, but a river with the pairs and the night of a voyage looks different, so 0.22.0 and 0.23.0 do not row
together. Old saves load (version 9) and keep all kits, all errands and high water. Design: [season.md](season.md).

**The harbour**: whoever is served has a stall behind the first dock, a house on the map, and opens one thing. Twelve clients, twelve things. Troubles are
not locked, they come with the rivers. **High water** is seven rules, no longer numbers. **The daily river** has a pair of guests and two kits, named before the crew casts off.

**Measures** (`tools/evening_probe.gd`, four pilots, 3 minutes around every voyage): in the first two hours there is a new client, stage or gift every 7 to 11
minutes, or 20 to 30 when a stage is lost; all twelve are served after two hours. In the third hour something new comes every 14 to 23 minutes, because a long voyage takes
that long. The seven steps of high water last until hour 4.6. After that only seals are left. Pilots never go for a folly: with them it is quiet from then on (up to 151
minutes). If a crew gets a seal it wants at the second try, which is a guess, there is one every 25 minutes until hour 9, and the tenth hour is empty.

**Weak points**

1. Nothing is left after about nine hours but the daily river, scores and the logbook.
2. Pilots won every step of the high water at the first try. It is new each time, not hard each time.

## Done in the first half of the season (0.22.0)

Protocol 18 (it was 17): the plan and the voyage name a stage, and there are four more kinds of trouble. 0.21.0 and 0.22.0 do not row together, everybody
needs the new build. Old saves load: every river, boat and kit stays open, and so are the stages of rivers that were won. Design: [season.md](season.md).

**The map** stands above the choices of a voyage and in the lobby: twelve stages of two legs, each with a client, a rule, a wish and a folly. The long voyages
and the daily river are one step away in the same place. **Three seals**: arrive with half of the crates, the wish, the folly. Less than half loses the stage.
**Four big ones** end the chapters: the troll wedding, the Haddock regatta, the ice bell and Auntie's lunch. The pump and the pole each have a job there that nothing else does.
**After every voyage** the panel names what is in reach tonight and what the season is about.

**Measures** (`tools/stage_probe.gd`, crews of four pilots): Auntie's lunch, the last stage, is won 7 of 10 times, the regatta 4 of 8 and the king's
ice 5 of 8, wedding and bell 5 of 5, the others 2 of 2. A stage takes 5 to 6 minutes of rowing. One pilot with ducks (two tries each) arrives with the parcels of
Grandma, the wedding, the post, the king, the night nurse and the pairs, and stays one crate short of half on the others. Four players with 120 ms delay won rivers
1, 2, 3, 5 and 6; on the fourth they sank on the last leg once, as pilots with that delay do in four of ten voyages since 0.19.0.
A frame costs what it did in 0.21.0 (High 3.9 against 3.8 ms, Low 3.6 against 4.0, Compatibility 6.9 against 6.9).

**Weak points**

1. (Done in 0.24.0) A pilot alone loses too many crates for the half rule on the cold and the wild stages. A person with ducks has not been watched there.
2. Pilots never try a folly on purpose, so how often a crew gets that seal is not known.
3. The night is dark on purpose. Whether people find the lantern without being told more than once is not known.

## Done in the round of stations and kits (0.21.0)

Protocol 17 (it was 16): snapshots carry what the hands do and what the kits remember, the plan carries the kits. 0.20.0 and 0.21.0 do not row together,
everybody needs the new build. Old saves load: the parts of an old voyage become the steps of two kits, the rest is paid back. Design and rules:
[stations.md](stations.md).

**Four places with one button**: hold the row button at the bow and you have the pole, behind the cargo the pump, at the stern the tiller, beside the crates
your arms around them. Tools are big and bright, and move only while somebody uses them. **Both oars**: whoever sits beside an empty bench rows with two at 70 percent,
so two carry the boat while two work. Boats leak through what is broken, and wild water comes over the rail. Each place is taught once, with one line, when the river asks for it.

**Six kits, two on a voyage**, three steps each, instead of eighteen parts. The third step changes a rule. The parts that only changed a number come along with a step.

**The tiller at 150 ms**: a guest sees the boat answer the own hand at once (`TillerLead`), and the captain's pictures take over as they arrive.

**In the arms of the islands** the places are what the river asks for: whoever lights the cave also has the pole, white water wants the stern and
arms around the crates, the creek somebody at the rail, the village a thrower. The second step of the circus is jugglers: a throw finds whoever can catch it.

**The three findings of 0.20.0**: the cave has walls of layered rock with wet stone and crystals (`CaveShell`), the gate of the mill thins out before the
crew (`Veil`), and the prices moved once: the first
crate in a cave is a cheap one, and whoever has hands in the middle fears white water and the brothers less. Of four who row for coins, on six rivers with four
voyages each: white water taken 24 of 47 (51 percent), village 19 of 33 (58), old mill 14 of 29 (48), cave 10 of 29 (34), creek 21 of 38 (55).

Changed against the audit: the captain packs the kits and the crew sees them in the plan (a vote before every voyage is one more screen to wait at), and a new crew
is not asked at all before it has brought home a crate.

Not known: whether four people really get up as often as the bots, and whether they find the places without being told.

## Done in the round of forks and piers (0.20.0)

Protocol 16 (it was 15): marks on crates, thrown crates and arms that go back. 0.19.0 and 0.20.0 do not row together, everybody needs the new build. Old
saves load. Design and rules: [forks.md](forks.md).

**Islands with two arms** on every leg but the first, two on Thunder Falls: white water, a village, an old mill, a cave, a smugglers' creek. A signpost
says what is where, a call or the lean of the boat decides, and a crew that does not agree meets the post.

**Piers and throwing.** Hold the row button with a crate in the hands and let go. Clients catch what has their mark and throw the next parcel back; friends
catch, or wear it. Gravel Gorge is the river of piers.

**Corkscrew Run** has a spring morning with cherry trees, so no two rivers look alike. The plain stretches of all rivers are drawn from the seed.

**From the list of 0.19.0**: whoever was paid with a crate tells the others, so the river is quiet for 24 s, and the price of a lost crate stands over the
water. In fog the characters carry a lantern. On Low they throw no shadow and move every second frame while they are far away.

**Measures** (`tools/fork_probe.gd`, `tools/trouble_probe.gd`, crews of pilots). Of four who row for coins, on five rivers with two voyages each: old mill
taken 4 of 10, village 7 of 15, smugglers' creek 9 of 14, all inside the wanted 35 to 65 percent; white water 6 of 19 (32 percent) and the cave 9 of 12
(75 percent) are outside, and the numbers are small. Throws at a pier: 9 of 12 caught on Gravel Gorge. Two voyages on one river share 12 to 28 percent of
their stretches on average; single legs share more, 78 percent at worst on Mellow Creek. The longest stretch without a decision is 35 s with four and 33 s alone (it was 47 s). Paying with crates on Gravel Gorge loses as many as
ignoring everybody, 40 against 41 percent (it was 61 against 52).

**Weak points, for later passes**

1. (Done in 0.21.0) The cave is too good a deal and white water too bad a one for a crew that counts coins.
2. Piers live on Gravel Gorge and in villages. On the other rivers a crew throws about once or twice a voyage.
3. Pilots choose by arithmetic. Whether five seconds are enough for four people who shout has not been tried with people.
4. (Done in 0.21.0) The open gate of the mill hides the crew for a moment while the camera passes under it.

## Done in the round of trouble on the river (0.19.0)

Protocol 15 (it was 14): snapshots carry who makes trouble. 0.18.0 and 0.19.0 do not row together, everybody needs the new build. Old saves load. Design and
rules: [trouble.md](trouble.md).

**Six characters** act on the boat: Nibble & Sons, Lady Gertrude, Bartholomew, the Haddock brothers, their net and Auntie. Each can be bought off with a crate by
one person, or beaten for nothing by two who do two things at once. They remember how it went, in the next voyage as well.

**One record for all.** A new character is a row in a table, one rule file and one view; the packets stay the same.

**What bots measured** (`tools/trouble_probe.gd`, four players, two or three voyages of a river each, so read them as sizes):

| Crates lost | they answer well | always with a crate | never |
| --- | --- | --- | --- |
| Mellow | 0 to 8 % | | 39 % |
| Gravel | 13 % | 61 % | 52 % |
| Thunder | 42 % (34 % with nobody on the river) | | 70 % |
| Icebell | 8 % | | 33 % |
| Corkscrew | 15 to 20 % | | 54 to 56 % |

In ten voyages of each river no two of the 40 legs have the same row of characters, and there are 12 different pairs on Mellow, 16 to 23 elsewhere. The longest
stretch without a decision is 23 to 43 s with four, 47 s alone. Somebody leaves the oar 1.5 to 5.5 times a leg. A snapshot has 152 bytes in the
middle (146 before), 204 at most (193 before).

**Weak**: paying with a crate every time costs as much as doing nothing, so it is for emergencies only. Ignoring everybody on Icebell costs less than the
35 % that were asked for. The troll and the goose take most, the net the least.

**Found on the way**: nobody left the stage when they were done, so a second troll sang on the stone of the first one far behind the boat, and only his notes were
seen. A body made in the middle of the river cost a frame of 32 to 47 ms; it is made at the dock now.

**For the finish pass**: on Low a character near the boat costs 0.26 to 0.41 ms a frame ([testing.md](testing.md)). Look at the draw calls and shadows of
the characters, and at poses of those who still wait far away. The troubles are hard to see in fog, and small on the river camera.

Not known: whether four people shout and laugh. Nobody has listened to the new sounds.

## Done in the round of whose fault it was (0.18.0)

Protocol 14 (it was 13): letters, stolen hats and the court. 0.17.0 and 0.18.0 do not row together, everybody needs the new build. Old saves load. Design and
rules: [whose-fault.md](whose-fault.md).

**A secret errand** for one or two players on nearly every leg from the second on, 21 of them, told only to their holder, also in the packets. **Hands on friends**: a hat
taken, a crate put on a head, a flight to the bench, a horn in the ear, at most three a leg for each. **The river court** between the arrival and the pay slip:
photographs of the leg, everybody points, the bucket falls, the letters are opened. A leg is about 14 s longer with it. The captain can switch it off.

**Jokes one can see.** From the river camera a prank was as big as a thumb nail. Now the props are too big on purpose, a word stands beside the boat, both rowers have
a voice, and the photograph hangs in the corner for two and a half seconds. The camera stands still. **Photographs** without a face or without the
thing itself are not taken. **Dark and wet faces** no longer turn black in the marsh and in the evening, in pictures and in the game.

**A tune for each river**, and a sleepy version of it for the dock and the yard (`music.md`).

**Found on the way**: the pennant with waves had no colors and stopped the drawing of the boat of whoever had earned it.

Not known: whether four people laugh about it, and whether they read their letter without being told how. Nobody has listened to the new sounds and tunes.

## Done in the round of the whole crew (0.17.0)

Protocol 13 (it was 12): snapshots carry what the crew has to do together, and everybody keeps the own seat when the captain changes. 0.16.0 and 0.17.0 do
not row together, everybody needs the new build. Old saves load.

**The crew rows on while the helm changes hands.** The captain's game is still found dead only after about 5 s (a frozen one may wake up), but nobody sees it: every
guest steps the last picture on by itself (`Caretaker`), with ducks at the oars of the others, until the new captain's pictures arrive. The heir stays in the same
scene and world. Measured over a simulated line (120 ms, 20 ms jitter, 2 percent loss) with 2, 3 and 4 players: a new captain has the helm 4.2 to 5.5 s after the old one is gone without a word (dock, river, yard), 0.3 to 1.0 s after leaving through the menu or closing the window. Until then everybody rows on; pictures of both guests every half second show the boat moving in every one. The exact test with two real Steam accounts, which
nobody here could do, is written down in `steam-two-accounts.md`.

**The first minute.** Four bots that behave like beginners (late, wrong side, two at once: `tools/beginner_pilot.gd`) had 80 s without anything after the dock. Now a jam
shuts the river half a minute after it, and only strokes at the same moment open it: the first lesson is a wall and not a sentence. A second thing that
waits for every hand is the edge in Thunder Falls, where all have to leave the oar. Three more that were built (a sleeper to drift past, a leap, a
sling) were taken out again: they needed no hands. Whether four people laugh about it is not known.

**The night of Corkscrew Run** is lighter in the water, and whirlpools glow, so they are seen in time. **Small windows**: under 1200x675 the interface grows by
itself, no text is under 15.5 pixels at 1024x600 (measured on 95 screens).

**More hands and eyes**: the doors of Icebell Inlet have two lamps, the upper one says shut and the lower one open, so color is not needed; every action takes a key or
mouse button and any pad button; "hold the key to keep rowing" for hands that cannot tap for an evening.

**The own stroke**, measured against everything else at the same moment (0.7 to 5 kHz, 90 ms, median / worst tenth): loudest minute of Thunder Falls with four
-13.1 / -20.0 dB before, -1.6 / -7.2 now; quietest minute alone in Murmur Marsh -11.0 / -13.4 before, +1.0 / -3.5 now. Between 1.2 and 2.5 kHz it is 5 dB
above the rest. The aim was 0 / -6, so in the loudest rapids one stroke in ten may still get lost. Nobody has listened to it.

**Found by the audit**: a spare oar was sold to four players who have no seat for it (blocked now, one for three); the yard recommends the parts that give
somebody a job first; the pump takes half of a leak and no longer four times of it; "only living cargo" draws all ten kinds; `tide_probe` runs every step
(`third-evening.md`). Untrue claims in gdd.md, architecture.md, third-evening.md and here were corrected.

**Frame times**, 0.16.0 and 0.17.0 by turns, uncapped at 1920x1080 on a PC that also worked for others (RTX 3070 Ti, Ryzen 3700X limited to half of its threads); mean /
p95 / worst frame in ms, median of the runs:

   | Picture | 0.16.0 | 0.17.0 |
   | --- | --- | --- |
   | High, Icebell Inlet, 6 runs each | 3.48 / 4.14 / 6.55 | 3.55 / 4.35 / 6.78 |
   | Low, three rivers, 3 runs each | 2.16 / 3.07 / 4.98 | 2.17 / 3.13 / 4.46 |
   | Compatibility, two rivers, 2 runs each | 3.50 / 4.69 / 12.25 | 3.47 / 4.42 / 6.22 |

High on the other five rivers is within 1.5 percent. Its first round of three runs per river was useless, because somebody else used the graphics card. The bench found
that the second door lamp cost 0.1 ms by writing its material every frame; it is written only when the light changes now.

## Done in the round of the third evening (0.16.0)

Protocol 12 (it was 11): new messages, new rules at the dock, on the ice and for the washtub. 0.15.0 and 0.16.0 do not row together, everybody
needs the new build. Old saves load.

**The captain leaves or its game dies, and the crew rows on** (how it works: `architecture.md`, "When the captain is gone"). Real processes over a line of
120 ms, 20 ms jitter and 2 percent loss; the captain kills its own process. Seconds until the last guest sees the boat move again, first captain / the
second one afterwards; in between the first one starts the game again and gets back in as a guest:

   | The captain | 2 players | 3 players | 4 players |
   | --- | --- | --- | --- |
   | dies on the river | 5.6 / 5.5 | 5.6 / 5.5 | 5.6 / 5.5 |
   | dies at the dock | 5.6 / 5.5 | 5.6 / 5.4 | 5.5 / 5.5 |
   | dies in the boatyard | 5.0 / 5.2 | 5.0 / 5.2 | 5.0 / 5.2 |
   | dies while somebody comes aboard | 5.6 / 5.4 | 5.6 / 5.5 | 5.6 / 5.5 |
   | leaves through the menu | 1.1 / 5.5 | 1.1 / 5.5 | 1.2 / 5.5 |
   | closes the window | 1.1 / 5.5 | 1.1 / 5.5 | 1.1 / 5.5 |

Found on the way: somebody who came aboard in the very moment of the crash waited 20 s, because it had never heard the old captain's heart. Now an open
door of the same crew is enough. And a captain who closed the window crashed on the way out in four of seven runs, because its heartbeat was still beating
while the engine took the scripts apart: the session now ends first and says goodbye, so the crew rows on after a second. A guest who hoisted at the dock saw the
own stroke only after a round trip; it is predicted there too now.

**A wake that tells the speed.** The new water of 0.15.0 had lost it: a wave made of single pieces was carried away by the current, and its strength was set for
4.6 m/s through the water while a good crew makes 2. Now it is one ribbon (`WakeRibbon`) of up to 25 m: two waves that open like a V, foam on their
crests and a churned trail. Judged in films by day, night, on ice, in fast water and on Low. The current no longer draws threads: flecks and slicks ride on it
exactly as fast as the water and bend with the waves.

**The dock.** Whoever sits works the crane: two strokes hoist a crate. With half of the crew seated the rest has 20 s (it was 75), on the pay slip 5 s after the
first press and in the yard 15 s after half of the crew (it was as long as the slowest took). Bots, seconds at the dock per leg:

   | Crew | 0.15.0 | 0.16.0 |
   | --- | --- | --- |
   | four, all carry | 5.9 | 5.9 to 6.0 |
   | four, two of them hoist | | 5.9 to 6.4 |
   | four, all hoist | | 5.4 |
   | two | not measured | 6.8 to 9.3 |
   | one | not measured | 6.3 to 9.5 |
   | longest wait for somebody who dawdles | 75 | 20 after half of the crew sits |

**Icebell Inlet.** The gap of 2.26 m was no network matter: a door of ice that shut on the boat was pushed out by every part of the hull at once, 4.6 m
in 8 ticks (up to 27 m/s). All pushes of a tick together now move it with 3.5 m/s at most.

   Four players at real speed, 120 ms, 20 ms jitter, 2 percent loss, whole rivers. Worst distance between the boat of the captain and the one a guest sees, limit 2.40 m:

   | River | 0.15.0 | 0.16.0 |
   | --- | --- | --- |
   | Mellow Creek | 1.63 | 1.01 |
   | Murmur Marsh | 0.94 | 0.95 |
   | Gravel Gorge | 0.94 | 1.02 |
   | Thunder Falls | 1.33 | 1.51 |
   | Icebell Inlet | 2.26 | 1.00 |
   | Corkscrew Run | 0.98 | 1.18 |

**The third evening**: seven steps of high water, chosen among five ideas in `third-evening.md`. Four bots win every measured step on all six rivers, with 148 of 192 crates
on step 1 and 106 on step 7 (one voyage per river; step 2 was left out by mistake). Steps 1, 4 and 6 changed nothing for them.

**A plucked string without a click.** Pluck and banjo began with a burst of noise within one sample. As in Plumbline they are now plucked from their own overtones,
rise in 5 ms (mallets 3, drums 2.5), and two tests watch the biggest single step. `MusicCache.VERSION` is 2: every machine renders the music once more.

   | Biggest step between two samples | 0.15.0 | 0.16.0 |
   | --- | --- | --- |
   | banjo, against its own peak | 1.79 | 0.31 |
   | pluck, against its own peak | 0.94 | 0.31 |
   | `mooring` (menu), full mix | 0.134 | 0.035 |
   | `crooked` (voyage), full mix | 0.269 | 0.083 |
   | `falls`, full mix | 0.259 | 0.085 |
   | `won`, `lost` (no strings in them) | 0.107, 0.056 | the same |

What is left in `crooked` and `falls` is the bright overtone of the xylophone, a smooth wave. The loudness of every theme is within 0.2 dB of before (the renderer
sets it), the loudest half second of a loop is 20.6 dB below full scale and a normal effect 10 to 20 dB, so nothing had to be turned up or down. Nobody has
listened to it yet.

**Tests that depend on nobody.** `game_flow_test` alone failed since 0.14.0 because its first test counted ten frames while a thread still made the sounds of
the river. It waits for them now. Every suite was run alone in its own process, all green, this one seven times.

**The ten worst things** from the first launch to the last river, alone and as four:

   | # | What | |
   | --- | --- | --- |
   | 1 | The washtub, the first boat one earns, lost five of six crates alone although its text says they sit tight | fixed: alone 8 of 56 crates before and 31 now, as four 24 of 64 and 58 |
   | 2 | At night the shadows of the trees were black holes in the water | fixed |
   | 3 | Four oars, ducks and a crash were one noise | fixed (`SoundCrowd`): the same sound at once is one sound, a loud one is alone for a moment |
   | 4 | Lawns next to the water were one plain green | fixed: clumps, light tips, worn earth |
   | 5 | "The whole load" was lost by the crew's own helpers, who stopped at eight crates | fixed: with that contract they hoist all |
   | 6 | The barge alone brings home a third of its crates | open |
   | 7 | The racing shell sinks one voyage in three on the easiest river, also with four | open |
   | 8 | In a window of 1024x600 the small text has 14 pixels | open, the interface size in the settings helps |
   | 9 | A captain who comes back always sits on the other side of the boat | open, on purpose for now |
   | 10 | Whoever swam or carried something when the captain vanished sits at the oar afterwards | open |

**Bench** at 1920x1080 without a frame limit, old and new in turns, three rounds (Low four, Compatibility two), ms per frame. Other programs used
2 to 49 % of the processor and 3 to 47 % of the graphics card meanwhile, so differences under 0.2 ms mean little:

   | | 0.15.0 mean / p95 / worst | 0.16.0 mean / p95 / worst |
   | --- | --- | --- |
   | High, six rivers | 4.46 / 5.50 / 6.68 | 4.43 / 5.60 / 6.80 |
   | Low, three rivers | 2.45 / 3.56 / 5.59 | 2.44 / 3.48 / 5.11 |
   | Compatibility, two rivers | 3.48 / 4.67 / 8.22 | 3.44 / 4.26 / 7.09 |

On Low the new version was the slower one in 9 of 12 direct pairs, by 0.07 ms on average: the wake costs a little processor time.

## Done in the sixth round (0.15.0)

Protocol 11 (it was 10): a boat with one person follows other rules and the voyage state carries a copy on every leg. 0.14.0 and
0.15.0 do not row together, everybody needs the new build. Old saves load.

**The line.** Two failures of the last round were made to happen on purpose, and both were ENet:

1. *A guest that was back only after 12 s.* It stood still for 34 s, and in that time the pictures of the captain filled the 64 KB its
   socket holds. The notice that it had been dropped came last and was thrown away, so it waited out its own 12 s. Now a guest that
   wakes up asks at once. 18 pairs: 12,080 to 12,099 ms before, 86 to 135 ms now.
2. *Freezes that ran into each other.* After a freeze ENet takes the length of the freeze for the round trip and waits 8 to 20 s before it
   repeats a lost packet, so a guest got the news of the next leg 8 s late and its next freeze came on top. The news is now asked for
   again: 22 to 383 ms after a leg or a freeze in the last three runs, over a line that throws datagrams away on purpose (`tools/lossy_relay.gd`).
3. *Pictures thrown away.* After long frames, as when a river is built, ENet lets only a part of the loose packets through, down to none.
   A guest saw nothing of the first second of a leg. Switched off (`throttle_configure`): the first picture is on screen at tick 2.

Both are in `net_trouble` and in `net_stall_test`, whose four tests all fail on 0.14.0.

**The two timing tests** were honest, the game was not: a hit stop could end in the very frame it started in when that frame was long, and
"the same river from its start" met number 3 above (2 of 10 runs in a window). No limit was changed.

**Water.** The wake was three white strips laid on the river and a splash a white cut-out. Now everything that boat, oars and falling things
do is painted into the surface itself (`WaterMarks`, see `architecture.md`): bow waves, rings, whirls that turn behind an oar, milky water
with foam that tears into lace. A splash is a thin skin of water with torn fingers and many small drops. The same in High, Low and
Compatibility.

**Alone** (rules in `gdd.md`). Bots, four voyages per style, seconds on the water for four legs, 0.14.0 / 0.15.0:

| River | Normal | Together | Chaos | Mash | Most of the time crawling | Longest crawl |
| --- | --- | --- | --- | --- | --- | --- |
| Mellow Creek | 538 / 532 | 498 / 496 | 661 / 662 | 549 / 578 | 5.9 / 1.3 % | 10.6 / 5.8 s |
| Murmur Marsh | 698 / 695 | 643 / 650 | 891 / 831 | 758 / 767 | 11.6 / 1.9 % | 14.8 / 5.9 s |
| Gravel Gorge | 590 / 599 | 529 / 565 | 697 / 710 | 612 / 621 | 7.0 / 0.9 % | 16.0 / 5.3 s |
| Thunder Falls | 532 / 532 | 498 / 492 | 543 / 560 | 464 / 516 | 6.5 / 0.9 % | 14.5 / 3.6 s |
| Icebell Inlet | 549 / 473 | 495 / 428 | 640 / 581 | 583 / 538 | 15.6 / 1.7 % | 17.4 / 6.4 s |
| Corkscrew Run | 560 / 528 | 506 / 495 | 678 / 646 | 595 / 572 | 5.0 / 0.4 % | 16.9 / 3.2 s |

A crawl is less than 1.5 m/s down the river over five seconds. The gain is in the standing still, not in the total: only the ice is
clearly faster, and some rivers take a little longer because fewer boats sink on the way. With four players all 24 rows of
the same table are identical to 0.14.0.

**The guests' boat stays unpredicted**, with the measurement in `architecture.md`: before the captain's answer is there, the own stroke
has moved the boat by 1 cm.

**When the captain is gone** every guest has the voyage, now also on the first leg and for somebody who came late. "Take the helm" in the
menu hosts it at that leg with one press. A handover without the menu is designed under "Next", not built.

Bench, 0.14.0 / 0.15.0 by turns, uncapped at 1920x1080, 600 frames each, three rounds, the median of the rounds and then the mean of the
rivers, in ms. Godot was held on 8 of 16 threads at a low priority and other work ran beside it (CPU 9 to 76 percent, graphics card 0 to 60
percent), so a difference below half a millisecond says nothing.

| | Mean frame | p95 | Worst frame | Draw calls |
| --- | --- | --- | --- | --- |
| High, six rivers | 5.4 / 5.2 | 7.0 / 6.9 | 9.4 / 11.7 | 427 / 424 |
| Low, rivers 0, 3 and 5 | 4.6 / 4.0 | 6.2 / 5.9 | 8.8 / 8.6 | 359 / 357 |
| Compatibility, rivers 0, 3 and 4 | 5.7 / 5.6 | 6.9 / 7.4 | 15.0 / 10.8 | 520 / 515 |

The higher worst frame in High is Gravel Gorge alone (21 to 23 ms in two of three rounds). Four more rounds there did not show it again: mean 3.8 / 4.3,
p95 4.4 / 6.0, worst 7.6 / 10.3 at most. The wake was made stronger after this table; measured again on a quieter PC (High on rivers 0, 2 and 4 three times,
Low on 0 and 3 and Compatibility on 0 and 4 twice) the mean is 6.7 / 5.0, 2.6 / 2.5 and 4.7 / 4.6 ms: no slower in any of them.

Four players at real speed over a bad line (120 ms, 20 ms jitter, 2 percent loss), all six rivers with all four legs: won, all machines agree,
no frame of the captain over 250 ms. The boats were at worst 1.63, 0.94, 0.94, 1.33, 2.26 and 0.98 m apart of the 2.40 m allowed. The 2.26 m on
Icebell Inlet are one moment of a very fast boat with a normal delay, there is not much room left there.

Still open from the ten worst things of 0.14.0: the dock is a pause (8), lawns near the water are plain (9), many sounds at once (10).

## Done in the fifth look round (0.14.0)

Protocol stays 10, no save change, no change of rules or balance: 0.13.0, 0.13.1 and 0.14.0 row together.

1. **The waterfall** (`FallShow`, `BoatRide`, `FallCrew`, `FallFeedback`, see `architecture.md`). In 0.13.0 the camera was calm
   and so was the fall: a step of water, a splash. Filmed again on the last leg of Thunder Falls (`--film=3 --leg=3 --calm --fall=0`):
   the river goes quiet and the texts leave, the crew holds its breath and looks at you, the boat hangs over the edge and
   falls away from a camera that stays up, arms and ducklings in the air, into a ring of water. What is
   seen is higher than the rule (`River.FALL_DROP` is still 5 m), the last one twice as high.
2. **Nothing between camera and boat** (`Veil`): bridges, spectators, trees and rock open around the boat.
3. **One thing on every leg** (`LegWonders`, table in `gdd.md`), 24 of them; the leg carries its name. Three legs have a night, a dusk or an evening sky of their own.
4. **Compatibility**: snowy pines are dark green under white, no longer black.
5. **Speed**, see the table below. First leg of Thunder Falls from the project folder, old and new by turns on a busy PC: the river
   stands 2.2 to 2.6 s after the press instead of 2.4 to 2.9 s, with 19 to 40 frames over 25 ms on the way instead of 52 to 61,
   the longest 49 to 61 ms instead of 55 to 72.
   The living river behind the menu comes no earlier than before: both release builds by turns, about 2.4 s to the menu and 4.3 to
   4.4 s to the river on the busy PC. Loading the scripts of the game is what it waits for. Open.
6. **The own stroke**: oar, splash, ring and sound answer on the frame of the press. The boat is still not predicted.
7. **From an evening as a buyer**, next to PEAK, Overcooked 2 and Unrailed!, the ten worst things:

   | | What was wrong | Now |
   | --- | --- | --- |
   | 1 | A word at every stroke and every bump; Overcooked 2 speaks only when an order fails | In sync is said at the start and every fifth stroke, the same mishap every 6 s at most |
   | 2 | The line of keys lies over the picture for the whole evening | It leaves when it has been read and comes back when you stand still |
   | 3 | The legs look alike, always the same day; in PEAK everybody knows where they are by the biome | One thing per leg, a name, dusk and night |
   | 4 | The name of the leg under the lesson, names of the crew over each other | Each has its place |
   | 5 | The lip of the fall is a straight seam, stars are squares | Torn water, round stars |
   | 6 | The wake is two hard white ribbons | open |
   | 7 | Alone in the ice or on a bank the boat crawls; Unrailed! never lets you stand | open |
   | 8 | The dock is a pause in every leg | open |
   | 9 | Lawns near the water are plain | open |
   | 10 | In a bad moment many sounds play at once | open |

Bench, 0.13.1 / 0.14.0 by turns, uncapped at 1920x1080 with the picture on, 600 frames each, three rounds, the median of the rounds and then the mean
of the rivers, in ms. The PC was busy all the time (CPU mostly 65 to 100 percent, the graphics card between 3 and 100 percent, both
used by other work), so a difference below half a millisecond says nothing; the draw calls are exact.

| | Mean frame | p95 | Worst frame | Draw calls |
| --- | --- | --- | --- | --- |
| High, six rivers | 5.8 / 5.3 | 8.0 / 7.7 | 10.9 / 11.1 | 563 / 421 |
| Low, rivers 0, 3 and 5 | 4.7 / 4.7 | 6.4 / 6.2 | 9.0 / 8.7 | 477 / 356 |
| Compatibility, rivers 0, 3 and 4 | 7.6 / 7.4 | 9.6 / 9.2 | 38.5 / 15.9 | 542 / 509 |

Four players at real speed over a bad line (120 ms, 20 ms jitter, 2 percent loss), all six rivers with all four legs: won, and all
machines agree. The crew trouble run failed twice on the busy PC: once two planned freezes of a guest ran into each other (0.13.1
does the same), once a guest came back 12 s after a freeze of 34 s: the host had dropped it, it most likely never got that notice
and waited out its own 12 s of silence. The code of the line is the one of 0.13.1.

## Done for reliable play over the network (0.13.1)

Protocol stays 10, no save change, no change of rules, balance, rivers or look.

1. **Why guests dropped.** ENet gives a connection up after 5 s without an answer, the game's own watch after 7 s.
   Every stall of 8 s or more of the captain threw all three guests out, a guest's own stall threw that guest out. They
   did find back within seconds: with 0.13.0 all of them were in step again and saw the win, but the captain's log had 88
   engine errors about packets for peers that were gone. When ENet loses three peers in one poll, the news about the first was sent to the other two.
2. **Why they "never came back"** in the failed run on Corkscrew Run: the test did it. One frame of the captain in the
   boatyard took 9.2 s (seen in the tracks, but not in the report: frames behind a panel were not measured). The script
   of a guest waits 4 s for the news of a purchase and then *ended the process*. Rebuilt with a 9 s sleep in the yard
   of 0.13.0: the same three lines in the logs. The script no longer leaves, and frames behind panels are reported.
3. **Now**: a machine that stands still is *quiet*, not lost (see Seats, not connections in `architecture.md`). Nobody
   is lost in stalls of 6 to 10 s of anybody, also of all four in the frame in which a leg changes. After 12 s a guest
   looks for a new way in and has its seat in the frame in which the captain wakes up. The notice is above the panels.
4. **After a long frame** the boat of a guest is within the ordinary limit again after 300 ms. The same scene in the
   old and the new `SnapshotBuffer`, one frame of 0.77 s: 20 ticks behind and 2.2 s until it is within 8 ticks, now 10
   ticks and 0.05 s; one of 1.5 s: 2.3 s, now 0.2 s. The engine cuts the time of a long frame, the packets that waited
   looked like jitter, and the playback caught up with 30 % at most.
5. **Long frames of the captain.** 55 of 56 frames over 0.5 s on the river came at the same moment as long frames of at
   least two guests: the PC, not the game. But the game made it worse by doing much in one frame. Real frames around
   the change of a leg, headless: opening the boatyard 214 to 227 ms (a whole boat for each of 18 pictures), now 38
   to 66 ms and one picture per frame; the longest of all is now the pay slip, 72 to 86 ms. The start of a leg is 10
   to 20 frames of 30 to 54 ms in a row while the crew is built, as before: a starved PC stretches exactly
   those (2.8 s once, see below). All houses of a leg (46 ms) and dock, bridges and finish (36 ms) are now a piece per
   frame, with exactly the same meshes on all 24 legs. The save is not written again when nothing in it changed.
6. **It cannot come back unseen**: the second act of `tools\net_trouble.cmd`, also in CI (see `testing.md`).

Whole voyages of four at real speed, `NET_FULL=1`, 120 ms, 20 ms, 2 %, each river once, all of them at the first
try. The PC was busy with other games all the time (CPU 63 to 93 % on average, 100 % at times). Everybody saw
the win, nobody lost the line, nothing was sent to anybody gone:

| River | Boats apart at worst, of 2.40 m | Within 300 ms after a freeze | Longest frame of the captain |
| --- | --- | --- | --- |
| Mellow Creek | 1.31 m | none | under 250 ms |
| Murmur Marsh | 1.16 m | 0.68 m | 432 ms |
| Gravel Gorge | 1.04 m | 0.54 m | under 250 ms |
| Thunder Falls | 1.60 m | 1.68 m | 824 ms |
| Icebell Inlet | 1.45 m | 0.89 m | 2774 ms |
| Corkscrew Run | 0.96 m | 0.37 m | under 250 ms |

Corkscrew Run, where the crew once fell apart, five more times in a row, all passed: 0.96, 1.60, 1.26, 1.23 and
1.06 m, with frames of the captain of up to 1877 ms on the river.

Still weak: nobody has played over a real internet route or over Steam, whose own timeouts were not tested. The
boat itself is not predicted. When the captain's game ends, the crew is over: there is no host migration.

## Done in the fourth look round (0.13.0)

Protocol 10 (snapshot version 5), no save change. The rules of rowing did not change.

1. **Quiet water** (`Ducklings`, `BankActs`, `GullGuest`). `tools/pace_probe.gd` measured one player with a
   duck on Mellow Creek, first two legs, eight voyages of a careful rower; four people on all rivers:

   | | 0.12.1 | 0.13.0 |
   | --- | --- | --- |
   | Dock, alone | 14.1 s | 7.0 s |
   | Dock, four people | 7.4 s | 5.9 s |
   | Time in gaps of over 15 s with nothing to look at, alone | 52 % (longest 55 s) | 2 % (longest 19 s) |
   | Pinned to a bank, chaotic rower on all rivers, longest | 14.4 s | 2.9 s |
   | Pinned to a bank, button hammered, longest | 14.2 s | 3.8 s |

   What is left over 15 s is mostly fog and narrow gorges, where the crew has enough to do.
2. **Pushing off** (`BankPush`): the next stroke of a boat that leans on the land pushes it free. The first
   version set the boat straight again; the balance test noticed that a chaotic crew then no longer spun and a
   careless one lost nothing. So the boat comes off whirling, and a duckling leaves after a hard knock.
   The careless crew is now compared over ten voyages instead of four: over four, one lucky river weighed
   more than the crew (5 % between them over fourteen voyages, 7 % before).
3. **Near misses** were filmed for the first time (`--moments --close`): the crew leaned a little when the rock was
   already gone. Now they shrink while it slides by: belly in, thin and tall, off the bench with both hands in
   the air, then all the air goes out, then a cheer.
4. **Calm picture**, filmed at a fixed 30 frames a second on the last leg of Thunder Falls rowed badly
   (`tools/film.gd`), at 1080 lines. The bobbing with the waves was never the trouble; the pull-in at every knock and the
   whip at a fall were. Both are gone. The horizon away from falls:

   | | 0.12.1 | 0.13.0 |
   | --- | --- | --- |
   | Most in one frame | 49 px | 1.4 px |
   | Most in one second | 177 px | 13 px |
   | Turn at a fall | up to 149 degrees, 12.7 in one frame | up to 27 degrees and back, 0.8 in one frame |
   | Horizon at a fall, most in one frame | 181 px | 13 px |

   Not counted: the slow pan from the dock to the river in the first two seconds of a leg.

5. **Compatibility**: trees have a lit shade side and core, less burned green; leaves use alpha to coverage and the low
   level keeps two samples. The first version made trunks and cores half transparent on High; the before and after
   pictures showed it (every part of such a mesh has to set its alpha).
6. **Menu**: it no longer loads the whole game with it (see The start in `architecture.md`).
   Medians, 1920x1080, a busy PC: release build drawn and awake after 1.8 s instead of 2.8 s, from the project folder
   2.4 s instead of 4.9 s. The live river comes when it came before (3.5 s and 5.4 s).
7. **Whole voyages by bots**: `tools/voyage_tour.gd` alone on all six rivers and a host with three guests over the net
   (`NET_FULL=1`), with contracts and purchases in every yard.
   Mellow Creek, Thunder Falls and Corkscrew Run over the net passed. The first two tries at Thunder Falls did not: guests saw the boat
   2.5 to 3.1 m from where the host had it, 2.4 m are allowed. It was the PC, not the river: in those runs a frame
   took 124 to 643 ms, so `SnapshotBuffer` played 10 to 12 ticks behind (12 is its limit, 0.4 s, 3 m at
   full speed) to stay smooth. Snapshots arrived exactly. Repeated with 9 ms frames: 3.5 ticks, 1.75 m. The last leg
   with 40 busy processes beside it on purpose: 1.1 m became 2.1 m here and 1.1 m became 1.7 m in 0.12.1, whose
   buffer is the same. No limit was changed. A guest on a PC that stutters does see the boat late.
8. **From an evening as a buyer**, next to Overcooked 2, PlateUp! and Moving Out, the ten worst things:

   | | What was wrong | Now |
   | --- | --- | --- |
   | 1 | The picture lurches at every knock and whips round at a fall; none of the three does that | Calm, one soft swing at a fall |
   | 2 | Minutes of water with nothing in it, alone; in Moving Out something is always about to break | A scene, a duckling or a gull every 15 seconds or so |
   | 3 | A boat pressed to the bank ends the fun for up to 15 seconds and nobody knows why | One stroke pushes it off, with a line that says so |
   | 4 | The first rock of the first leg throws four of five crates away and the first pay is 97 coins | On the first leg one knock takes half of the load at most |
   | 5 | Loading alone is a minute of walking; PlateUp! gives such work to a machine | Ducks throw crates, crates fly from the edge, one press sits down |
   | 6 | The same award after every leg alone | One about the leg: duck parent, travels light, safe hands, scenic route |
   | 7 | "Not needed" is printed over the text of a part in the boatyard | Room for it |
   | 8 | No stars or medal for a leg; Overcooked 2 makes people row it again for the third star | open |
   | 9 | The legs of one river look much the same; levels in Overcooked 2 change the kitchen | open |
   | 10 | Many short orange words at once, all with the same weight | open |

Measured on the RTX 3070 Ti at 1920x1080 High, the last leg of each river with everything bought, old and new by
turns, three rounds. The PC was busy the whole time (other games beside it, CPU 60 to 100 %, GPU mostly 80 to
98 %), so single numbers jump; the average of the six rivers:

| 1920x1080 High | 0.12.1 | 0.13.0 |
| --- | --- | --- |
| Average frame, median of the rounds | 6.2 ms | 6.6 ms |
| p95 | 7.3 ms | 8.2 ms |
| Worst frame | 10.0 ms | 10.4 ms |
| GPU time, median of the rounds | 3.9 ms | 4.1 ms |
| GPU time, the quietest run of each river | 2.9 ms | 2.9 ms |
| Triangles, million | 0.74 | 0.73 |
| Draw calls | 499 | 560 |

At Low the same six legs, two rounds: average 3.5 and 3.8 ms, p95 4.8 and 4.9 ms, worst 7.3 and 10.0 ms (one 47 ms
frame in one run pulls it up), GPU 0.80 and 0.82 ms, 0.41 million triangles both.

## Done in the third look round (0.12.0)

Protocol 9 (see 1), no save change, no change of rules or balance: a bot rows the same course as in 0.11.0 to
the centimeter. Compared with 0.11.0 at the same moments on every river, at 1920x1080 and 1280x800.

1. **Is the boat of a guest drifting? No, but the playback could trail.** Seed 16 (120 ms, 20 ms, 2 %)
   with 14 burning threads beside it: at speed 4 the boat was 2.7 to 3.2 m off (2.40 m allowed), in real
   time with the same load and frames of 120 to 280 ms it stayed within 1.91 m. A frame of 70 ms is 8
   ticks at speed 4, and snapshots of the same tick were always equal, so the first failures were the busy
   PC. Seed 18 showed something else under load, 6.1 m: the snapshots were there and the guest showed a
   moment 19 ticks older than it should. A machine that loses time in long frames sees the host run
   faster than its own clock, and the average that places the playback followed too slowly.
   `SnapshotBuffer` now follows an early packet at once and plays off what has piled up. No limit was
   changed. Under the same load seed 18 is 2.9 m off at speed 4 now
   instead of 6.1 m; speed 4 on a busy PC still fails the check now and then, real time does not.
   **Twenty seeds in a row at 2 % loss in real time: 20 of 20, 1.35 m at worst**, with frames of up to
   425 ms on the way, because pictures were taken on the same PC.
   The run of 20 seeds found a real one on the way (seed 8): the second click of a guest on the pay slip
   arrived when the boatyard was open and counted as "done" there, so the yard closed before a guest had
   seen it. READY now says which panel it was for, that is protocol 9.
2. **Gorges** are broken rock instead of masonry: beds of uneven thickness, faults, gullies, worn soft
   layers, blocks that fell. The gorge of Mellow Creek is a grass valley with a few outcrops.
3. **Weak hardware**: "Automatic" takes low for everything that is not a card of its own, a Steam Deck gets
   low at full resolution. Things come in pieces that are culled, trees change to a light mesh, small
   round things lost corners nobody saw. Triangles on low per river, 1280x800, before and after:
   
   | River | Triangles, thousand | GPU time, ms |
   | --- | --- | --- |
   | Mellow Creek | 841 to 428 | 0.85 to 0.58 |
   | Murmur Marsh | 796 to 385 | 0.89 to 0.70 |
   | Gravel Gorge | 838 to 430 | 0.84 to 0.59 |
   | Thunder Falls | 823 to 414 | 0.86 to 0.63 |
   | Icebell Inlet | 660 to 386 | 0.74 to 0.56 |
   | Corkscrew Run | 690 to 387 | 0.75 to 0.56 |

   An estimate for a real integrated chip is still an estimate: nobody has run this on one.
4. **Compatibility** no longer burns out snow and foam (`calm()` in `look.gdshaderinc`).
5. **Start**: in the release build the first drawn picture is there after about 1.8 s (before: a flat colour until
   2.9 s), the menu takes input after 3.1 s, its river is alive after 3.5 s, on this PC at half load. Most of
   it is the engine itself. The buttons no longer wait for the river, the sounds are made on a thread. Started
   from the project folder the engine alone needs over 4 s: the menu is there after 5.1 to 5.3 s, its river
   after 5.7 to 5.9 s instead of 6.3 to 6.7 s. `-- --boot-clock` prints the steps in any build.
6. **Icon and first picture** of our own: captain and duck in one boat (`tools/icon_art.gd`), the menu river
   with the title while the engine starts. The logo of the engine is shown nowhere.
7. **Mishaps that are fun to watch.** From an evening as a buyer (solo from the first start, a crew of four
   clumsy bots, frame sequences of the last legs), the ten worst things:

   | | What was wrong | Now |
   | --- | --- | --- |
   | 1 | A hard knock and nobody leaves the bench | Everybody flies up, lets go of the oar and lands with a bump |
   | 2 | The best faces of the game are 40 pixels tall when it matters | The camera comes closer for a second and a half |
   | 3 | A lost crate is gone before anybody looks | It flies high and slowly, splashes where it lands, several are counted |
   | 4 | Up to four red lines at once, all the same size | One line per kind, a knock hides the "too fast" it caused |
   | 5 | A rock missed by a hand is not worth a word | Everybody leans away, stares, then grins (`NearMiss`) |
   | 6 | At a fall a third of the picture is grass | The camera hangs over the edge of the water |
   | 7 | Calm water between obstacles is long for one player with a duck | open |
   | 8 | A boat pressed to the bank turns for many seconds before it is free | open (rules) |
   | 9 | Loading takes a minute of the first five, alone | open (balance) |
   | 10 | The same award for the same mistake after every leg, alone | open |

Bench of the last leg, 600 frames without vsync, RTX 3070 Ti, high at 1920x1080, mean / p95 in ms. Other
work used the same graphics card, so each river was run until it had a quiet moment and the calmest run
counts. A disturbed run takes 6 to 8 ms in both versions.

| River | 0.11.0 | 0.12.0 |
| --- | --- | --- |
| Mellow Creek | 3.65 / 4.63 | 3.29 / 4.05 |
| Murmur Marsh | 3.87 / 4.50 | 3.58 / 4.08 |
| Gravel Gorge | 4.22 / 4.93 | 3.21 / 3.59 |
| Thunder Falls | no quiet run (3.62 / 3.97 before) | 3.23 / 4.14 |
| Icebell Inlet | no quiet run (3.85 / 4.29 before) | 3.20 / 3.94 |
| Corkscrew Run | 3.48 / 4.34 | 3.27 / 4.18 |

## Done in the crew, falls and gorges round (0.11.0)

Protocol 8, no save change, no change of rules or balance. Compared with 0.10.0 at the same moments at
1920x1080 and 1280x800.

1. **The end of a leg could get lost on the way to a guest.** Its picture was one loose packet with
   nothing after it. Seeded loss found it (dice 6 at 120 ms, 20 ms, 2 %: the log of guest 1 lists the
   very tick that ended the leg). The guest saw the boat stop short of the line without the cheer or the
   sinking until the panel came about 2.5 s later; the numbers were right. The end is sent reliably now
   (STILL, see `docs/architecture.md`). A leg rowed again after a loss also starts for a guest that lost
   everything loose. Fifteen seeds in a row passed at 2 %, three at 5 % with 40 ms jitter, three at 20 %.
   Seed 16 failed on another check: the boat on all three guests was 2.46 to 2.62 m from the host's for a
   moment, 2.40 m is allowed. The same PC was drawing pictures then; seed 16 passed twice when repeated.
   That it was the load is likely, not proven.
2. **Crew**: four builds with hair, beards and clothes, shoulders, elbows, hands on the oar and feet on
   the stretcher, a lean with weight in the stroke, blinking, looking and glaring at whoever got it
   wrong, faces for joy, effort, panic, anger, cold and sleep, steam, breath, drips, wet and frosted.
3. **Falls**: strands and lumps in the falling water, mist, foam with gaps of water in it, a crown of
   spray around the hull that never covers it. The camera no longer sits inside a boulder.
4. **Gorges**: layers of hard and soft rock, ledges, overhangs, tufts, bushes, gull nests, fallen
   stones, birds and shafts of light instead of a bare slope.
5. **Menus**: New voyage shows the boat with its paint and pennant on the chosen river, a logbook card
   has a medal.
6. **First use**: the first splash stopped the game for 122 ms on a machine without a shader cache. All
   of it is drawn once behind the curtain now, and no frame over 50 ms is left while rowing.

Bench of the last leg, 600 frames without vsync, RTX 3070 Ti, mean / p95 in ms. The PC was busy with other
work, so each river was run four times and the calmest run counts (the cost of a sim tick, the same
code in both, shows a disturbed run: about 120 us calm, 200 us disturbed, where the mean went up to 9 ms):

| River | 0.11.0 high, 1920x1080 |
| --- | --- |
| Mellow Creek | 3.58 / 4.02 |
| Murmur Marsh | 3.76 / 4.41 |
| Gravel Gorge | 3.46 / 3.71 |
| Thunder Falls | 3.62 / 3.97 |
| Icebell Inlet | 3.85 / 4.29 |
| Corkscrew Run | 3.41 / 4.03 |

Weak hardware at 1280x800, on the same PC:

| Graphics | GPU time | Draw calls | Triangles | Video memory |
| --- | --- | --- | --- | --- |
| low | 0.75 to 0.86 ms | 360 to 404 | 0.69 to 0.92 million | 174 MB |
| medium | 1.6 to 1.8 ms | 431 to 517 | 0.99 to 1.28 million | 238 MB |
| high | 1.9 to 2.3 ms | 431 to 512 | 1.10 to 1.30 million | 294 MB |

**Estimate, not a measurement**: by raw shading speed a Steam Deck or Iris Xe is 10 to 14 times slower, so
low should take about 10 to 13 ms (60 fps possible) and medium about 20 to 25 ms (40 fps). An old
UHD 620 is some 50 times slower: about 20 fps on low. Too many triangles for it, mostly leaves.
"Automatic" gives a built in chip medium; whether that should be low needs a real one.

## Done in the look round (0.10.0)

The game read as a low-poly prototype beside Sail Forth, Overcooked 2 and PEAK. Rules, balance,
protocol and saves did not change. Every river was compared with 0.9.7 at the same moments
(`tools\look.cmd`) at 1920x1080 and 1280x800.

1. **Renderer**: Forward+ instead of Compatibility, with numbers in `docs/architecture.md`.
2. **Water**: clear over the bank and dark in the channel, waves and threads that run with the
   current, sun glints, foam at everything that stands in it, whirlpools that are a funnel, a wake
   that spreads and dissolves. The boat rides the waves (view only).
3. **Splashes**: a sheet of water, drops, rings, lace and mist instead of white lumps.
4. **Light**: a sun, fill, haze and sky of its own for each river. Snow keeps blue shadows.
5. **Banks**: forests in two depths, reeds, ferns, logs, houses, fences, villagers, sheep, ducks,
   fish, birds, a landmark on every leg, hills on the horizon. The camera looks further ahead.
6. **Crew, boat and crates**: gloss, a reach before the catch, a squash and a lift of the bow on the
   stroke, wet after a swim, goods that stick out of every kind of crate.
7. **Screen**: shouts keep off the crew, at most three; drawn key and pad prompts; panels of
   painted planks, rope and brass; the rower on a short pay slip; a picture of each part.
8. **Graphics setting**: automatic, low, medium, high.

Bench of the last leg, 600 frames at 1920x1080 without vsync, RTX 3070 Ti, mean / p95 in ms:

| River | 0.9.7 | 0.10.0 high | 0.10.0 low |
| --- | --- | --- | --- |
| Mellow Creek | 2.84 / 4.03 | 3.41 / 3.89 | 2.03 / 2.76 |
| Murmur Marsh | 2.21 / 2.87 | 3.72 / 4.06 | 1.66 / 1.91 |
| Gravel Gorge | 2.18 / 2.95 | 3.30 / 3.49 | 1.67 / 2.05 |
| Thunder Falls | 2.14 / 2.68 | 3.53 / 4.35 | 1.55 / 1.90 |
| Icebell Inlet | 2.51 / 3.38 | 3.88 / 4.19 | 1.85 / 2.41 |
| Corkscrew Run | 2.42 / 3.29 | 3.30 / 3.49 | 1.72 / 2.13 |

Other work on the PC at the same time pushed single runs to 6 and 9 ms; those were repeated (Corkscrew
Run four times, 3.28 to 3.35 ms). The network test with 2 % loss failed once in three runs: a guest
missed the very last snapshot of the voyage and had the same result all the same.

Open: nobody has looked at it on a built in graphics chip or a real Steam Deck; the medium and low
levels were only measured on the PC above.

## Done in the Deck, Slovak and first launch round (0.9.7)

A new tool, `tools\deck.cmd`, plays an evening with simulated pad presses only and checks every
screen for lost focus, controls out of reach, text off the screen or under another text, text
under 16 px and keyboard words. What it and fresh eyes found, worst first:

1. **The crew screen of a returning captain ran off the screen.** With every row there (boat,
   difficulty, paint, pennant) "Cast off" and "Back" stood below the edge at 1280x800 and at
   1920x1080. The crew is on the left now, the voyage on the right, the buttons below. Fixed.
2. **"All parts" in the boatyard wrote names, levels and prices over each other** ("Spare oar and
   duck" under "130"). A low card shows its name and one word (the price, "Have it" or "Not
   needed"), the level stands in the line that describes the part. Fixed.
3. **The very first picture was a grey half-drawn river** while the shaders compiled. The menu
   covers it until it is drawn (`MenuBackdrop`, at most 4 s). Fixed.
4. **A pad could not leave the address field**: no way to "Join", and B did nothing. Fixed.
5. **Settings left half a row at the edge** when the focus moved down. The row and its neighbours
   are always whole. Fixed.
6. **Prompts**: walking showed "L3" (a press of the stick) on Deck and PlayStation pads, now "LS";
   screens with rows that change say "D-pad Change"; the boatyard says "Buy" on a part and "Take
   it" on a contract; dialogs have prompts. The coins of the yard carry the gold disc. Fixed.
7. **Leaving said "In the boatyard it is saved."** Now: "The voyage is saved at every boatyard.
   What you rowed since then is lost." Fixed.
8. **Nothing suggests couch co-op**: the menu says "Play with friends online", the crew screen that
   everyone plays on their own computer, a second pad plugged in explains that every pad moves the
   same rower, and `docs/release.md` lists what not to tick on Steam. Fixed.
9. **Slovak**: about 30 lines that were translated word by word or wrong (a barge was a pedalo, a
   crab of an oar a sea crab), and two that did not fit their button or line. Fixed.
10. Floating texts no longer cover the line of the contract at the top. Fixed.

Open: typing an address needs a keyboard (only without Steam); a real Deck was not used.
No save format or protocol change.

Measured: the pad evening at 1280x800 (six rivers, 1459 presses, 148 screens) ends with 0 issues;
0.9.6 had at least 6 issues in the menus and 24 in the first two boatyards. 557 tests green. Bench at
1920x1080, 16 runs of 0.9.6 and 17 of 0.9.7 with other work on the PC: median 2.77 ms and 2.76 ms,
single runs from 2.3 to 3.6 ms. Too noisy to show a difference under about 10%.

## Done in the leftovers round (0.9.6)

- **The last legs on wild, measured.** `tools/leg_probe.gd` rows every leg of a river 40 to 100
  times on its own from a fresh boat (as the late tour did) and inside whole voyages with the
  boatyard, for a careful rower and a clumsy one (rows out of time, steers late), on wild and on
  normal. The 1 of 8 crates of the audit came mostly from the tour: it starts at leg 3 with a
  bare boat. Inside a voyage on wild a careful crew brings 74 % of the last cargo of Icebell
  Inlet home (79 % on normal) and a clumsy one 40 % (37 % on normal): its last legs are as hard
  as its first, on both difficulties. Not changed.
  The last leg of Corkscrew Run was a cliff on every difficulty: a clumsy crew brought 92 % of
  leg 3 home and 28 % of leg 4 on wild, 12 of 100 boats sank there and 80 of 100 voyages were
  won (normal: 26 %, 87 won). The leg had both whirlpools and the rapids longer than any other
  (610 m). It is now 530 m (whirlpools 110 and 100 m, rapids 70 m, falls and floes as before).
  100 clumsy voyages after: leg 4 41 % on wild with 7 sunk and 86 won, 41 % and 90 won on
  normal; careful on wild 60 % to 69 %, 38 to 39 of 40 won. The balance tests are unchanged.
- **The demo logbook says what needs the full game.** Eleven entries can never be earned in the
  demo (the other rivers, the tub and the barge, waterfalls, goats, ice, eggs, every kind of
  contract). `AchievementDefs.needs_full_game` works them out from the demo rules (one river, two
  legs, the dinghy, the crates of those legs); in the demo they stand last, dimmer, with "Full
  game" instead of a count.
- **Settings:** the voice volume row shows only while voice chat is on; "Reset controls" has
  its label ("All keys and buttons"); every action shows its key and its pad button side by side
  under "Keyboard" and "Gamepad", not only the device used last.

## Done in the late game round (0.9.5)

Fresh eyes on what earlier rounds did not look at: the last two legs of Icebell Inlet and
Corkscrew Run on wild with contracts from the second half of the list, the logbook, paints and
pennants, settings, pause, the end of the demo (`tools\tour.cmd WxH late`, `tools\tour.cmd WxH
demo --demo`) and a crew of four on the last leg of the last river on a lossy line. The ten worst
things, worst first:

1. **The end of a voyage hid its last leg and praised a lost cargo.** The last leg has no pay
   slip, so its crates, pay and contract were never shown, and "Every leg delivered. The river
   tips its hat." stood above a last leg with 1 of 8 crates. Now the side column starts with
   "Last leg: 1 of 8 crates +111" and "Contract: Stern first - missed", and the words follow the
   cargo ("Every leg arrived. Most of the last cargo stayed with the river."). Fixed.
2. **The warehouse at the start dock fell apart on the snow.** Its cream walls vanished against
   Icebell Inlet, so a red roof and a brown door floated at the edge of the picture. It is a
   timber shed now, with a stone plinth, corner posts and a lit window. Fixed.
3. **Logbook: earned and open entries looked alike** (a yellow title, slightly dimmer cards),
   and "420 / 2000" was the only sign of progress. Earned cards say "Earned" with a gold bar,
   open ones carry a bar of how far they are. Fixed.
4. **Paints and pennants were picked blind**: a name like "Lagoon", no color, no word of how many
   exist or how to get more. The paint row shows a sample of hull and trim on the chosen boat,
   and a line says "Earned so far: 4 of 12 paints, 3 of 6 pennants. Next paint: Royal. Coins in
   one voyage 1480/2000". Fixed.
5. **Rebinding a key that another action used left both on it** without a word (E for grab and
   for sit, the second never worked). Now the two swap and a toast says so. Fixed.
6. **Pause said nothing about the voyage.** Under "Paused": "Icebell Inlet · Leg 4 of 4 ·
   Dinghy · Wild" and the contract of the leg. Fixed.
7. **The demo's "Wishlist the full game" only showed a toast.** It opens the store page of the
   full game in the overlay or the browser once the game has its own app id
   (`GameConfig.STEAM_APP_ID`); on the test app 480 the toast stays. Half: needs the own app.
8. **On wild the bots lose most of the cargo on the last legs** (1 of 8 crates on leg 4 of both
   Icebell Inlet and Corkscrew Run, hull at 32 to 35). Measured and Corkscrew Run softened in 0.9.6.
9. **The demo's logbook lists entries the demo can never earn** (Thunder Falls, the barge...)
   without saying that they need the full game. Fixed in 0.9.6.
10. **Settings small things**: the voice volume row stays while voice chat is off, "Reset
    controls" sits in a row without a label, bindings show only the device used last. Fixed in
    0.9.6.

No save format or protocol change. `tools\net_test.cmd` takes a river and a leg (the crew rows
only that leg), `tools\net_trouble.cmd` a river.

Measured on the same PC, alternating with a worktree of 0.9.4: `tools\bench.cmd` 2.48 and 2.61 ms
average frame before, 2.59 and 2.52 ms after (p95 3.3 to 3.5 ms, 280 draw calls both), sim tick
117 to 128 microseconds. `tools\net_test.cmd --headless 4 3 120 20 2 5 3` (host and three guests,
leg 4 of Corkscrew Run, 120 ms round trip, 20 ms jitter, 2 % loss): won on all four, own stroke on
screen after 2 frames at worst, the host's answer after 337 to 356 ms, boats 0.61 to 0.65 m apart
on average, worst 1.11 m of 2.40. `tools\net_trouble.cmd 120 20 2 "" 5` on Corkscrew Run passed
(way back after 237 ms, cut line back after 208 ms). Before and after pictures at 1920x1080 and
1280x800 (late tour, demo tour).

## Done in the open ends round (0.9.4)

- **Guests see the captain's pick.** The crew screen of a guest shows "The captain's pick": river,
  boat and difficulty in one line ("Mellow Creek  ·  Rowboat  ·  Normal") and what the difficulty
  changes; the daily river with its twist; a saved voyage with its leg. A new PLAN message
  (`NetWire.plan`, ten bytes, every index clamped on reading) goes to every guest when the choice
  changes and to every guest who sits down later. Before the host picks: "The captain is still
  choosing the river."
- **Whirlpools show how far they pull.** A dashed foam ring that turns with the water marks the
  radius where `River.water_velocity` starts to pull, and the water inside darkens softly toward
  the eye (`RiverHazards._pull_zone`, one transparent mesh per whirlpool, above the waves).
- **A purchase is never silent.** The voyage state carries who bought what last (`buys`, `buyer`,
  `bought`, not saved); everybody else hears a coin and reads "Bob bought: Bilge pump" in the
  boatyard while the part jumps (`GamePanels.purchase_news`, `ShopPanel.announce`), as a toast
  when the yard is not open.
- **The finish behind the panels.** The delivery dock moved 50 m past the line, out of the
  picture of the risen camera; the finish posts are lower and striped, the pennants smaller, and
  the line dithers away when the camera comes within 6 to 12 m (`FinishLine`).
- **Lobby and invite flow on a fresh profile** walked again as host and three guests
  (`tools\net_test.cmd "" 4 3`); the guest now checks that it read the captain's pick and heard
  the captain's purchase, or the test fails.
- Protocol 7 (PLAN, three keys in the voyage state). No save format change. Smaller pieces moved
  out of files at the length limit: `NetWire.put` and `NetWire.read_inputs`, `CrewRoster.pings`,
  `GameSession.hat_of`, `FinishLine`.

Measured on the same PC: `tools\bench.cmd` 2.76 ms average frame before, 2.53 ms after (p95 3.55
and 3.44 ms, 284 and 280 draw calls), sim tick 140 and 118 microseconds. `tools\net_test.cmd "" 4 3`
windowed: all four won, own stroke after 2 frames, boats 0.30 m apart on average, worst 0.75 m of
1.50; every guest read the pick and heard "Player bought: High rails". `tools\net_trouble.cmd`
passed. Before and after pictures at 1920x1080 and 1280x800 (smoke tour, Corkscrew Run peek).

## Done in the crew comedy round (0.9.3)

Fresh eyes on a host with three guests (`tools\net_test.cmd "" 4 3`), the trouble test, a solo
evening (`tools\first_minutes.cmd`) and the last leg of Corkscrew Run. The ten worst things, worst
first:

1. **The game is called Who's Rowing? and never says who.** The pay slip after a leg had no
   player in it. Now up to three crew awards name players (`CrewLog`, `CrewAwards`): Swimmer,
   Hasty hands (rowed too fast), Bridge tester, Lifeguard, Metronome (at least half the strokes
   in time), Engine room, Porter and Enjoyed the view (less than half of the busiest rower).
   Mishaps first, everybody gets one before anybody gets a second; the end of a voyage names the
   crew of the whole voyage. Without an award the panel keeps its single column; the awards
   stand from the start while the pay lines fade in one by one. Fixed.
2. **A mishap did not say whose it was.** In a crew the pops now read "Anna: TOO FAST!",
   "Bob: SPLASH!", "Cyril: BONK!", "Dana: HEAVE!" (the one who pulled), YOU for the own one. Fixed.
3. **The finish and the sinking were never seen.** The panel covered the boat on the very tick
   it arrived, and a sunk boat just stopped. Now the crew cheers "WE MADE IT!" for 1.3 s while
   the camera rises over the finish line; a sunk boat goes down bow up with a panicking crew,
   a glug and "BLUB BLUB..." before the end panel (`ArrivalHold`). A guest waits for the end to
   come on its own screen, at most 2.5 s. Fixed.
4. **Behind the panels the camera sat under the finish bunting** (giant flags in the picture),
   and the end panel with many news ran off a 1920x1080 screen. The camera stays risen and
   further back while a panel is open; the news of a voyage (hats, boats, logbook, next goal)
   moved into the column beside the numbers. Better, the dock hut still shows behind (fixed in
   0.9.4).
5. **"Waiting for the crew: 3/4 ready"** did not say for whom. Now "Waiting for Bob". Fixed.
6. **"Delivered!" for 1 of 5 crates.** The headline follows the cargo: "Delivered, every
   crate!", "Delivered!", "Delivered... some of it". Fixed.
7. **The own rower was hard to find** among four once the names faded: a small arrow in the
   shirt color. It is twice as big now, with a white rim, a shadow and a slow hop. Fixed.
8. **The crew screen did not say who rows which side.** Every row now says "left oar" or
   "right oar". Guests still do not see the river and difficulty the captain picked. Half (fixed
   in 0.9.4).
9. **Whirlpools show their streaks but not how far they pull.** Fixed in 0.9.4.
10. **In the boatyard a guest's purchase is silent**: the others see a level change, not who
    bought it. Fixed in 0.9.4.

Sound: the arrival plays a hooray, the sinking a glug and a splash, a mishap award a boing.
Protocol 6 (the crew logs travel in the voyage state); no save format change, the logs are not
saved. `tools/first_minutes.gd` takes a picture 0.7 s after the end of each leg, the smoke tour
one of the boat going down. `LegSim.tally` moved to `LegScoring.tally` (file length).

Measured on the same PC in the same hour, alternating with a worktree of 0.9.2: `tools\bench.cmd`
2.69 and 3.06 ms average frame (0.9.2: 3.21 and 2.79), p95 3.6 to 4.2 ms, sim tick 127 to 149
microseconds (0.9.2: 130 to 133). A solo evening of seven minutes: worst frame 43 ms, none over
50 ms (unchanged). `tools\net_test.cmd "" 4 3` windowed: all four won, own stroke after 2 frames,
boats 0.30 m apart on average, worst 0.98 m of 1.50. `tools\net_trouble.cmd` passed.


- **No more hitch at the first leg**: a river is built one piece per frame behind a dark curtain
  (`LoadCurtain`) while the screen fades in; the crew is made one rower or duck per frame
  (`LegLoader`), the river sounds one per frame (`Audio.prepare_river`), the HUD and music on
  their own frames. The voyage does not tick until the river is built. Water and bank pieces are
  built in halves, bank dress in 64 m pieces. The main menu backdrop builds its next river ahead.
  `tools\first_minutes.cmd 1920x1080 en 2`, the cut into the game counted too: worst frame
  31 ms, none over 50 ms (was 247 ms, and a second one of 70 ms). Five minutes in Slovak:
  worst 42 ms.
- **Hats up close**: all 21 hats modelled again (`HatModel`, `RiverHats`, `HatKit`): a captain's
  cap with visor, cord and anchor badge, a dented bucket with handle and rust, a crown with
  jewels, a tricorn with a skull, a knit beanie with a pompom, a fez with a tassel, a viking
  helmet with curved horns, a top hat with a band and card, a pleated lampshade with a fringe,
  a beekeeper's hat with an open veil and a bee, a nest with eggs and a chick, a parrot, a
  snorkel mask, a laurel wreath and the rest in the same way.
- **Paints and pennants**: every paint draws its own pattern along the hull (waves, bands, a gold
  pinstripe, dots, checker, chevrons, snowflakes, a zigzag, stars, rivets; `BoatLivery`,
  `CosmeticDefs.PAINT_PATTERNS`). A pennant flies as a waving flag on a pole with a gilded
  knob and a line to a cleat, with a real figure (a duck, a skull and bones, a star, stripes,
  a checker; `PennantModel`).
- `tools\autoplay.cmd WxH wardrobe` shows every hat, paint and pennant up close.
- **CI**: the visual smoke job draws only the frames that become screenshots (`--cheap`); every
  step and check of the run stays. Locally the smoke run at 1280x800
  took 89 s with the same 30 pictures; on the CI software renderer it was about 20 minutes.
- Walked a guest session (`tools\net_test.cmd`, windowed: own stroke after 2 frames at worst,
  boats 0.29 m apart on average, worst 0.98 m of 1.50) and a Slovak solo evening. Unclear
  thing fixed: in the boatyard a part you cannot afford showed its price in the same yellow
  as one you can; the price is dim now.
- No save format or protocol change.

## Done in the polish round (0.9.1)

The owner found the game not ready for 1.0: models plain up close, the hint line too wide.

- **Banks**: more bank lines near the water (the meadow rolls instead of one big facet), a wet
  sand line, patches of lighter and darker grass along the river, cliffs in layers. `BankDress`
  puts the small things along the water per river: pebbles at the edge, grass tufts, flowers,
  bushes, boulders; snow lumps and ice slabs on Icebell Inlet, fallen leaves on Corkscrew Run,
  stones at the foot of the gorge walls. Everything stands on the real bank (`RiverScenery.ground`).
- **Trees** (`RiverWoods`): pines with a lighter fringe under every tier and roots, round leafy
  trees mixed in where there is a meadow, snow on the pines of Icebell Inlet. Rocks are wet and
  dark at the water line, with moss or snow on top.
- **Identity per river**: Corkscrew Run became an autumn wood in golden evening light (it looked
  like Mellow Creek), Thunder Falls got a cool grey sky.
- **Water**: droplets of a splash streak along their flight and fade out instead of flying as
  white balls, a big splash throws a crown; the wake is a V of two foam arms that leave the bow
  and spread; foam puffs are flatter.
- **Close-up**: plank seams with a lit edge along every hull, crates with board grooves, a
  diagonal brace and nails.
- **Crew**: breathing while idle, a knock rocks everybody from side to side, stars circle the
  head of a stunned rower. Crates on deck jump at every knock.
- **Comedy**: new sounds made in code, a cartoon spring on knocks, bubbles under water, a plop for
  a crate overboard; the words for the same mishap take turns (CRUNCH!, OOF!, WHOOPS!; SPLASH!,
  MAN OVERBOARD!, SWIM TIME!).
- **Words**: the dock and river lines are short (both languages) and a line longer than 760 px
  breaks into even lines. With a result, boatyard or end panel open the rowing keys, the oar
  ring and the line are hidden (they used to show "Space Row" under the boatyard).
- `tools\autoplay.cmd WxH rivers` takes the same moments on all six rivers for before and after
  pictures (`--out=_before`, `--out=_after`).
- No save format or protocol change (everything is in the view).
- `tools\bench.cmd` (busiest leg, 1920x1080, vsync off, same PC, other jobs running, so the old
  build was measured again in the same hour): 2.92 ms average frame before, 3.33 ms after (p95
  3.75 to 4.08 ms, worst 6.2 to 6.7 ms), 227 to 246 draw calls; 1280x800 3.6 ms. Far inside the
  16.7 ms of 60 fps. The cut to a new leg had grown from about 130 to about 215 ms; now the
  next leg's scenery is built in 13 pieces of at most 28 ms, one per frame behind the result
  panel (`RiverScenery.steps`, `WorldView.prepare_leg`), and the worst frame of a new player's
  first five minutes is 58 ms (was 206 ms).
- A guest in Slovak (host and guest on localhost, clumsy crew, demo voyage) and the stock
  `tools\net_test.cmd` in English: both won, own stroke on screen after 2 frames at worst.
  The 3.2 m "boat on screen apart" failure of the windowed run came from the tool: saving a
  screenshot stops one process while the other plays on (it failed the same on 0.9.0).
  `netplay.gd` now skips 0.6 s after a picture, `net_compare.gd` skips host holes over
  250 ms: worst 1.22 m of 1.50 allowed, average 0.29 m.
- Flowers bigger and denser near the water, tufts larger, so the near bank reads from the camera.

## Done in the release candidate round (0.9.0)

- **Icebell Inlet** reworked from waiting to rhythm: the doors of a stretch open as a green wave
  (one beat, phases by distance at 2.8 m/s), open longer (gap wave 0.9 + 0.8 sin), lamps on
  both banks per door (green, red, blinking amber before a change), a bell when a door ahead
  opens, water that draws toward the door, ice that slides a leaning boat toward it. Shorter
  legs. Bots (pairs and solo with ducks, seeds 900 to 902): every leg 116 to 199 s, the last leg
  141 to 174 s (was about 285 s), 0 to 12 floe hits per voyage (was 26 to 539, one crew pinned
  on the ice for ten minutes). The balance test holds the last leg under 195 s.
- Bots and ducks use the add-ons: a duck takes a free tiller and steers toward the lane, a duck
  in the lookout perch sees through fog and leads the ducks, `AutoPilot` rows to the drum. Unit
  tests for each, so the add-ons are covered by tests and a lone rower gets the help too.
- Close-up detail, still built in code (`BoatTrim`): rounded rubbing strake on every rail,
  iron cleats, a coil of rope with its line to the bow, scuffed paint; the shell gets a splash
  board, seat slides, foot boards and a fin; the raft rope lashings, knots and ringed log ends.
  Rowers wear a belt with a buckle, a sailor collar and a neckerchief.
- Release basics: pad prompts per device (Xbox, PlayStation, Nintendo, Steam Deck) from the pad
  name; a test that the default bindings do not clash; a "flashes and freezes" setting; shirts
  and blades in colorblind-safe hues with the color safe palette; "text and interface size";
  a credits screen with the licenses (main menu, next to quit); a first-launch screen
  (language, size, motion, flashes, colors), asked once; save robustness tests with random
  bytes, cut files, every key of the wrong type and garbage inside the voyage and stats.
- Settings file gains `flashes` and `welcomed` (missing keys keep defaults, so old files load).
  No save format or protocol change.

## Done in the content milestone (0.4.0)

Milestone 3. Every piece asks the crew to do or say something new:

- **Icebell Inlet** (river 5): doors of drifting ice shut and open on a clock that host and
  guests share (the leg's tick). A door that will be shut on arrival must be waited for: call
  stop, brake together, row through together. Ducks wait by themselves only for a lone rower.
- **Corkscrew Run** (river 6): whirlpools near the banks spin the boat and pull it in; one side
  back-rows while the other pulls to get out. Crates and swimmers circle in them.
- Two hulls: the **racing shell** rocks on every unanswered stroke and tips at the third (whoever
  stands swims, stacks go overboard), so rowers pair up; the **log raft** slides sideways, has
  no rail, shrugs rocks off.
- Five cargo types: live fish (want a little water), flour (wants none), a parrot (repeats the
  last call when alone, the ducks obey it), hens (flap in a spinning boat), honey (holds its
  neighbours).
- Eight add-ons: bilge pump, lookout perch (see through fog from the bow), bow bumpers, tiller
  (a standing steerer instead of a rower), boathook, drum (ducks keep a beat the people must
  follow), rope ladder, icebreaker bow. The yard offers the perch and the icebreaker only on
  rivers that need them.
- Nine contracts: fish market, bakery, henhouse, wet feet, forward only, clean blades,
  pirouette, lookout, not a scratch on the ice.
- 32 cosmetics (40 in all): 14 hats, 11 paints and 5 pennants, all from lifetime stats, never
  sold, nothing random. Paint and pennant are picked with the boat and guests see them; the end
  panel names new ones and points at the closest.
- Fixes from 0.3.0: stern first counts backwards anywhere on the last 15 m (the current turned
  boats back around at the line); tools now run with an in-memory local board, so the
  "crew board" in tour screenshots no longer shows scores of the developer's own games (and
  tools no longer write to that file); the daily river is now spread over all rivers (string hashes kept the last letter in
  their low bits, six rivers would have shown two).
- Save version 7 (paint, pennant), protocol 5 (roll of the shell in the snapshot).

## Done in the round "reasons to come back" (0.3.0)

Milestone 2 without the own Steam app (that needs money and a decision of the owner).

- Three difficulties that change the job, not only numbers: gentle (soft rocks, full repair in
  the yard, the ducks steer, in the fog too), normal, wild (no arrows, harder rocks, no free patch,
  strokes nobody matches pull 80 percent, legs pay a quarter more).
- Two new hulls: the washtub (every stroke spins it, only rhythm goes straight, rocks hurt less)
  and the barge (strokes hardly turn it, it steers by bracing, more hull, slippery deck). Each
  has its own shape and paint. They open with the first won voyage and four contracts.
- Daily river: river, seed, crates and a twist from the date (UTC), three legs, the same for
  everybody. Own best of the day in the save, one leaderboard per day through the platform layer
  (refused on app 480, the screen says so). Solo from the menu, a crew from the river list.
- Eight more contracts: library run (no calls), stern first, not a scratch, polar dip, diver,
  metronome, scenic route, blacksmith. The ones that turn the boat around or empty the deck wait
  for the third leg.
- Logbook: 40 achievements from lifetime stats, a screen with progress, one line of news on the
  end panel. Steam names are the ids in capitals; writes stay behind the platform layer.
- Solo voyage screen (river or daily river, boat, difficulty with a line that says what changes),
  the same choice on the crew screen. The very first voyage still starts with one press.
- Save version 6 (counters, last boat and difficulty, daily best), protocol 4.
- `tools\tour.cmd` walks these screens and both hulls and rows a daily river to its end.

## Done in the crew milestone (0.2.0)

- A seat belongs to a player. Dropped guest: a duck takes the oar, the game reconnects by
  itself, after a crash the menu offers the way back. Late join at the dock, on the river and in
  the boatyard. Kick, reasons for every end, protocol and version check.
- Steam lobbies for friends by default, by invite or closed; never public.
- The crew voyage is saved by everybody after each leg and can go on with another host.
- Call wheel, calls from the walk keys, pointing, whistles, bubbles, poses; mute.
- Voice over Steam behind a setting (off by default, push to talk, mute per player, place
  in the boat).
- Murmur Marsh, 4 legs: fog that only one rower sees through.
- Bowling balls, goat, soda, ice, egg. Water in the boat and bailing. Eight contracts.
- Ducks obey calls and quack the way, so all of it works alone.
- Save version 5, settings for calls and voice, English and Slovak.

## Done in the first evening round (0.2.1)

No new content. The first 15 minutes were looked at through the eyes of a new player, alone and
as a guest, in both languages. [playtest.md](playtest.md) is the page for the first real evening.

- Everybody sees which oar is theirs (blade and shirt share a color, names, own arrow), what it
  does (ring beside the oar) and where the boat goes (arrows on the water, red before a hit).
- The first leg teaches with an arrow in the world, one line and two buttons. The boatyard shows
  four parts and hides the rest, contracts come with the second one.
- Crew screen: one big step at a time (host, invite, cast off). Address and door settings wait
  behind buttons. An invite counts on every screen, every failure says what to do next.
- After the end everybody votes for the next voyage, guests too, the captain picks the river.
- The current turns a lost boat around and nobody can row himself to a standstill.
- Two players with the same name get a number, a new guest does not wear the captain's hat.

Crews of bots on the first river (10 voyages per row, 4 legs each). MASH hammers the button and
never steers, CHAOS rows when it likes, TOGETHER keeps one beat. Stuck: 20 seconds without 4 m.

| Crew | Arrived before | Arrived now | Stuck before | Stuck now | Cargo lost | Minutes per leg | Coins |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 1 MASH | 98 % | 90 % | 13 | 1 | 68 % | 2.8 | 309 |
| 2 MASH | 44 % | 89 % | 39 | 0 | 75 % | 2.6 | 343 |
| 3 MASH | 54 % | 84 % | 52 | 1 | 76 % | 2.4 | 394 |
| 4 MASH | 58 % | 86 % | 79 | 0 | 79 % | 2.4 | 371 |
| 1 CHAOS | 100 % | 95 % | 1 | 2 | 54 % | 3.1 | 467 |
| 2 CHAOS | 100 % | 100 % | 0 | 0 | 29 % | 3.0 | 661 |
| 3 CHAOS | 100 % | 100 % | 1 | 0 | 31 % | 3.0 | 698 |
| 4 CHAOS | 100 % | 100 % | 0 | 0 | 26 % | 3.0 | 770 |
| 1 TOGETHER | 100 % | 100 % | 0 | 0 | 14 % | 2.1 | 1243 |
| 2 TOGETHER | 100 % | 100 % | 0 | 0 | 13 % | 2.0 | 1408 |
| 3 TOGETHER | 100 % | 100 % | 0 | 0 | 12 % | 2.3 | 1142 |
| 4 TOGETHER | 100 % | 100 % | 0 | 0 | 8 % | 2.0 | 1510 |

("Before" is 12 voyages per row.) The solo player who only hammers sinks a little more often than
before: the boat no longer hangs on the bank, it goes on to the next rock.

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

## Measured for 0.2.1 (2026-12-14, the same PC)

- `tools\bench.cmd`: 2.2 ms average frame, p95 3.0 ms, worst 4.8 ms, 211 draw calls.
- Two whole first sessions (38,000 frames each): 2 frames over 50 ms, both at the cut to a new leg
  (about 135 ms, the river and the boat are built there). None while rowing.
- One guest in real time, 80 ms round trip and 1 % loss: own stroke on screen after 2 frames at
  worst, the host's answer after 214 ms, boat 0.42 m from the host's on average. 150 ms and 2 %: 2
  frames, 301 ms, 0.61 m.

## Measured (2026-12-13, desktop PC with a mid-range GPU)

- `tools\bench.cmd` (last leg of Thunder Falls, four seats, vsync off): 3.0 ms average frame at
  1920x1080 (p95 3.5 ms, worst 5.5 ms), 207 draw calls. One sim tick with four rowers: 192
  microseconds, 70 % more than before because of living crates and water.
- `tools\net_test.cmd --headless 1 3 120 20 2` (host and 3 guests in real time, 120 ms round
  trip, 20 ms jitter, 2 % loss, 259 s): won on all four, own stroke on screen after 2 frames
  at worst, the host's answer after 265 to 276 ms, 3 to 4 oar corrections per guest, own
  character off by 0.12 m at most. Boat on a guest's screen 0.58 m on average and 0.90 m at
  worst from the host's. The host sends 3.4 kB/s per guest, a guest 0.8 kB/s.
- `tools\net_trouble.cmd`, perfect line and 120 ms / 20 ms / 2 %: a killed guest was back in
  its seat about 0.45 s after pressing the button, a cut line came back in 0.15 to 0.6 s. A
  killed guest is noticed after at most 7 s of silence, then a duck rows. Late
  join, old version, kick and goodbye of the host as designed.
- `tools\steam_check.cmd` on app 480: 23 passed, 0 failed, 2 not checkable. All writes refused,
  lobby for friends and by invite read back, microphone closed.
- `tools/sim_probe.gd`, 3 voyages per row on Murmur Marsh:

| Crew | Won | Bumps per leg | Cargo lost |
| --- | --- | --- | --- |
| solo and a duck, talking | 3/3 | 7.9 | 15 % |
| 2 players, talking | 3/3 | 1.7 | 8 % |
| 2 players, silent | 1/3 | 26.4 | 68 % |
| 4 players, talking | 3/3 | 4.9 | 7 % |
| 4 players, silent | 2/3 | 27.2 | 56 % |
| solo and a duck, chaotic | 3/3 | 44.6 | 40 % |

  Three voyages are few: the direction is clear, the exact numbers are not. A chaotic crew is
  slow (5 minutes per leg) and bumps all the time, but still arrives.

From the second round, not repeated for this milestone:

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
- The boat itself is not predicted (measured, see architecture.md): a guest feels the push of its stroke about a quarter of
  a second after the oar moved at 120 ms round trip.
- Balance was tuned with bots, not with four shouting humans. The bots' "chaos" is a guess.
- Sounds are checked by numbers (no clipping, loudness, loop seam), not by a listener. The
  same is true for the music.
- Characters have moods and squash, but no hand made animation. Collisions are 2D.
- Voice was never heard by two people: the codec and the sending are tested with a fake
  Steam, the microphone was never opened by a test. Echo, loudness and delay are unknown.
- When the captain's machine crashes the crew rows on (0.16.0), but by direct address only where a guest can be reached: two homes behind two routers
  end in the menu with "Take the helm", unless both forward the port. Over Steam it was tested with a made-up lobby only.
- A saved crew voyage starts at the boatyard or dock before the leg, not in the middle of the river.
- Solo is sound but thinner than a crew. On Murmur Marsh a careful bot wins every voyage with
  about 8 bumps per leg; a careless one arrives with a fraction of the cargo. Half of the
  fog is led by a duck, which is less funny than a friend.
- The share of lost cargo on the marsh depends a lot on the seed (0 to 7 of 8 crates with the
  same bot). Needs real players before it is tuned.
- Icebell Inlet, Corkscrew Run, the shell, the raft and the eight add-ons were tuned with bots and
  unit tests only. Whether the green wave of the doors feels like rhythm to people is not known.
- The first jam and the edge were tried with bots only.
- Bots use the tiller, perch and drum only in the simple way (a duck at a free tiller, a duck in
  the perch, rowing to the drum); how a human crew shares those jobs is untested.
- Pad prompts are text names, not button pictures. The Steam Deck is told apart only by the
  `SteamDeck` environment variable Steam sets; never checked on a real Deck.
- The new sounds (spring, bubbles, plop) were checked by numbers and tests, not by a listener.

## Next

1. Playtest with 2 to 4 real people over the internet, voice included. The hulls, the wild river
   and the new contracts were tuned with bots and unit tests only.
2. Verify Steam guest join and invites with a second account; move to an own app id. Then the
   achievements and the daily board are written (the code is there, app 480 refuses).
3. Milestone 4: balance from playtests, store page, demo on Steam, Steam Deck check.
