# Act One: What's in the Tank

A 45 to 60 minute first act. `docs/WORLD_BIBLE.md` (on `main`) decides the lore; where this file and the bible disagree, the bible is right.

## Fixed by the World Bible

- The enemy is the Ironhide Horde, the Ironmongers of Dallas, led by **Overlord Hephaestus**. CALIX steers him and he does not know it.
- The Horde has trucks, hammers and slaves. **It has no trains.** Locomotive No. 6 belongs to the yard, for its reactor.
- The Horde wants the **tanker of FEV in the train shed**, to fill the Crucible and make more mutants.
- Hephaestus comes in person on day sixty. He is a voice in this act, not a body.

## The question the act asks

Who do you leave outside the gate?

## The story in ten lines

1. The Horde hit your convoy three miles short of Temple. Four of fifteen made the gate, through a dust storm.
2. Every raid lands on the minute the yard's gate changes over. Somebody has sold the watch list.
3. They want the tanker behind No. 6. It says FUEL OIL. Ticket painted that. It is FEV, bound for Dallas since the war.
4. The Crucible is nearly dry. Without that tanker Hephaestus cannot make another mutant.
5. Amos Teel, freight clerk in Temple, sells the list. The Horde has his daughter, Ruth.
6. The eleven are alive at Milepost 9, in chains, clearing wrecks off I-35 so a hauler can reach the tanker.
7. **The Tallyman**, who counts for Hephaestus and speaks for him, was Wendell Oakes, night watchman at this yard.
   Nineteen years ago he walked the last wagon in and Ticket shut the gate with him outside. The Crucible did the rest.
8. Only Ticket and Wendell knew what was in the tanker. That is how Hephaestus knows.
9. At 4:10 the hauler comes for it, with everything Hephaestus can spare.
10. Hold the yard, send the tanker north on No. 6 with the reactor open and burn it, or walk out and relieve Wendell of his watch.

## The first quarter hour

What a new player should be doing, minute by minute, and the situation that teaches each thing. "Bot" is when the scripted
player in `src/tests/opening_playthrough.gd` gets there: it reads at 15 characters a second, never explores and rarely misses,
so a person will take two or three times as long. The person column is a target, not a measurement.

| Beat | Learns by | Target | Bot |
| --- | --- | --- | --- |
| Title, four short pages (Esc skips) | | 0:00 | 0:00 |
| Walk to the front gate | moving, looking | 0:40 | 0:20 |
| Three ghouls at the gate, first shot | fire, aim, reload named when needed | 1:15 | 0:25 |
| Meet the quartermaster | talking; which convoy group you were | 2:15 | 0:45 |
| Locker beside him, tag on No. 6 | looting, reading | 3:15 | 1:32 |
| Clinic or freight | a choice that pays on the first night | 4:15 | 2:22 |
| Wake Randy with three circuitry | repair | 5:15 | 2:41 |
| Clear a plot and put something up | building | 6:30 | 2:52 |
| Wire the gate gun Randy hauled out | power | 8:00 | 3:06 |
| Tell Deacon to ring the bell | the raid is yours to call | 9:00 | 3:15 |
| The 6:40: people run for cover, dust, then raiders; the gate gun fires | defending | 9:00 to 12:00 | 3:15 |
| Aftermath: crates broken, people come out to mend them, the choice pays | | 12:00 | 3:48 |
| The waybill, the Dealer, Temple | the next question | 14:00 | 4:37 |

One objective at a time is on the glass until the waybill has been shown. The guidance lives in `src/story/opening.gd`.

## Beats

| Beat | Place | Player does | Minutes |
| --- | --- | --- | --- |
| Prologue: Dead Man's Throttle | turntable | cards, siren, three ghouls that followed the convoy in | 3 |
| Pilot Light (Ticket) | shed | reads the tag on No. 6, decides who gets the power | 5 |
| Put something up | a plot | first building, first faction | 4 |
| The 6:40 | yard | raid two, on the minute the gate changes | 4 |
| Weight of a Word (Dealer) | Temple | follows the punched waybill to the diner, the depot, the hotel; finds Teel | 9 |
| The 9:15 | yard | the first mutant raid; the Tallyman and Hephaestus speak | 5 |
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
- **Milepost 9**: shoot it out, run it down with the truck, or give the guards a forged release form over the call box (needs Teel).
- **The first copy** (What the Wind Knows): ranch, Roundhouse, or both. Decides who stands on your wall at 4:10.
- **The tanker**: hold it, burn it, or talk. Talking needs Wendell's name and his old watch book.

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

- Slagger (id `gandy`): a foundry hand. Heaves a fuel barrel (walk away from the ring, or shoot the barrel while it is over his head and it
  goes off on him), and slams the ground close to (jump). Moves in `src/actors/moves/gandy.gd`, the barrel in `keg.gd`.
- The Tallyman (id `conductor`) carries his watchman's lantern, in his hand at the parley and on his belt in the fight.
- After the act the bell first brings stragglers, then the yard's own waves, growing for as long as anyone rings.

## Dressing

`content/story/sets.json` places small finished props, some of them only before or after something has happened: the convoy's
suitcases wait by the list of names and all but one are collected when the gang comes home. Nothing in it is solid.
Night light is in `src/story/night_yard.gd`; a lantern's worth of light follows whoever the player is close enough to talk to.
