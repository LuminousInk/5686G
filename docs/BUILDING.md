# Building, plots and Temple

Moved unchanged from the README on 2027-01-01. These notes preserve the original Claude branch feature documentation. They do not claim that every feature has passed the current integrated QA.

Use `tools/beta/START-HERE.txt` for current keyboard and mouse controls: Escape opens Pause, Tab opens the Field Pad, N opens the atlas, B opens building mode, and the contextual interaction uses E. Touch controls depend on the active renderer/UI profile.

## Building

| Action | Keyboard and mouse | Touch |
| --- | --- | --- |
| Choose a category or piece | 1 to 4, wheel or arrow keys | Tap or swipe the bar |
| Place, or do what the tool does | Click | The large button |
| Turn | Q and E, or Shift and wheel | TURN L and TURN R |
| Hold the piece nearer or further | Ctrl and wheel, Page Up and Page Down | NEAR and FAR |
| Switch between snapping and free placement | T | FREE or SNAP |
| Edit placed pieces | Right click or 5, then click to move, C store, X scrap, F repair | EDIT |
| Wire | Y | WIRE |
| Undo, up to eight steps | Z | UNDO |
| Leave a tool, then build mode | Escape | BACK, DONE |

One module is 2 m wide. Floors, walls, roofs, stairs, fences and doors offer each other sockets. Free pieces turn in steps of 15 degrees. A piece stands when a chain of touching structure reaches the ground, and loose items need the ground or a deck under them. Whatever loses its footing goes into the workshop stock, which is free to place again. Scrap returns half the price, less for damage. A settlement holds 120 pieces. E opens doors and rests in a bed once between waves. A powered water pump adds two water for every wave held.

Models load from `src/archive/build/<id>.gltf`. Plain boxes of the same size stand in when they are missing. Sizes and sockets live in `src/gameplay/build_book.gd`, prices in `content/buildings/settlement_pieces.json`. On the phone renderer walls, roofs and foundations swap to `<id>_far.gltf` past 18 m and cast their shadow from it. Plain walls take turns at three patchworks by position. `tools/asset-pipeline/build_scrap_kit.py` builds all of them.

Undo is cleared as soon as an attacker damages a piece, and refuses while something stands where a piece would return. A wave won at the wheel is saved when the driver gets out.

## Plots and Temple

BUILD (B) opens the yard map. Tap a plot or press 1 to 6 (0 for the powerhouse), clear it, and choose a building; `content/buildings/plots.json` holds all of them, their three tiers, costs, bonuses, power and garrisons. There are four outdoor plots round the turntable and two endgame ones in the train shed. Start with the powerhouse: the power it makes opens more plots and higher tiers, and buildings without power stand idle. The outer wall goes up the same way, though it does not begin as one: abandoned cars stand on old sidings to the south and west, containers lie in loose stacks by the east and west gates, and two buildings fill the north-west corner. The main way in is a wide front corridor facing the shed, with smaller gates east and west and a boxcar to climb through on the Dallas line. Upgrades add boards and stairs, then battlements, then gun posts. Buildings left on auto improve themselves after each raid held. BY HAND keeps the older piece-by-piece building. `docs/BUILDING_CATALOGUE.md` lists everything and how to deliver art; what stands there now is stand-in shapes.

Temple lies between the yard gate and I-35, planned in `content/towns/temple.json`. To make its models: `python3 tools/asset-pipeline/fetch_temple.py KITS` then `python3 tools/asset-pipeline/bake_temple.py KITS src/archive/temple`; props are reduced separately with `reduce_props.py` in Blender. Without them the town is plain blocks.
