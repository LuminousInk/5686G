# World / geography

Owns terrain layout, roads, rail, streaming locations, towns, regional props and collision placement. Does not own weapon behavior, dialogue, combat balancing or global render policy.

Start with the exact zone or city identifier and its `content/zones/` or `content/towns/` file, the matching `src/world/` layout/streamer, and the closest location test. Use `src/world/corridor.gd`, `src/world/corridor_streamer.gd` and `src/world/asset_tag_resolver.gd` for regional lifecycle only when relevant. Read the world bible or full city atlas only if the assignment genuinely affects regional lore; otherwise query one location/asset ID. Separate authored placement from runtime loaded visibility and collision. Missing optional source art must not be misrepresented as verified original art.

Boundary: placement/geometry belongs here; material/rendering changes cross into **soft**; interactive quest or encounter contracts cross into **story/hard**. Preserve `res://` paths, UIDs, map origins, reused assets and actual colliders. For current source evidence use exact native role gates and fresh regional render, not historical screenshots.
