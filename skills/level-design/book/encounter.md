# Encounter

From [The Level Design Book](https://book.leveldesignbook.com/process/combat/encounter), licensed [CC BY-NC-SA 4.0](https://creativecommons.org/licenses/by-nc-sa/4.0/). Modified: images, quotations, unfinished notes and reading lists removed.

Continuous sequence of open-ended challenges; usually in combat with NPCs

## What is an encounter?

An **encounter** is a *sequence* of *systemic* challenges that support a *variety* of player *tactics.*

* ***sequence:*** there can be multiple beats / waves / challenges in a row
* ***systemic:*** using a repeated design language of game elements
* ***variety:*** ideally, not just one specific solution or best strategy
* ***tactics:*** improvised short-term play style / behavior

Many games approach challenge and conflict in a non-violent way in the form of puzzles, dialogues, or mini-games. But in level design culture, "encounter" generally means **asingle player or PvE (player vs enemy) fight / battle in an action game, shooter, or RPG.**

## Combat story

Encounters are all about pacing. What happens and when, and how does the encounter react to the player?

You can think of it like a story, but plotted through combat -- a **combatstory** with beginning, middle, and end:

* ***Beginning, before** the fight:*
  * Are enemies already in battle, or unaware, or en route?
  * Does player choose when to enter the fight?
  * Does player know layout and enemy composition already?
* ***Middle, during** the fight:*
  * Short or long? How many waves or stages?
  * Any scripted events that affect the fight?
  * Any specific routes or strategies to highlight?
* ***Ending, after** the fight:*
  * How will the player know when the battle is over?
  * Are there multiple possible outcomes?

Good encounter design helps player understand what's happening, enough to tell a coherent story with clear cause and effect.

In the video clip above from documentary Jackie Chan: My Stunts (1999), Jackie Chan directs a fight scene for the film Rush Hour (1998). Chan emphasizes a logic to every actor's movements; so when both he and Chris Tucker's actions play off each other, it signifies a climax in their characters' partnership. Don't be like dumb Brett Ratner and repeatedly ask dumb questions about the gun prop *(Ratner: "But is this your gun?")* because the gun isn't the point! *(Chan: "I don't care.")* The gun is just a tool to help the audience follow the fight.

Encounter design is about using movement, posture, and action to tell a story. However, the telling is more important than the specific story itself.

     *For more on general storytelling / rhythm in level design, see* *Pacing**.*

### Footholds

For single player action shooters with an emphasis on cover, give the player an opportunity to survey the arena before the fight actually begins. They need time to look around where to fight from, predict where enemies will fight from, and create an escape plan in case the fight turns against them.

If you don't help the player understand the layout, then the player will just fight unimaginatively from the doorway without committing. Your arena design will go unused, and the player will blame the game for offering so little information and incentive to use the arena.

How do we entice the player to move into the arena, understand the layout, and then engage enemies? Andrew Yoder calls this "the door problem of combat design."

There are several ways to give the player a chance to find their foothold:

#### METHOD 1: Player ambushes enemies

**Begin the encounter with enemies unaware of the player's presence,** visually exposed from the arena entrance. This allows the player some time to form a plan, and attack when they are ready.

Although the player will likely eliminate the exposed unaware enemies very easily at first, you can just hide or spawn more enemies around the corner, and bring in these reinforcements when the fight begins.

This pattern is common in open world games, or any large landscape dotted with enemy outposts. It fits with the genre's aesthetic to promote freedom of movement.

#### METHOD 2: Enemies ambush player

**Begin the encounter with no enemies,** so the player will wander into the middle of the arena. Once they pass some sort of midfield threshold, trigger enemies and begin the fight. Optionally, place some items and resources in the middle as "bait."

Experienced players will likely understand this as a clear trap, and become especially suspicious if the empty room is structured like an arena, or if the bait is offered freely with no apparent cost or danger.

Note that the surprise quickly loses its luster after the player's first attempt. Avoid making enemy ambushes very difficult, because the repeated deaths and trial-and-error gameplay, combined with the player's lack of control over the ambush, may feel grating or unfair.

This pattern is common in classical shooters and horror games. Players more readily accept the contrivance when it is in service of shocking them.

#### METHOD 3: Vista with one-way entrance

**Begin the encounter with unaware yet unattackable enemies**, **observable from a vista** (high vantage point) but separated by an unbreakable window or long distance out of attack range. The player can collect information, form a plan, and begin the fight when they wish.

Optionally, force the player to enter the arena via one-way entrance, with a short vertical drop or airlock door closing behind them. This way there is minimal opportunity to surprise the enemy or cheese the fight. Once the player drops down into the arena, they are committed. The closest thing to a "fair fight."

If playtesters don't make use of the vista, try: (a) placing resources at the vista, (b) make smoother flow into the vista, (c) obstruct flow to the arena entrance and obfuscate the entrance at first (eg. with a U-turn typology), or (d) all of the above.

This pattern is common for boss fights or any big climactic set piece encounter. Forcing the player to stop at a purpose-built vista is a strong design gesture that warns the player: don't be thoughtless, be prepared.

## Enemy palette

     *For more on using different enemy types, see* *Enemy design**.*

The **enemy palette** is the specific selection of enemy types for an encounter.

**Most of the time, use only a few enemy types at once.** Using too many enemy types is like making a movie with too many characters, or cooking a dish with too many different flavors. It lacks focus and it won't be clear what is happening. Simpler is usually better.

Yes, big messy chaotic battles can be useful and exciting too. However, keep in mind that any experienced player will start sorting through the chaos -- solving for one enemy type in isolation, a small chunk of the battle, while ignoring the rest of the encounter.

| # of Enemy Types | Function | Effect on Player |
| --- | --- | --- |
| 1 | Tutorial, rest | At first, focus on a specific type in isolation. Afterwards, it's simple / comfortable, a rest. |
| 2 | "Regular" | 2 enemy types work together in an interesting way, a relationship. |
| 3 | Complex | It's hard to deal with 3 relationships at once. And in video games too. |
| 4 | Brawl | To keep it readable, make two factions fight each other in a 2v2. |
| 5+ | Slaughter | Chaotic free for all. Exciting at first, but player inevitably focuses on a small subset. |

## Player personas

     *For more on classifying and studying players, see* *Player personas**.*

A **player persona** is a player's overall long term behavior, motivations, and play style. It's like the player's personality, their "main", their "build", their favorite weapon. It generally doesn't change. Some examples:

* *platformers* might have runners, jumpers, gliders, swimmers
* *shooters* have snipers, shotgunners, "spray and pray", campers
* *open world games* might have explorers, fighters, drivers, collectors
* *strategy games* might have rushers, turtlers, expansionists
* all games have completionists, speedrunners, lore hunters, streamers, newbs, etc.

However, with strong prompting, you can change player behavior for the short term, and ideally that influences their overall long term persona. Some examples:

* **Encourage an under-used mechanic:** Players aren't using the gravity gun? Starve the player of ammo for all their other weapons, place physics props everywhere, and use numerous slow moving enemies. (Ravenholm in Half-Life 2)
* **Discourage an over-used mechanic:** Players are climbing too much, and see every traversal encounter as a climbing problem? Add permanent rain to discourage climbing. (Zora's Domain in Breath of the Wild)

**Every project needs to define its own personas.** Then for each encounter, decide which personas / strategies you will support and how.

*EXAMPLE: in the sci-fi RPG Cyberpunk 2077, players can specialize in hacking skills. Therefore, every encounter must support "hackers" with multiple hackable objects in every arena. Some encounters might make use of hackable robot enemies, while others may rely on hackable cameras and turrets. But there's usually always something for a hacker to use.*

## Example: combat bosses in God of War (2018)

Throughout the third person action game God of War (2018), the player can try to defeat 9 optional bosses called "Valkyries". All the valkyries share similar character art, animations, and move sets, but use these moves in different orders under different conditions, making effective reuse of the same assets while building combat variation.

The player unlocks a boss by progressing through the game and unlocking areas, thus implying an order but not forcing the player to fight them in order. The first three were specifically intended as loose tutorials for players to recognize tells and telegraphs, though sometimes the designers exploit this suggested order by mixing up prior patterns to force the player to relearn new timings.

Former Sony combat designer Jason de Heras detailed the combat design on Twitter:

## Example: stealth boss in Dishonored

In the stealth first person game Dishonored, mission 7 "The Flooded District", the player faces a boss NPC. They can sneak past the boss undetected or attempt to fight the boss. Arkane Studios level designer Dana Nightingale commented on her design documents for the encounter:

Nightingale's original design documents (below) outline clear design goals for the encounter to justify the unusually closed-off arena layout. Additionally, because Dishonored is an "immersive sim" RPG game with many different player abilities, she uses a flowchart format to imagine different player strategies and how the encounter scripting should handle edge cases gracefully. However, as she points out, it is quite a lot to read; writing too much detail into a design brief does not necessarily improve planning or design.

example stealth no-alert "ghost" playthrough of the boss encounter; does it accomplish Nightingale's goals? how does it differ from the initial design pitch?
