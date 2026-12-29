# Cover

From [The Level Design Book](https://book.leveldesignbook.com/process/combat/cover), licensed [CC BY-NC-SA 4.0](https://creativecommons.org/licenses/by-nc-sa/4.0/). Modified: images, quotations, unfinished notes and reading lists removed.

Shapes that block sightlines, offer protection in combat and stealth games

## **What is cover?Cover** is any object or structure that blocks a sightline or shields someone from attack.

If a game has projectiles and walls, then it also has cover. It's an almost unavoidable feature in combat games, as old as the genre itself.

However, cover implementation can vary from a simple arcade-like feel to a complex cover system with animation and scripting markup. Like any combat mechanic, the rest of the core game design can all affect how players actually use cover.

### A brief history of cover in games

*Space Invaders (1978)* has cover. But your time is better spent shooting, out of cover. Early first person shooters like *Doom (1993),* *Quake (1996),* and *Unreal (1998)* all feature this similar arcade-like focus on speedy shooting, where you sometimes take cover briefly before running and gunning again. Dodging is often a better strategy than standing still behind cover. Here, **cover is a maneuver**.

More "realistic" shooters like *Half-Life (1998)* and *Counter-Strike (1999)* have a faster time-to-kill and so crouching behind cover is essential, and you need less shooting time anyway. Here, **cover is a tactic** that slows down all combat. You shoot *from* cover, instead of *around* cover. *Halo (2001)* later used a regenerating shield mechanic to stabilize this duck-and-cover rhythm further, directly rewarding the player for taking cover.

In early 3D third person action games like *Metal Gear Solid (1998)* characters can hug walls or crouch behind crates. Here, taking cover becomes more of a distinct action / mode that characters enter into. This marks the beginnings of a cover system, though used more for stealth instead of combat.

The somewhat obscure *Kill Switch (2003)* is the first generally recognized **cover shooter** with its formalized **cover system**, a mechanic where characters can dynamically snap to cover, posing their body and hitboxes to the cover geometry. *Gears of War (2006)* later popularized the cover system to define the modern cover shooter genre as we know it today, now common in series like The Last of Us, The Division, and Uncharted.

### Cover is movement

The function of cover will depend on how players move around it / with it / through it.

* **Cover as maneuver**, briefly stand behind an obstacle when you're not running and gunning, in fast-paced games with arcade feel. Occasional use for mob management. *Moving **around** cover.*
* **Cover as tactic,** a general strategy where you regularly duck and cover, in realistic action games especially "gritty" 2000s shooters. Slows down otherwise rapid time-to-kill. *Moving **with** cover.*
* **Cover as system**, an integral mechanic where being in-cover is a distinct state, in third-person cover shooters with body awareness. Cover is the default combat mode. *Moving **through** cover.*

## Cover design

After the core combat and cover implementation is decided, level designers usually focus on just two aspects of cover design:

* **cover shape**: geometry of an individual cover object, usually a wall or a box-like shape.
* **cover placement**: overall layout of cover shapes in an arena or encounter.

## Cover shapes

Cover can take on a variety of shapes and functions. Sometimes cover is a distinct object, sometimes it is more like a general feature of a landscape.

* Primary aspects: **Height**, **Width**, **Solidity**, and **Facing**.
* Secondary aspects: **Verticality**, **Corners**, **Permanence**, and **Authorship**.

### Height (Half / Low vs. Full / Tall)

You can shoot over or jump over waist-height tables, but taking cover requires staying down and close.

Tall cover protects against elevated attackers but standing / sidestepping out can expose more.

### **Width** (Narrow vs. Wide)

Shallow narrow cover can leave you exposed, while deep wide cover provides reliable protection.

**Exposure** is useful to weaken NPC positions, make somewhere more dangerous, or encourage more movement.

### **Solidity** (Soft vs. Hard)

NPCs ignore you in non-solid soft cover like bushes or tall grass, but PvP is less generous.

**Softness varies.** Energy shields / bulletproof windows block bullets but not sight; grates block movement but not bullets; Counter-Strike has bullet penetration ("wall banging").

### **Facing** (Directional vs. Freestanding)

Directional cover leaves blind spots for attackers to **flank** or defending teammates to cover you, good for a frontline.

Free standing cover often leads to "ring around the rosie" dances, circling in duels, better for a climactic last stand. See Angled movement.

### **Verticality** (Trench vs. Elevation)

It feels good to clear a trench of NPCs, but usually feels bad yourself to get pinned down by a sniper or turret.

Elevation gives a stronger height advantage depending on **angle of attack.** See also Flow: Verticality.

### **Corners** (Sharp vs. Round)

Sharp "blind corners" (90+ degrees) protect you even up close.

Rounded corners leave you more exposed depending on the **curvature**. Longer curves are harder to hide behind. See also Angled movement.

### **Permanence** (Dynamic vs. Static)

Most cover is permanent and static, but **breakables** give temporary semi-hard cover like in F.E.A.R or Dark Souls.

**Moving cover** (especially half cover) should move slow (a payload cart) or be huge (a long train) or else it's hard to use.

### **Authorship** (Designer vs. Player)

Fortnite lets you **build** hard cover; Counter-Strike has **utility** (smoke grenades) to create soft cover. These games' maps have less developer authored cover because players fill-in open space with their own cover.

## Cover construction

### Cover metrics

     *For more on general level design measurements, see* *Metrics**.*

**Cover metrics** are specific sizes and measurements to standardize cover objects.

Consistent cover is useful for combat games that want to avoid ambiguity, or any action game with a cover system / body awareness animations that need to make assumptions about cover shapes.

For Uncharted 4, Naughty Dog designers made sure all their cover objects and wall heights conformed to three height ranges:

* *High cover.* Standing head height object, 1.75 or more meters.
* *Low cover.* Standing waist height object, 1.0-1.25 meters.
* *Not cover.* Knee-height object at 0.5 meters or less

In contrast, **fuzzy cover** is a cover object that feels ambiguous or inconsistent.

In the brutal unfair action RPG Dark Souls, sometimes you think you're safely protected behind cover but then you suddenly get one-shot killed anyway. Or consider a military sim shooter like ARMA, where you can actively control your stance in detail, dynamically adjusting pose and leaning to conform to cover, requiring mastery in a serious mil-sim way.

So it all depends on your experience design goals. What do you want your cover to do? What are your mechanics? Are you making an Uncharted, a Dark Souls, an ARMA, or something else entirely?

### Cover scripting

The simplest cover implementations don't need special scripting. You build a wall or place a crate and the cover is ready for use.

More complex cover implementations need some scripting markup to help NPC AI use cover. Half-Life used **nodes**, possible fighting positions hand-placed by level designers. Half-Life 2 and Gears of War 1 implemented several types of specialized **cover nodes,** to signal the correct character animations to use for the cover system.

Most games today would automate some or all of this cover markup process:

* Modular workflow: reuse hand-authored cover markup by reusing tiles or prefabs.
* Baking workflow: automatically detect and bake cover markup, related to a navigation mesh ("navmesh") baking pass. Allow hand-authored overrides for edge cases.

     *For more on NPC AI and nodes, see* *Scripting: Navigation**.*

## Cover placement

Different games needs different cover layouts.

* **Genres** like third person stealth have different cover needs vs. a first person shooter.
  * In stealth: cover is a player tool to manage enemies, information, and visibility.
  * In combat: all of the above, but also, cover is hard protection from enemy fire.
* **Mechanics** strongly affect cover layout.
  * Depending on damage systems / friendly fire, larger enemies can act as moving cover.
* **Multiplayer** maps use cover as part of map balance, but single player levels can have "unfair" cover tailored for specific encounters and player paths.

Consider these cover layouts for a stealth game (above left) and for a shooter (above right):

| Stealth cover layout              | Cover shooter layout                          |
| --------------------------------- | --------------------------------------------- |
| Enemies begin exposed and unaware | Enemies begin unexposed, behind cover         |
| Enemies control middle            | Middle is "no man's land"                     |
| Rushing through = no cover        | Rushing through = some cover, viable          |
| Side path is critical path        | Optional side path for observant players      |
| Side path has vulnerable gaps     | Side path offers zero vulnerability as reward |

Imagine swapping these layouts. They could work OK, but players would behave differently.

If we played the stealth layout in a shooter, the player might headshot the defenseless enemies on sight and ignore the cover entirely. If we played the shooter layout in a stealth game, beginner players may fail to notice the guards hidden behind cover -- or if the guards were noticeable then the protected side paths would feel obvious and easy, like for a tutorial or the start of a mission.

This hints at the difficulty of level design for combat-stealth games. Ideally, all cover placement must support two very different play styles / game states.

### **Less cover is better**

Often **less cover is better**. Cover blocks sightlines, which prevents players from noticing what's happening. Defense feels meaningless if you don't know what to defend against.

* In a single player encounter, enemy cover should usually leave NPCs somewhat exposed somehow, or else the player won't notice them.
* Too many wide tall cover objects can create confusing maze-like flow and wayfinding, which is usually bad for most action games.

For Gears of War, Epic Games designers argued **"in general, low cover is better than tall cover"** in a multiplayer cover shooter context:

Gridlock is a team multiplayer map for the cover shooter Gears of War. It's the most influential map in the series, and the only map that has been in almost every sequel.

Epic Games attributes its success to its open spaces and usage of low cover:

### Angled movement

Cover depends on **angles** -- the combatants' sightlines as they rotate around corners.

To visualize the angles, imagine the edge of the corner as the central **axis** / **pivot**. As you rotate around the corner, your view angle gradually gets wider -- but so does your possible exposure.

Real-life militaries and police call this **"slicing the pie"**: sidestepping around a corner, gradually accumulating more sightline "slices" of a room until you've cleared all angles.

**Directional cover** limits possible angles (how much "pie" you can have) while **freestanding cover** supports multiple angles (360 degrees of pie!) but that also means you have to choose which angles to defend against.

For example, in Counter-Strike on Dust2's B site, both directional and freestanding cover have different vulnerability:

Even if you're not playing a military shooter, you're still probably strafing around corners in a similar way, limiting your exposure as you clear the corner.

Note how rounded corners or curved hallways would leave fewer angles to hide.

## Against cover

Sometimes ~~**less**~~ ***no cover is better.**

In a tutorial or boss fight, you may prefer a very simple flat open arena design to teach the player clearly, or to keep focus on the setpiece or story moment. Cover blocks sightlines, *which can be bad* when you want the player to notice or track something.

Sometimes it's best to keep an area "empty" and open, to allow for more player expression or systems to fill-in. Like a Fortnite map provides plenty of empty space for players to build their own cover.

Or consider Counter-Strike's Dust2 map:

### Cover boxes

Repetitive standardized cover can lead to a **cover box** feel -- spaces that feel strangely artificial with numerous conveniently-spaced consistently-sized rectangular objects.

If you don't mind levels feeling "videogame-y" then this often isn't a problem.

But arguably for a game like The Last Of Us which trades on immersive cinematic realism, then it can feel jarring or even patronizing when a place suddenly feels like a film set / arena waiting to swarm the player. Or maybe it's charmingly videogame-y?

## To review\...

**Cover** is anything that blocks sightlines / attacks, usually in a combat or stealth context.

**Cover is movement**, which differs with core game design. Most arcade games are about moving *around* cover, more realistic games are about moving *with* cover, while cover shooters require moving *through* cover. **Emphasizing more cover = usually slows down combat.Cover shapes** vary with Height *(half vs. full),* Width *(wide vs. narrow),* Solidity *(soft vs. hard),* and Facing *(directional vs. freestanding).* You can also consider Verticality *(trench vs. elevation),* Corners *(sharp vs. round),* Permanence *(dynamic vs. static),* and Authorship *(designer vs. player).*

Use **cover metrics** if you need consistent cover shapes. **Cover systems** often need consistent shapes. But sometimes **fuzzy cover** is fun too.

**Cover placement** depends on mechanics and player experience goals. A stealth game will need a different cover layout from a cover shooter, or even two stealth games may differ a lot. **Less cover is better** usually. The overall strength of a cover placement depends on **angled movement.Sometimes no cover is best.** Open space enables more focus on a tutorial, boss, setpiece, or player-authored cover.

## Now what?

* For a single player level, cover factors into encounter design.
* For a multiplayer map, cover is part of map balance.
