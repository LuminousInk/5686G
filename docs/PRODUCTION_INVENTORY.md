# Lone Star — current production inventory and gaps
Source inventory at exact combined review commit 3b1c7e34e3f2ddfd37dcddaba8afa33dc0e78343; current playable owner preview Campaign V3 separately exported. Counts distinguish source definitions and actual model availability.

| System | Quantity | Basis |
|---|---:|---|
| Story cast | 41 entries / 33 distinct display names | content/story/cast.json |
| Configured humanoid appearance slots | 23 | content/characters/people.json, not 23 verified rigs |
| Region NPC placements | 23 / 17 distinct tags | indexed zone objects, may overlap cast |
| Enemy definitions | 14 / 5 categories | content/enemies/enemies.json |
| Defense waves | 6 / 44 planned spawns | content/enemies/roundhouse_waves.json |
| Player weapon definitions | 5 | Ember, Rattler, Sundog, Arcwell, Zenith |
| Weapon upgrade types | 4 | src/gameplay/armory.gd |
| Vehicles | 1 playable truck / 3 enemy designs | content/vehicles |
| Vehicle mods | 8 | content/vehicles/vehicle_mods.json |
| Mapped sectors | 21 | sector index |
| Authored region placements | 720 | unique instance IDs in 21 sector manifests, all have fallback geometry |
| Story quests | 10 / 73 stages / 67 transitions | content/story/quests.json, before additive Randy recovery port |
| Dialogue | 21 story scripts, 422 speaker lines, 240 choices | count lines matching speaker: text and player choice prefix; not recorded voiceover |
| Ambient barks and story cues | 105 barks, 26 spoken cues | cast.barks and pages.speaker |
| Animation roles | 21 | requested labels, not real clips per NPC |
| Source archive bindings | 275 / 1,345 reference IDs | content/assets/archive_manifest.json, ready list empty in tracked source |
| Godot addons | 11 wired | docs/GODOT_RESOURCE_STATUS.md |

21 regional sectors from Brazos outward; 7,634 additional procedural city site records are separate planning instances, not concurrently drawn buildings. 149 distinct requested mesh paths currently absent from tracked Git. The private V3 export contains 645 region placement rows, 89 forecourt model files, distinct actual AER9, hands, Randy, Quartermaster, 21 upgraded rail wall units and multiple source props. Actual verified native preview is not a complete public asset distribution. Actual source V3/V4 work remains preserved in the private asset archive.

Priority:
1. Real distinct enemy and allied humanoid appearance/animation coverage; verified assets and role-specific clips, not placeholder visual substitutions.
2. Expand genuinely modeled usable weapon and drivable vehicle options.
3. Replace existing authored region placeholders in coherent scenes, especially near Brazos and Temple.
4. Add meaningful Act II onward/faction scenes and quests after the opening and source integration.
5. Actual device/mobile performance, durable browser save, and Windows extension startup.

All work remains under controlled integration review; keep source, model packages and license/credits together.

Historical Field Lab asset manifest (separate owner-private archive): 108 unique source entries comprising 79 character/creature/costume, 18 fictional weapon-art, 11 vehicles. Verified owner delivery 105 total (77/18/10). 54 character entries list 230 named clips combined; 35 ARC costume entries share Watch/March. A directly inspected exact-hash subset of 31 local source GLBs includes nine NPC (five skinned with clips, three skinned without clips, one rigid), fourteen art and eight rigid vehicle models. This is a library inventory, not the current game roster.
