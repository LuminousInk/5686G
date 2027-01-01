# Story / dialogue / NPC identity

Owns authored lines, companions, quests, faction affinities, story-state transitions, player choice and narrative NPC identity. Starts with the relevant row in `content/story/`, `content/dialogue/` or `content/characters/` and its `src/story/` / `src/first_watch/play/` handler. Follow the actual dialogue/quest schema and nearest native scenario; do not open all 25 world placements or archived character catalogs.

Boundary: NPC identity, quest predicates and authored text belong here; skeletons, motion, weapon/AI behaviors and combat responses belong to **hard**. New location/actor placements require world owner to verify physical anchors. `src/core/quest_engine.gd` and `src/core/save_manager.gd` are shared contracts. Preserve quest/save IDs, existing characters, rewards and prior valid saves; prove ordinary interaction and save/reload without pre-forcing story flags. Optional missing model must not silently become another character.
