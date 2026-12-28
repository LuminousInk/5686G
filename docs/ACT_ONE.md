# Act One: The Iron Timetable

A 45 to 60 minute first act. It sits inside docs/WORLD_BIBLE.md (Dot's branch): the Ironhide Horde,
Overlord Hephaestus and his foundry in Dallas, the rail yard at Temple. Everything below is original to this game.

## The question the act asks

Who do you leave outside the gate?

## The story in ten lines

1. Your convoy was hit three miles short of Temple. You made the gate. Eleven people did not.
2. The mutants raid on schedule, to the minute. Ticket, who runs the yard, has noticed and will not say why it scares them.
3. They do not want the yard. They want Locomotive No. 6, the last engine in Texas with a live reactor.
   The Horde has iron, slaves and forty miles of relaid track. It has nothing that can pull.
4. Their rail boss calls himself **the Conductor**. He speaks over the yard's own loudspeakers. He is polite. He is never late.
5. Somebody in Temple has been selling him the yard's timetable: Amos Teel, freight clerk. The Horde has his daughter, Ruth.
6. The eleven are alive, laying rail at Milepost 9 on I-35.
7. The Conductor used to be Wendell Oakes, night dispatcher at this yard. Nineteen years ago the Horde came,
   and Wendell was on the wrong side of the gate. Ticket was the one who shut it.
8. He has kept the timetable ever since. It is the only thing left of him.
9. Last Call: he is coming for No. 6 at 4:10, with everything.
10. Hold the yard, send him the engine with its reactor cooking, or walk out and tell Wendell his shift is over.

## Beats

| Beat | Place | Player does | Minutes |
| --- | --- | --- | --- |
| Prologue: Dead Man's Throttle | turntable | cards, siren, three ghouls that followed the convoy in | 3 |
| Pilot Light (Ticket) | shed | reads the tag on No. 6, decides who gets the power | 5 |
| Put something up | a plot | first building, first faction | 4 |
| The 6:40 | yard | raid two, on the minute the tag said | 4 |
| Weight of a Word (Dealer) | Temple | follows the punched waybill to the diner, the depot, the hotel; finds Teel | 9 |
| The 9:15 | yard | the first mutant raid; the Conductor speaks | 5 |
| What the Wind Knows (Jo Baca) | I-35 by truck | reads the register, runs the road, frees Milepost 9 | 10 |
| Last Call | yard | asks people to stand, picks an ending | 5 |
| The 4:10 | yard | the finale | 6 |
| End cards | | what you did, and to whom | 2 |

## Choices and what they change

- **Power** (Pilot Light): clinic, freight, shared, or rewired so both run (3 circuitry or Junkyard Mechanic).
  Clinic: Doc Vance patches you up free. Freight: supply drops after raids are larger. Rewired: both, smaller.
- **The report** (Weight of a Word): public, to the railroad, sealed, or turn Teel into a double agent.
  Public: Teel is run out and Temple stops trusting paper. Railroad: Teel is quietly taken away, caps for you.
  Sealed: nothing changes yet and the Dealer respects it. Double agent: the 9:15 comes through one gate, and light.
- **Milepost 9**: shoot it out, run it down with the truck, or hand the overseer a forged train order (needs Teel).
- **The first copy** (What the Wind Knows): ranch, Roundhouse, or both. Decides who stands on your wall at 4:10.
- **No. 6**: hold, send, or talk. Talking needs his name and the old dispatch book.

## Cast

Yard: Ticket (yardmaster), the Dealer (cards, rumours), Doc Imogen Vance (clinic car), Pilar Reyes (mechanic),
Deacon Shaw (front gate), Josefina "Jo" Baca (Palo Pinto scout). Temple: Mabel Tran (Wildflower Diner),
Cass Wheelock (driver), Amos Teel (freight clerk), Marshal Dell Rusk, Hollis Pike (radio repair), Lottie Greer (hotel).
Freed at Milepost 9: Ruth Teel and the convoy. One person arrives with each faction's first building.

## Writing rules

Dry, short, Texan without costume. People want something in every line. Jokes come from people being serious.
No speeches longer than three lines. No quest-giver voice. Nobody explains the plot to someone who already knows it.
No text, names or characters from the Fallout games.

## What each fight is made of

The lists are in `content/story/pages.json` under `raids`; the road and the camp are in `src/story/sites.gd`.

- Gandy: a mutant track hand. Heaves a fuel barrel (walk away from the ring, or shoot the barrel while it is over his head and it
  goes off on him), and slams the ground close to (jump). Moves in `src/actors/moves/gandy.gd`, the barrel in `keg.gd`.
- The Conductor carries a lantern, in his hand at the parley and on his belt in the fight.
- After the act the bell first brings stragglers, then the yard's own waves, growing for as long as anyone rings.

## Dressing

`content/story/sets.json` places small finished props, some of them only before or after something has happened: the convoy's
suitcases wait by the list of names and all but one are collected when the gang comes home. Nothing in it is solid.
Night light is in `src/story/night_yard.gd`; a lantern's worth of light follows whoever the player is close enough to talk to.
