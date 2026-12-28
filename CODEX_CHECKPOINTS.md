# North corridor · Waco Iron Exchange

Branch codex/brazos-dallas-north. Base 3660599a65dc09183296fa09883c452b69aa5ff5.
Ownership starts north of the Brazos. Leave the Temple grade, crossing,
travel markers, actors and settlement systems in their existing lanes.

The first stop is the existing Iron Exchange on northbound I-35, station
9515.43 m. The apron already supports a market. A stripped passenger coach
marks the salvage business from the highway. Three incoming cases sit by
the loading end and one stands across the aisle. All five placements use
two existing CC0 source models without rescaling. These are visual placements
with static collision. They add no loot or trading interactions.

- LS-7D2326D8E1, Tevy derelict-railcar v1, one coach, 62,394 triangles.
- LS-9C39454851, Tevy wooden-crate v1, four cases, 560 triangles each.

Rebuild the optional export using tools/waco_exchange/README.md.
The stock game remains unchanged without the export. Do not use prior
procedural replacement bundles. Native checks verify mounts, collision,
mapped surfaces, wheel elevations, stack support, the walk between
counters and a northbound vehicle pass. Clean verification passed 357/357
and strict save validation, with a navigation region edge warning.

Next review the market's original shelf and counter stock with licensed
source matches before extending the site. Recheck rear access, unloading
and performance on hardware. No Arc or mobile measurements are claimed.

The isolated game export also passed 357/357. Four Forward+ software
captures peaked at 774 calls and 1,647,911 primitives. No substitute models
or raw source assets are tracked. The coach has exterior collision only.
