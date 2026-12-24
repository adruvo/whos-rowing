# Two real Steam accounts: the exact test

The one thing nobody can test on one computer: a second account in a real Steam lobby, and Steam
handing that lobby to a new owner. 25 minutes, two people, two computers in **two different homes**
(or one of them on a phone hotspot). Everything else about the handover runs in our own tests over a
simulated line (testing.md); this page is only about what is different with Steam.

## Before

1. Both have the same `WhosRowing-<version>-windows.zip`, unpacked. The menu shows the same version in
   the bottom right corner on both computers.
2. Two Steam accounts that are friends, Steam running, both computers with the right time (Windows:
   Settings, Time, Sync now). The logs are compared by the clock.
3. Both start `WhosRowing.exe` **before** any invite is sent. Steam shows "Spacewar": right, that is
   Valve's test id 480.
4. One of you writes down the time (hour, minute, second) of every step. A is the captain first.

## Steps

| # | Do | Must happen | Fails when |
| --- | --- | --- | --- |
| 1 | A: Play with friends, Host a crew, Invite friends. B accepts in the Steam chat | B sits in the crew list of A within 10 s | Spacewar starts, or "Getting aboard" for longer than 20 s |
| 2 | B quits the game, starts it, right-clicks A in the friends list, Join Game | B is in the list again, in the same seat | a third seat appears |
| 3 | A: Cast off! Row until you are on the river, 30 s | both see the same rocks, crates and place | the boat jumps more than half a length for B |
| 4 | **A ends the game in the Task Manager** on the river, away from rocks. B keeps rowing | B's boat never stops: own strokes go on, the notice says who takes the helm, after 5 to 7 s "You have the helm now". Same leg, same crates, same coins | the boat stands still, starts again from the dock, or B lands in the menu |
| 5 | A starts the game: Back to your crew | A sits in the **old seat** as a guest within 15 s, B stays captain | no button, "crew is full", or two captains |
| 6 | **B ends the game in the Task Manager** | A rows on and is captain after 5 to 7 s. It works in both directions | see 4 |
| 7 | B comes back. A leaves through the menu | B is captain after 1 to 3 s | longer than 6 s |
| 8 | A comes back. B pulls the network cable (or switches Wi-Fi off) for **20 s** | A reads that the captain is quiet and takes over. B rows on alone for at most 12 s, then waits; with the cable back B becomes a guest of A | two boats, two captains, or B lost in the menu |
| 9 | Both in the boatyard. The captain ends the game in the Task Manager | the other one is in the same yard with the same coins and parts | coins or parts are gone |
| 10 | Captain: Who can join, Invite only. B quits and tries Join Game without an invite | B is refused with a sentence that says why | B gets in, or nothing happens at all |

Three people? Do 4 once more: the **first** guest on the list must get the helm, and the other guest
must not notice more than the notice. This is where Steam may differ: Steam picks the new owner of a
lobby by itself, and the game then follows the owner, not the list.

## What to send back

- The times and which steps failed, in one message.
- From both computers `%APPDATA%\WhosRowing\logs\godot.log` and the older files next to it. Look for lines
  that start with `CREW`: they carry the time in UTC and only seats, no names, ids or addresses.
- For step 4: the time in the log of B between "is quiet" and "takes the helm", and in seconds what it
  felt like.

## What the lines should look like at step 4 (computer B)

```
CREW 19:42:07.310 UTC seat 1 is quiet
CREW 19:42:11.020 UTC this machine takes the helm
```

Longer than 10 s between them means that Steam changed the owner late. Then the limit for rowing on
alone (`Caretaker.LIMIT`, 12 s) is what the crew feels, and that number has to grow.
