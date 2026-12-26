# FALLOUT: LONE STAR — WORLD LOCATIONS & MAP MASTERPLAN

**Source of Truth:** `docs/WORLD_BIBLE.md`
**Target Stack:** Godot 4.6 (`Forward+`, Vulkan, Jolt Physics, `AgX`, pure GDScript)
**Map Footprint:** `14 × 5 km` (`1 : 28.95` compressed scale, tilted `23°` east of grid north, centered on **Brazos Boneyard `0, 0`**)
**Hardware & CI Budget:** Intel Arc A750 (`<= 6.0 GB` VRAM, `<= 2,000` draw calls, `<= 4.5M` visible tris), Linux `x86_64` headless CI (`bash tools/verify.sh` exit `0`)
**Art Strategy:** **Tagged Greybox Blockout + Live Archive Resolution.** Every location, prop, landmark, and NPC uses clean, collision-ready greybox geometry tagged with `asset_tag` and `mesh_path` hooks pointing to `content/assets/archive_manifest.json` (`Lone-Star-Asset-Archive`). If a real `.glb` exists in the archive, the world loader mounts it automatically; if pending, it renders the tagged greybox placeholder with zero broken references.

---

## 1. GREYBOX-TO-ARCHIVE ASSET TAGGING CONTRACT

Every placed structure, landmark, vehicle wreck, and prop in `content/zones/` and `src/world/` MUST follow this schema so real `.glb` assets swap in later with zero scene refactoring:

```json
{
  "id": "nukees_beaver_sign_01",
  "asset_tag": "landmark.nukees_beaver_sign",
  "mesh_path": "res://src/assets/landmarks/nukees_beaver_sign.glb",
  "archive_key": "landmarks/nukees_beaver_sign",
  "transform": { "pos": [-713.0, 0.0, -3533.0], "rot_y": 15.0, "scale": [1.0, 1.0, 1.0] },
  "fallback_greybox": {
    "shape": "box",
    "size": [4.0, 18.0, 2.0],
    "color": "#d4a017",
    "label": "NUKEES_BEAVER_SIGN_60FT"
  },
  "collision": "static_box"
}
```

### Resolver Rules (`src/world/asset_tag_resolver.gd`)
1. Check `mesh_path` on disk; if missing, check `content/assets/archive_manifest.json` by `archive_key` / `asset_tag`.
2. If a verified `.glb` is found, instantiate it inside `VisualRoot` (`+Z` forward, `180°` Y-flip for characters, `visibility_range` LODs applied).
3. If not yet in the archive, build the `fallback_greybox` primitive with its `collision` shape, assign a matte biome-coded material, and attach metadata (`node.set_meta("asset_tag", ...)` and `node.set_meta("placeholder_pending", true)`).
4. Export a live inventory report (`docs/PENDING_ASSET_TAGS.md`) listing every unique `asset_tag` currently resolved vs. pending so Dot and Tripo can burn down the list systematically.

---

## 2. CORRIDOR BACKBONE & 6 BIOME ZONES

### Primary Road Network (`godot-road-generator` + `Terrain3D`)
* **I-35 Main Spine:** Continuous north–south highway from **San Antone** (`-824, +7559`) through **New Austin** (`+63, +3376`), **Brazos Boneyard / Temple** (`0, 0`), **Waco Bridge** (`-56, -1943`), and **Hillsboro Split** (`-713, -3533`) into **Dallas / Dealey Crater** (`-993, -6619`).
* **SH-130 High-Speed Bypass:** Eastern loop splitting near San Marcos/Lockhart, passing **Circuit of the Americas** (`+582, +3743`) and **Wattz Taylor Mega-Fab** (`+561, +1914`), rejoining I-35 north of Georgetown.
* **Major Western & Eastern Spurs:**
  * **NW Spur:** Hillsboro Split → **Fort Worth Stockyards** (`-2609, -5958`) & **Comanche Peak / Paluxy Deathclaw Canyons** (`-3158, -3672`).
  * **SE Spur:** Lockhart / Luling → **Poseidon Energy Refinery** (`+1460, +7002`).
  * **SW Valley Spur:** San Marcos / Gruene → **Vault 25 / Canyon Dam (Eden)** (`-722, +5409`).

### 6 Biome Atmosphere & Weather Volumes (`src/world/biome_director.gd`)
Each biome is a spatial region volume smoothly blending `WorldEnvironment` fog, sky tint, ambient audio, and hazard ticks:
1. **The Central Iron Belt** (`Z: -2400 to +1500`): Warm ochre golden-hour dust, occasional haboob sandstorm trigger.
2. **The Glowing Metroplex** (`Z: -5200 to -6800`): Near-permanent emerald-green radstorm fog, rad-tick hazard zones, ash particles.
3. **The Fallout Stockyards & Chalk Basin** (`X: -3400 to -1500, Z: -6100 to -3000`): Amber-olive overcast, neon point-lights in Stockyards, high-rad zones near Carswell Crater & Comanche Peak.
4. **The Brazos Scorch** (`X: +800 to +1500, Z: +4600 to +7200`): Burnt-ochre chemical smog, dark oil-stained ground tint, orange flare-stack light pillars.
5. **The Crimson Hollow** (`X: -1100 to +100, Z: +4900 to +6300`): Humid valley mist, crimson canopy shade, red spore particles, clean water springs.
6. **The Balcones Blacktop & Mission Flats** (`Z: +1800 to +4500`, `+6600 to +7600`, Hillsboro `-3500`): Harsh sun, heat-haze horizon, urban ruin silhouettes.

---

## 3. COMPLETE LOCATION & POI BLOCKOUT SPEC

Every location below is built as a modular streamed sector (`content/zones/<sector_id>.json`) loaded asynchronously by `corridor_streamer.gd` (`<= 2.0 ms/frame`).

### A. Player Hub
| Location | Coords `(X, Z)` | Greybox Blockout Footprint & Landmarks | Gameplay Hooks & Key `asset_tag`s |
| :--- | :--- | :--- | :--- |
| **Brazos Boneyard (Temple)** | `(0, 0)` | Fortified Santa Fe trainyard, Engine Bay 3, stationary nuclear locomotive reactor, welded perimeter gates, Vehicle Bay, Weapon Workbench, snap-grid build pad. | **Randy** (`npc.mr_handy_randy`), Reactor Core terminal, 60-day siege wave lanes, fast-travel anchor. |

### B. The 7 Playable Faction Headquarters
| Faction & HQ | Coords `(X, Z)` | Greybox Blockout Footprint & Landmarks | Gameplay Hooks & Key `asset_tag`s |
| :--- | :--- | :--- | :--- |
| **1. Ordo Machina — Poseidon Energy Refinery** | `(+1460, +7002)` | Towering cracking stacks, catwalk gantry, flare stacks, rusted pumpjack forest, overturned tanker trucks, central Reactor Control core. | **High Priestess Odessa** (`npc.odessa`), Reactor Control Module, `prop.pumpjack_rusted`, `prop.tanker_wreck`, `landmark.refinery_tower`. |
| **2. Eden — Vault 25 / Canyon Dam** | `(-722, +5409)` | Sheer limestone gorge, cracked concrete dam spillway, crimson-canopy jungle valley, turquoise spring pools, Vault 25 cave blast door & geothermal regulator. | **Scarlet** (`npc.scarlet`), Vault-Tec Network Relay terminal, `foliage.crimson_banyan`, `landmark.vault25_door`. |
| **3. Wattz Consumer Electronics — Taylor Mega-Fab** | `(+561, +1914)` | Retro-futurist white/teal chip-fab, flickering neon Wattz billboards, automated loading bays, executive glass-dome office. | **D.A.V.E.** (`npc.robobrain_dave`), **50% Securitron** + Protectron/Assaultron guard patrols (`npc.securitron_wattz`), `landmark.wattz_billboard`. |
| **4. Half-Life Syndicate — Fort Worth Stockyards** | `(-2609, -5958)` | Brick livestock barns, neon saloon strip, Armour Meatpacking chem-lab (Mireles), freight arms depot (Harkins), cattle-auction pens (Navarro), sunken Water Gardens. | **Elena Mireles**, **Victor Harkins**, **Rico Navarro**, 3 rival family interiors/shops, `landmark.stockyards_arch`, `prop.neon_sign`. |
| **5. Asphalt Comanches — Nuk-ee’s Atomic Travel Plaza** | `(-713, -3533)` | Colossal 120-pump highway travel plaza at I-35E/W split, **60-ft glowing fiberglass beaver sign**, fortified chop-shop bays, thunderdome arena. | **War-Chief Cutter Rawls** (`npc.cutter_rawls`), elite vehicle mod vendor, `landmark.nukees_beaver_sign`, `prop.fuel_pump_row`. |
| **6. Texas Rangers — New Austin Capitol** | `(+63, +3376)` | Shell-pocked pink-granite State Capitol dome, sandbagged colonnade, UT Tower watch-spire, courtyard bounty board & caravan staging lot. | **Marshal Harlan Pike** (`npc.marshal_pike`), Bounty Board terminal, `landmark.capitol_dome`, `prop.sandbag_wall`. |
| **7. Order of the Ashen Rose — San Antone Missions** | `(-824, +7559)` | Fortified 18th-century limestone Mission San José & Alamo bell-tower convent, armored medical courtyard, flamer armory. | **Mother Superia** (`npc.mother_superia`), **Deliverance** flamer armory, clinic healer, `landmark.mission_facade`, `weapon.deliverance_flamer`. |

### C. Independent Powers & Endgame Stronghold
| Location | Coords `(X, Z)` | Greybox Blockout Footprint & Landmarks | Gameplay Hooks & Key `asset_tag`s |
| :--- | :--- | :--- | :--- |
| **Orthodox Texas BoS — Fort Hood-Waco** | `(-19, -2299)` | Hardened Cold War aircraft hangars & blast bunkers at Connally AFB, radar dish, T-51 motor pool. | Act I refinery schematics, BoS recon lore, `landmark.military_hangar`, `npc.bos_paladin`. |
| **Waco Bridge (Brotherhood Checkpoint)** | `(-56, -1943)` | Fortified highway bridge spanning the Brazos River, concrete guardboxes, toll gate, Brotherhood inspection barriers. | Main quest signal triangulation, vehicle checkpoint, `landmark.brazos_bridge`, `prop.jersey_barrier`. |
| **Ironhide Horde — Dealey Crater & Reunion Tower** | `(-993, -6619)` | Glassed crater, shattered Reunion Tower belching foundry smoke, welded iron ramparts, **The Crucible** (FEV furnace chamber), **Secret Corporate Vault** blast doors. | **Overlord Hephaestus** (`npc.hephaestus`), **CALIX** mainframe (`prop.calix_core`), Eden backdoor breach tunnel, `landmark.reunion_tower`. |

### D. Notable Scavenging Dungeons & Landmarks
| Location | Coords `(X, Z)` | Greybox Blockout & Gameplay Role | Key `asset_tag`s |
| :--- | :--- | :--- | :--- |
| **Belton Dam** | `(-403, +105)` | Cracked concrete spillway, feral ghoul nest, Ranger bounty target (Ironhide Demolitionist), early `water`/`metal_scrap`. | `landmark.concrete_dam`, `npc.feral_ghoul` |
| **Round Rock Super-Duper Mart** | `(-121, +2621)` | Classic collapsed grocery store off I-35; flickering aisles, overturned carts, feral ghouls, Wattz quest stop, rich `food`/`water`. | `landmark.super_duper_mart`, `prop.shopping_cart` |
| **Inner Space Cavern** | `(-284, +2136)` | Subterranean limestone cave entrance under I-35; fallout shelter bunks, Feral Ghoul Alpha bounty lair. | `landmark.cave_entrance`, `prop.vault_bunk` |
| **Circuit of the Americas** | `(+582, +3743)` | Cracked F1 track off SH-130 with scrap ramps, flaming tire chicanes, and rusted grandstands for Comanche death-race quest. | `landmark.race_grandstand`, `prop.tire_barrier` |
| **Comanche Peak Nuclear Plant** | `(-3158, -3672)` | Unaffiliated high-rad dungeon: twin containment domes, glowing cooling lake, Glowing Ones, top-tier `circuitry` cache. | `landmark.cooling_tower`, `npc.glowing_one` |
| **Paluxy Deathclaw Canyons** | `(-3169, -3448)` | Chalk limestone canyons, crashed Brotherhood Vertibird wreck, apex **Deathclaw** patrol spawns, high-tier military salvage. | `npc.deathclaw`, `prop.vertibird_wreck` |
| **RobCo Dome** | `(-1794, -6146)` | Collapsed pre-war robotics/sports arena turned Ironhide foundry & war-rig pit; holds the Vault-Tec relay cipher for *Ghost in the Executive Suite*. | `landmark.robco_dome`, `prop.foundry_smelter` |
| **Gruene Hall & Landa Park** | `(-237, +5742)` | Wooden Texas dance hall on the edge of Eden's red vines; Ashen Rose pilgrimage rescue flashpoint vs. feral ghouls & Navarro slavers. | `landmark.wooden_hall`, `foliage.crimson_vines` |
| **San Antone River Walk & Tower** | `(-921, +7365)` | Sunken concrete river canals with ghoul nests beneath the leaning Tower of the Americas watch-spire. | `landmark.tower_americas`, `prop.canal_arch` |

---

## 4. DYNAMIC ENCOUNTER & PATROL DIRECTOR (`src/world/encounter_director.gd`)

Seeded per campaign (`corridor_seed`) so every 60-day run plays differently:
* **Roving Faction Patrols:** Asphalt Comanche gun-buggies (I-35/SH-130), Ordo Machina cleric squads (SE), Ashen Rose **Deliverance** pilgrimages (South), Half-Life Syndicate roadside bazaars (NW/Central), Texas Ranger caravans (Austin–Temple), Wattz **Securitron** compliance columns (East/Central), Orthodox BoS T-51 pairs (Waco–Waxahachie).
* **Persistent Threat Zones:** Feral ghoul nests inside all ruined depots/malls/caverns, Glowing Ones in Comanche Peak/Dallas, and **Deathclaw** apex spawns in Paluxy Canyons.
* **Fast-Travel & Discovery:** Driving within `250 m` of any HQ or Landmark unlocks its Map Tab icon and fast-travel beacon (bringing the player's vehicle cleanly to the location's designated `VehicleSpawn` marker).

---

## 5. SEQUENTIAL WORLD-BUILD GATES (GATES W0 – W6)

* **Gate W0 — Tag Resolver, Archive Sync & Corridor Backbone:** Build `asset_tag_resolver.gd`, update `content/assets/archive_manifest.json` from `Lone-Star-Asset-Archive`, lay down the 14 × 5 km I-35 + SH-130 + NW/SE/SW road splines, and wire the 6 biome atmosphere volumes in `biome_director.gd`.
* **Gate W1 — Central Iron Belt & Brazos Boneyard Alignment:** Align Brazos Boneyard `(0, 0)` with **Randy**, Vehicle Bay, and Reactor Core; block out **Belton Dam**, **Waco Bridge (Brotherhood Checkpoint)**, and **Fort Hood-Waco Bunkers**.
* **Gate W2 — Balcones Blacktop & Central Factions:** Block out **New Austin Capitol (Texas Rangers)**, **Wattz Taylor Mega-Fab (D.A.V.E. + 50% Securitrons)**, **Round Rock Super-Duper Mart**, **Inner Space Cavern**, and **Circuit of the Americas**.
* **Gate W3 — Southern Triangle (Brazos Scorch, Crimson Hollow & San Antone):** Block out **Poseidon Energy Refinery (Ordo Machina)** + pumpjack graveyard, **Vault 25 / Canyon Dam (Eden / Scarlet)**, **Gruene Hall**, **Mission San José (Order of the Ashen Rose / Mother Superia)**, and **San Antone River Walk**.
* **Gate W4 — Northern & Western Frontier (Hillsboro, Stockyards & Chalk Basin):** Block out **Nuk-ee’s Atomic Travel Plaza (Asphalt Comanches / Cutter Rawls)**, **Fort Worth Stockyards (Half-Life Syndicate — 3 Family zones)**, **Comanche Peak Nuclear Plant**, and **Paluxy Deathclaw Canyons**.
* **Gate W5 — The Glowing Metroplex (Endgame):** Block out **RobCo Dome** (Ironhide foundry & relay) and **Dealey Crater / Reunion Tower / The Crucible / Secret Corporate Vault (Overlord Hephaestus & CALIX)** inside permanent emerald radstorm fog.
* **Gate W6 — Dynamic Encounter Director, Map Discovery, Pending Tag Report & Telemetry Lock:** Wire `encounter_director.gd` (seeded patrols + ghoul/Deathclaw zones), Map/Fast-Travel discovery markers for all 20+ POIs, generate `docs/PENDING_ASSET_TAGS.md`, run `render_qa.sh` + `verify.sh`, and verify Arc A750 budgets.
