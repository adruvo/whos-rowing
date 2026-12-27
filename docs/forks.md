# Forks and piers

The river used to give answers. Now it asks: **left or right?** and **whose crate is this?** Both
questions need somebody who reads, somebody who shouts and somebody who does it, and both can go
wrong in front of everybody.

## Forks

Every leg from the second on splits once around an island, 70 to 130 m long. On Thunder Falls, the
river of forks, it does so on the first leg already and twice on the others.

**Seen in time.** The river gets twice as wide and calm. A signpost as tall as a house stands on the
tip of the island with a big picture on each side, visible from 60 m, and what makes an arm special
(the wheel, the chimneys, the black hole, the foam, the lanterns) rises above the bank behind it. At
rowing speed that is 15 seconds, of which about five are left when the last one has read it.

**Decided by steering.** There is no vote and no menu. Whoever calls "left" or "right" turns the ducks,
the last call counts, and people pull as they like: a crew that does not agree goes straight on.

**The middle** is the signpost. A bar of sand stops the bow, the post falls over the boat, a photograph
is taken, and the water carries the boat into the arm its bow points at. It costs time, a loose crate
and some dignity, never the leg.

| Arm | Picture | It asks | Good for | Nobody does it |
| --- | --- | --- | --- | --- |
| **Short cut** | foam | strong water between rocks: steer together, hold the cargo | twice as fast, time pays | crates and hull |
| **Village** | a house | a pier in slow water: one throws, the others bring the boat near | the only place that buys and gives | nothing lost, nothing won |
| **Old mill** | a wheel | the gate is shut and the miller sleeps. Everybody honks in the same moment, then everybody rows, before he nods off again | a sack of flour from his chute and a tip | the gate opens after 14 s by itself, no sack |
| **Cave** | a lantern | black as a boot. One stands at the bow and holds the lantern, or nobody sees the stones | two lost crates float in there | the boat finds every stone |
| **Smugglers' creek** | an eye patch | two dear crates on buoys, to be grabbed in passing. They belong to the Haddocks, who come for sure | the most coins | the brothers take one of yours as well |

Which two an island has comes from the seed, never the same pair on two legs in a row. The worth of an
arm depends on the crew: with a full deck and a broken hull the short cut is a bad idea, without a crate
for the village there is nothing to sell. That is the talk.

**The places of the boat in the arms** (`stations.md`). Every arm sends somebody to a place that is there
anyway, no arm has a button of its own:

| Arm | Places | Kit that helps |
| --- | --- | --- |
| Short cut | one steers at the stern, one has the arms around the crates, two row with both oars | Icebreaker, Racer |
| Village | one throws, the tiller brings the boat near | Circus: with jugglers aboard a throw finds its catcher |
| Old mill | everybody honks, then both oars | none, it wants everybody |
| Cave | the lantern hangs on the pole: whoever lights the way at the bow also pushes the stones off | Fisher: the long pole |
| Creek | one at the rail for the buoys | Fisher: the long hook takes a buoy from farther off |

**Dropped:** the ferry line, a rope one ducks under, is the low bridge again. The waterfall in the short
cut: both arms have to end on the same height, and a fall is worth a stretch of its own.

## Piers

A client stands on a pier with a big sign: a colour and a shape (red ring, blue star, green leaf). The
same mark hangs on **one crate** of the cargo. So one reads the sign, one finds the crate and throws,
the others hold the boat near.

**Throwing** is the new verb. With a crate in the hands **hold the row button**: the arms go back, a ring
on the water shows where it will come down, farther the longer the button is held. Let go and it flies.
It keeps the speed of the boat, so one has to throw before one is there. The ring helps a little when it
is near somebody who can catch.

- **The client** catches it within 1.9 m, pays at once (its worth and a fifth more, and 6 coins, 22 in a village) and throws
  the next parcel back, with the mark of the next pier.
- **The wrong crate** comes straight back, a little too hard.
- **A miss** splashes and is a photograph. It can be fished out like every crate.
- **A friend** on two feet with empty hands catches it. A friend on the bench gets it on the head.
- **The Haddocks** are hit by a crate that comes down near their tub, everybody else is bought off with
  it, as with one that is put over the rail.

**Gravel Gorge is the river of piers**: a mail round, three stops a leg, the parcel of the first pier is
for the second. Elsewhere a village has the only one.

## By number of players

- **4:** one reads and calls, one throws, two hold the boat. In the mill all four honk.
- **3:** the caller also rows. **2:** one rows, one throws, and they change.
- **1:** the ducks steer into the arm you call or lean to, hold the boat near a pier while you throw, wake
  the miller with you, and in the cave the boat goes slowly until you are at the bow.

## With the rest

Troubles stay out of the arms, except for the brothers in the creek. The court has three new pictures: a
miss, a parcel on a head, the signpost. Two errands: throw a crate to a friend, and make the crew miss
the sign (lie about left and right). Deeds, wonders and ducklings keep away from an island.

## Rules and net

An island is part of the river (`River.forks`), so everybody makes the same one from the seed. Which arm
the boat is in follows from where it is, and nothing is sent for it: late joiners and a new captain know
it at once. The snapshot carries the marks on the crates and, only while one is in the air, where it
comes down and when (`ThrowRecord`, eight bytes). So a new captain lets it land where everybody saw it
fly. A guest predicts the arms going back and the ring; the captain decides who caught it.

## Two voyages on one river

The bridge, the falls, the fog, the ice and the whirlpools of a leg are its own and stay. The plain
stretches between them are drawn from the seed, and with the arms and the marks two voyages share at
most half of their stretches.

## Measures

Both arms taken in 35 to 65 percent of the runs that aim for coins; a throw of a bot hits in 50 to 85
percent; the same river twice shares at most half; no stretch over 45 s without something to decide, alone
too. `tools/fork_probe.gd` prints them.
