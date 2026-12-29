---
name: level-design
description: Lay out, block out and light playable spaces. Use when adding or reworking a town, interior, combat space, road stop or terrain route.
---

# Level design

Adapted from [The Level Design Book](https://book.leveldesignbook.com/) and licensed, like the chapters in `book/`, under [CC BY-NC-SA 4.0](https://creativecommons.org/licenses/by-nc-sa/4.0/). It is reference text and never ships in the game.

Open only the chapter that answers the question in front of you. The chapters are general advice. The world bible, the owner's yard map and the running game win any disagreement.

| Question | Chapter in `book/` |
| --- | --- |
| How does a town or site fit together? | [layout](book/layout.md), [circulation](book/circulation.md), [typology](book/typology.md) |
| How do I rough it out before art? | [blockout](book/blockout.md), [massing](book/massing.md) |
| Does it feel too big, small or slow? | [metrics](book/metrics.md), [flow](book/flow.md), [verticality](book/verticality.md) |
| How does a fight start and move? | [encounter](book/encounter.md), [cover](book/cover.md), [enemy](book/enemy.md) |
| Will players find their way? | [wayfinding](book/wayfinding.md), [composition](book/composition.md) |
| How should hills, cuts and paths run? | [landscape](book/landscape.md) |
| What happens in what order? | [pacing](book/pacing.md), [critical-path](book/critical-path.md), [gates](book/gates.md) |
| How do I light it, or light it at night? | [lighting](book/lighting.md), [darkness](book/darkness.md) |
| How does the place tell its story? | [storytelling](book/storytelling.md), [environment-art](book/environment-art.md) |
| Doors, frame time, player tests | [doors](book/doors.md), [optimization](book/optimization.md), [playtesting](book/playtesting.md) |

## Lone Star measurements

One unit is one metre. Player values come from `src/gameplay/fps_controller.gd`; if they differ, the code is right.

| Thing | Value |
| --- | --- |
| Player | 0.64 wide, 1.8 tall, eyes at 1.65 |
| Speed | walk 4.5 m/s, sprint 7 m/s, so 100 m is about 22 s or 14 s |
| Step up | 0.35, or 0.62 in the home yard |
| Jump | about 1.0 high |
| Tightest hall | 1.3 by the book's rule of twice the player's width; start at 2.0 |
| Low cover, high cover, not cover | 1.0 to 1.25, 1.75 or more, 0.5 or less |
| Enemy sight | 26 to 50 by type, in `content/enemies/enemies.json` |

The player has no crouch or cover system. Low cover hides nobody standing, so it slows and shapes a fight; high cover is what breaks a line of sight.

## What good looks like here

- **Entrances:** the player can read a fight before it starts, from a rise, an overpass or a gap in a wall. If the best plan is to shoot from the doorway, the space has failed.
- **Cover:** use wrecks, freight, walls and ground that belong there. Fewer pieces with clear views beat a field of matching boxes. The Horde brings brutes that break positions, so leave somewhere to move to.
- **Finding the way:** each place has one landmark that can be seen from the road approaching it. Light and ground lead to the door. Markers are the last resort.
- **Road pacing:** follow a hard stop with quiet road and a view. Sites get smaller and denser toward their centre.
- **Terrain:** old paths bend with the land. Straight and level means railway or interstate.
- **Night:** keep it readable. Contrast, silhouettes and a few warm lamps make it dark, not a black screen.
- **Story:** a room shows one thing that happened there. The Ironhide Horde leaves slag, chain and stripped iron. It has trucks and no trains.

## Fixed

Keep the home yard's layout: shed, turntable plaza, six building plots, the ring of rail cars and containers, and its entrances with the boxcar gate. The project owner drew that boundary. Dressing and lighting inside it are open.

## Done means

The space has been walked and driven in the running game, not only rendered. A first-time path from entrance to goal works without a marker, enemies can path to the player, nothing traps the player or the truck, and frame time was measured in the busiest view. Fix what those show before handing over. You do not need approval between blockout, playtest and fixes.
