# Whose fault was it?

The title of the game as a system. On the way somebody has a secret errand and everybody has
hands. After the leg three photographs hang on the wall, the whole crew points at somebody at
the same moment, and the guilty one rows the next leg with a bucket on the head.

Two rules stand above all others here:

- **Nothing in it is about rowing badly.** A missed stroke, a crab, a late start: no picture, no
  errand, no word. A picture shows something that *happened* (a bridge, a goat, a swim).
- **It never costs more than a laugh.** One crate at most, no hull, no coins, nobody loses a turn.

## Secret errands

From the second leg of a voyage on, one or two players get an errand at the dock. On the first
river that is the first thing a new crew learns after the first arrival.

| Players here | With an errand |
| --- | --- |
| 1 | 1 in three legs of four (the duck is the one who must not notice) |
| 2 | 0, 1 or 2 |
| 3, 4 | 1 or 2, now and then nobody |

Nobody is told how many there are. Everybody gets a sealed letter, also those with nothing in it
("Not you this time. Somebody else, maybe."), or an empty corner would give the others away.
Whoever had the fewest errands so far comes first, no errand comes twice in a voyage as long as
there are others, and only errands that can be done on this leg with this crew are drawn: a
bridge needs a bridge, an animal needs an animal on the dock. The second leg draws from the easy
ones only.

| Errand | Done when | Needs |
| --- | --- | --- |
| last seat | you sit down last before the boat leaves | 2 |
| hat | you cross the finish with somebody else's hat on | 2, a hat |
| ear | you honk in somebody's ear | 2 |
| crate on a head | you put a crate on somebody's head | 2 |
| nice one | the boat hits something and you call "Nice one!" within five seconds | 2 |
| stare | you stand in front of a rower and look at them for six seconds | 2 |
| chorus | three times somebody honks back within two seconds | 2 |
| castaway | you fall off the stern (over the side the boat is back in reach at once) and stay in for eight seconds, or a friend pulls you out sooner | 2 |
| wrong way | you call left where the river goes right, or right where it goes left | 2 |
| traffic jam | you call stop and the boat stands still | easy |
| overboard | a crate goes over the rail out of your hands | 3 crates |
| pet swim | the same with a goat, a parrot or hens | an animal |
| fisherman | you take a crate out of the water | - |
| cuddle | you hold a crate in your arms for eight seconds on the river | - |
| bath | you fall in and climb back without help | - |
| under the bridge | you pass a low bridge in the water | a bridge |
| figurehead | you stand at the very front for eight seconds | - |
| standing finish | you cross the finish on your feet | - |
| nap | you sit at the oar and do not row for eight seconds | 3 |
| backwards | four strokes backwards without one forwards | 3 |
| bucket | you empty five buckets, with water in them or without | - |
| bribe | a crate out of your hands buys a troublemaker off (docs/trouble.md) | trouble on the way, 3 crates |
| solo | you honk while the troll points at somebody else | 2, the troll |
| bitten | the goose bites you | the goose |

They are of five kinds on purpose: with a friend, with the cargo, with the water, with the voice,
with the oar. Two look innocent (castaway, bucket): a crew that learns to watch for mischief should
also distrust the one who bails a dry boat, and the one who cannot swim today. An errand never waits for
luck: "pull somebody out" and "throw somebody who stands" needed a friend to make a mistake first, and
were done in none and in a third of the legs.

**Told secretly.** The letter lies folded in the corner. It opens only while its owner holds a key
(Tab, View on a pad, a finger on the letter) and folds again when the key is let go. It never opens by
itself, so it is also safe with two people in front of one screen or on a stream. When the errand is
done, the wax seal gets a tick and a small sound that only this machine plays.

**Told secretly to the packets too.** The captain's machine draws from a number of its own that is
in no packet: not from the seed of the voyage, which every guest has. A guest gets its own letter and
nothing else: same size, same moment for everybody, empty or not. Nothing about errands is in the
voyage state, in a snapshot or in the saved voyage until the court opens the letters. The captain's
machine knows them all, as it knows everything; the captain's screen shows only the own one.

## Hands on friends

No new button. What the grab key does depends on whom you look at, and only when that friend is
closer to your hands than any crate.

| You | The friend | What happens |
| --- | --- | --- |
| empty hands | sits | their hat is on your head, on top of your own. A thief can wear three |
| empty hands | wears your hat | you have it back |
| empty hands | stands | they fly onto their own bench. The fastest rescue before a low bridge |
| a crate in the hands | sits | the crate is on their head for five seconds, or until a knock or a bridge |
| at the oar, grab | sits on the same bench | their hat, or your own back, and no oar stops (0.27.0) |
| honk, close by | sits | right into the ear: the stroke they are pulling is gone |

A joke nobody sees is none, and from the river camera a head is as big as a thumb nail. So the props are
too big (the hat flies in an arc at twice its size, the horn is as long as an arm), a word stands beside the
boat in the color of whom it happened to, both are heard in their own voice, and the photograph of it hangs in the
corner for three seconds, large enough to know the face. It says what happened, not who did it: that is for the court. The camera does not move, nothing covers the river ahead
and no oar stops for it. The same photograph comes back in the court.

The hat goes home by itself when the thief falls into the water, and after the leg.

**From the bench (0.27.0).** All of this needed somebody on their feet, and in a boat for two that is half of the
rowing: a pair had no hand on a friend in twelve whole voyages where four had almost two in ten minutes. So hats can be
taken from the next seat, while both row. Whoever is robbed takes it back in the same way.

What friends would do with that, and why it does not work:

- *Again and again to the same one:* after a prank the same friend is left alone for eight seconds, and
  three pranks a leg is all anybody can get. A sleeping rower stays a rower.
- *Throwing somebody who carries a crate:* the crate goes with them onto the deck.
- *Keeping somebody from loading by throwing them on the bench:* at the dock only hats can be taken.
- *A crate on the head to lose it:* it slides onto the deck, not over the rail.
- *Pranks on somebody who lost the connection:* nobody is there, a duck cannot be pranked.

## The river court

Between the arrival and the pay slip, also after the last leg and after a sinking. Only if something
happened: without a picture it sits only when an errand was done, and then says how suspiciously quiet
it was. Somebody alone has no court after the very first leg.

1. **Pictures and pointing (4 to 11 s).** Up to three photographs fall on the table, one after the other,
   each with one line. The line says what happened, not who did it (0.24.0). The crew stands below in a row, with the duck. Left and right choose, a click
   or the row key points. Others see only *that* you have pointed. A point can be changed until all have
   one. It ends when everybody has pointed, and at the latest after eleven seconds.
2. **The verdict (3.5 s).** All arms go up at once. The bucket falls, and every picture says who did it.
3. **The letters (4 s).** Who had which errand, done or not, and who noticed. Left out when nobody had one.

Never longer than 19 seconds, usually about 12. When everybody presses on, the rest is skipped. The pay
slip follows and is as short as it was.

**Why anybody would want it:** the pictures are of you; the points are a game with a right
answer (somebody did have a letter); and tickets are paid.

| Tickets | |
| --- | --- |
| errand done, nobody pointed at you | 2 |
| errand done, somebody did | 1 |
| you pointed at somebody with an errand they had done | 1 |

Tickets open two hats of the court (the wig of the judge, the glasses with the nose). Nothing else, no
coins: an errand must never be better business than a crate.

**Who gets the bucket.** Whoever most arms point at, the duck included. On a tie the duck points
too: at whoever is in more of the pictures, and if that is no answer, it lowers its head and takes the bucket
itself. With two players that is the usual case, and the duck as judge is the joke.
**The bucket goes around:** nobody gets it a second time before everybody here has had it. If they point
at the same one again, the verdict says so and the next one in the count wears it, or the duck. So a weak or a
young player is never the butt twice, and nobody can be picked on for an evening. Nothing counts how
often somebody was guilty.

**Which pictures.** Every event of the leg has a weight (a swept crew more than a wet foot). Three
are taken, of three different people and three different kinds as far as there are, in the order they
happened. Somebody the bucket has just visited counts less. The photograph is made in the moment itself, by a
second camera close to the face, on every machine for itself; only what, who and when are sent.
**A bad photograph is none.** The camera looks for a place from which the face is seen from the front and with
nothing before it, the thing itself is in the picture (the crate, the stolen hat, whoever flies) and no back or crate
fills it. If there is no such place, it tries again for as long as the moment lasts, and then lets it go. The
captain chooses among moments that have a photograph.
**The face fills it.** The lens closes until a face is at least a third of the height (`PhotoEye`); an accident of many is told by
one or two of them. The picture is 960 by 720 with smooth edges (640 by 480 on Low), stays on the graphics card, and
one is made at a time.

**The album.** The best six of a voyage (`PhotoAlbum`: weight, size of the face, different people; every kind of moment once, twice only where fewer than six kinds happened, with a second line of its own; nothing without a readable face) lie on one page at its
end (`AlbumPage`, `AlbumSheet`). One press, P or Y on a pad, writes the page as one picture into `Whos Rowing` in
the player's own picture folder (`AlbumFile`), and the page says where. **Nothing is ever sent anywhere.** No caption names a
culprit, so a picture can be shown to anybody. A voyage with fewer than two photographs has no album.

**Alone** the duck is the prosecutor: at most two pictures, it points at you, always, and you may point back.
Seven seconds. If your errand was done and the duck looked the other way, there are tickets.

An errand pays only when the boat arrives.

## How something new hands a picture and a culprit to the court

For everything that may happen on the river later (a trouble, a new prank). The court needs no change:

1. **The simulation says it happened.** One `SimEvent` in the tick of the moment itself: `who` is the slot whose face
   belongs in the picture, `value` may carry the slot of whoever did it (as in PULL, or packed as in PRANK),
   `position` is where. Events reach every machine, so every machine takes its own photograph. A new event type
   or a new meaning of `value` raises `NetWire.PROTOCOL`.
2. **`Incident` makes a picture of it.** Append a `Kind` at the end (the number travels in the state of the court), with a
   weight in `WEIGHTS` (a wet foot 5, a swept head 9), a name in `IDS`, and a line in `Incident.of` that returns
   `create(kind, who, by, now)`. `who` is in the picture, **`by` is the culprit**, `NOBODY` for an accident. For something that
   happens to the whole boat use `_near` and add the kind to `names_someone`: the picture shows everybody, and the
   line names nobody. The duck breaks a tie at whoever is in most pictures, as `who` or as `by`.
3. **One line** `COURT_PHOTO_<NAME>` with `{name}` and, when there is a culprit, `{by}`.
4. **When to press the button.** One number each in `PhotoBooth.DELAYS` (seconds from the event to the best look) and
   `PhotoBooth.PATIENCE` (how long afterwards it can still be shown).
5. **What has to be in the picture besides the face.** A case in `PhotoEye._find_thing`: set `_thing` to a point in the world
   or `_thing_crate` to a crate, and return false when it is not there any more. Without a case the face is enough.

Never an incident out of a missed stroke or a late start, and nothing that only the captain's machine
knows: an incident that comes from no event has no photograph. A moment without a good photograph is not chosen
while there are others. Two incidents of the same face within two seconds are one, the heavier wins.

## Who comes, who goes

- *Somebody joins in the middle:* no letter on this leg, a voice in the court.
- *The connection breaks:* the letter waits for them. They are not on the row and nobody waits for their point.
- *The captain goes:* the secrets are gone with the old captain's machine. The letters of this leg are void
  (they say so), the court sits with what the new captain has seen, the bucket stays where it is.
- *The captain's switch:* Settings, "Errands and court". Off, there is no court from that moment, and no
  letters, no pictures and no bucket from the next leg on. Hands on friends stay: they are part of the boat.

## Measured

See [testing.md](testing.md), `tools/fault_probe.gd`: how often an errand can be done, what it costs in
crates, how long the court takes, how many bytes it sends.

0.18.0, bots, 72 legs each with four and with three players: an errand on 82 and 85 % of the legs, at least one done
on 98 and 97 % of those. It costs 1.6 and 7.2 % of the crates. The court comes after 94 % of the legs with about
one and a half pictures and takes 13 s, 14.2 s at most; its state is 612 bytes. Errands that needed somebody
else's bad luck are gone (lifeguard was done in none of 12): the castaway was done 5 of 5 times, the bucket 11 of 11,
"Nice one!" 5 of 9. Too rare here to judge: the bridge, the fisher, the crate overboard and the swim with a pet.

0.21.0, three players, 54 legs, with the troubles on the river: 2.7 % of the crates, because whoever sits beside an empty
bench rows on with both oars. The rare four, given one a leg on 54 legs: the bridge done 8 of 8 and 0.13 crates, the crate
overboard 17 of 17 and 0.53, the fisher 18 of 18 and 0.50, the swim with a pet 9 of 11 and 1.45, by far the dearest.
Animals in the river paddle after the boat since then, which made the swim easier (7 of 11 before) but not cheaper.
