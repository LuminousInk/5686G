# FALLOUT: LONE STAR — WORLD LOCATIONS, MAP & ASSET MASTERPLAN

**Source of Truth:** `docs/WORLD_BIBLE.md` + `docs/assets/reference_archive/HANDOFF.md` (branch `dot/asset-catalog-handoff`, snapshot `13ebcdcf5f68`)
**Target Stack:** Godot 4.6 (`Forward+`, Vulkan, Jolt Physics, `AgX`, pure GDScript)
**Map Footprint:** `14 x 5 km` (`1 : 28.95` compressed scale, tilted `23°` east of grid north, centered on **Brazos Boneyard `0, 0`**)
**Hardware & CI Budget:** Intel Arc A750 (`<= 6.0 GB` VRAM, `<= 2,000` draw calls, `<= 4.5M` visible tris, `<= 2048px` textures, OpenGL `+Y` normals), Linux `x86_64` headless CI (`bash tools/verify.sh` exit `0`)

---

## 1. FALLOUT-FIRST ASSET CATALOG & GREYBOX SWAP CONTRACT

Every placed building, landmark, vehicle, robot, weapon, and prop MUST be wired through `src/world/asset_tag_resolver.gd` using real `LS-*` tags from `dot/asset-catalog-handoff` so greybox blockouts hot-swap cleanly into final `.glb` models with zero re-layout.

### Strict Tier Priority Rules
1. **Tier 1 — Primary World Visuals (`A-HOLD` + Authentic 3D `B`):**
   - Treat **all `A-HOLD` 3D entries** and **all authentic 3D *Fallout*-styled `B` models/packs** (Poseidon Energy, Securitrons, Mr. Handy, Robobrain, Super Mutants, Vault Doors, Red Rocket, Texas Rangers, Workbenches, Turrets, Highways, Powerlines, Billboards, Ruined Buildings, Church, Lucky 38) as **primary placement tags** across every POI, vehicle, robot, weapon, and prop.
2. **Tier 2 — Environment Foundation (`C` CC0 Assets):**
   - Use curated **`C`** CC0 assets for AAA terrain PBR splats, Texas foliage/boulders, sunset HDRIs, and foley `.wav` clips. Never override an iconic *Fallout* `A-HOLD`/`B` structure, car, robot, or sign with a generic modern `C` prop.
3. **Strict Junk Blacklist:**
   - Exclude all *"Sodor Fallout"* / Thomas entries, *"Fallout Equestria"* ponies, and 2D Roblox meme decals (`N/A • 2D/material/audio` memes) from historical `B`. Keep genuine *Fallout* 2D warning signs, Vault-Tec/Poseidon/Nuka-Cola posters, and billboard decals where useful.

### Placement JSON Schema & Resolver Rules
```json
{
  "instance_id": "boneyard_locomotive_01",
  "ls_tag": "LS-2BF5EEFAF5",
  "tier": "A-HOLD",
  "mesh_path": "res://assets/archive/LS-2BF5EEFAF5.glb",
  "transform": { "pos": [0.0, 0.0, 0.0], "rot_y": 0.0, "scale": [1.0, 1.0, 1.0] },
  "fallback_greybox": {
    "shape": "box",
    "size": [3.2, 4.6, 18.5],
    "bottom_at_local_y0": true,
    "color": "#7a4a3a",
    "label": "FO4_LOCOMOTIVE"
  },
  "collision": "static_box"
}
```
* **Origin & Orientation:** Every native greybox primitive MUST sit with its **bottom at local `Y = 0`**, sized to the catalog's exact `W x H x D` proxy dimensions, facing `+Z` forward (`180°` Y-flip inside `VisualRoot` for humanoid/character rigs).
* **Hot-Swap:** When `res://assets/archive/<LS-TAG>.glb` is present, `asset_tag_resolver.gd` mounts it automatically while preserving `ls_tag`, `instance_id`, transform, and collision. Otherwise, it spawns the tagged greybox and records it in `docs/PENDING_ASSET_TAGS.md`.

---

## 2. CORRIDOR ROAD BACKBONE & 6 BIOME VOLUMES

### Primary Road Network (`godot-road-generator` + `Terrain3D`)
* **I-35 Main Spine:** Continuous north–south interstate from **San Antone** (`-824, +7559`) through **New Austin** (`+63, +3376`), **Brazos Boneyard / Temple** (`0, 0`), **Waco Bridge** (`-56, -1943`), and **Hillsboro Split** (`-713, -3533`) into **Dallas / Dealey Crater** (`-993, -6619`).
* **SH-130 High-Speed Bypass:** Eastern loop splitting near San Marcos/Lockhart, passing **Circuit of the Americas** (`+582, +3743`) and **Wattz Taylor Mega-Fab** (`+561, +1914`), rejoining I-35 north of Georgetown.
* **Major Spurs:**
  * **NW Spur:** Hillsboro Split → **Fort Worth Stockyards** (`-2609, -5958`) & **Comanche Peak / Paluxy Deathclaw Canyons** (`-3158, -3672`).
  * **SE Spur:** Lockhart / Luling → **Poseidon Energy Refinery** (`+1460, +7002`).
  * **SW Valley Spur:** San Marcos / Gruene → **Vault 25 / Canyon Dam (Eden)** (`-722, +5409`).

### 6 Biome Atmosphere & Weather Volumes (`src/world/biome_director.gd`)
1. **The Central Iron Belt** (`Z: -2400 to +1500`): Sun-bleached caliche prairie, warm ochre golden-hour dust, haboob sandstorm triggers.
2. **The Glowing Metroplex** (`Z: -5200 to -6800`): Near-permanent **emerald-green radstorm** fog, rad-tick hazard zones, drifting ash.
3. **The Fallout Stockyards & Chalk Basin** (`X: -3400 to -1500, Z: -6100 to -3000`): Amber-olive overcast, Stockyards neon lighting, high-rad zones near Carswell Crater & Comanche Peak.
4. **The Brazos Scorch** (`X: +800 to +1500, Z: +4600 to +7200`): Burnt-ochre chemical smog, oil-stained black mud, orange refinery flare-stack light pillars.
5. **The Crimson Hollow** (`X: -1100 to +100, Z: +4900 to +6300`): Humid limestone gorge mist, crimson jungle canopy shade, drifting red spores, clean turquoise springs.
6. **The Balcones Blacktop & Mission Flats** (`Z: +1800 to +4500`, `+6600 to +7600`, Hillsboro `-3500`): Harsh sun, heat-haze horizon, urban ruin silhouettes.

---

## 3. COMPLETE LOCATION & POI BLOCKOUT SPEC (WITH REAL `LS-` TAGS)

Every location is built as an asynchronously streamed sector (`content/zones/<sector_id>.json`, `<= 2.0 ms/frame` via `corridor_streamer.gd`) with a `VehicleSpawn` marker and `250 m` Map/Fast-Travel discovery radius.

### A. Player Hub
| Location | Coords `(X, Z)` | Greybox Blockout & Gameplay Hooks | Tier 1 `LS-` Tags & Proxy Sizes |
| :--- | :--- | :--- | :--- |
| **Brazos Boneyard (Temple)** | `(0, 0)` | Fortified Santa Fe trainyard (never "roundhouse"), Engine Bay 3, stationary nuclear locomotive reactor, Vehicle Bay, Weapon Workbench, snap-grid perimeter, 60-day wave lanes. **Randy** (Mr. Handy) foreman. | Locomotive `LS-2BF5EEFAF5` (`3.2x4.6x18.5 m`), Train Pack & Water Tower `LS-3DFCD31B32` (`6x13x6 m`), Depot Shed `LS-B7D7D8423B` (`30x9x24 m`), Boxcar `LS-941D5035BB` (`3.2x4.6x15.2 m`), **Randy** `LS-13C7BD58A6`, Reactor `LS-83B47708AC`, Workbenches `LS-ACF8E8BA9F` / `LS-BFD9DDE9BF`, Generator `LS-8CFAE5E447`, Turret `LS-5FA158CECF`, Crates `LS-DF5CBBC069`, Junkyard `LS-A9E93F5DD0`, Fence `LS-74ED4A1C7E` |

### B. The 7 Playable Faction Headquarters
| Faction & HQ | Coords `(X, Z)` | Greybox Blockout & Gameplay Hooks | Tier 1 `LS-` Tags & Proxy Sizes |
| :--- | :--- | :--- | :--- |
| **1. Ordo Machina — Poseidon Energy Refinery** | `(+1460, +7002)` | Cracking stacks, flare towers, rusted pumpjack forest, overturned tanker trucks, Reactor Control core. **High Priestess Odessa** (exclusive with Wattz). | **Poseidon Energy Pack** `LS-376108731F` / `LS-0EBD4812D0`, Industrial Vehicles `LS-4FAA833976`, Semi-Trucks `LS-E7A78028E4`, Powerlines `LS-831CB3B12B`, Oil Tank `LS-725DD5652A` (`3x3x6 m`), Rad Sign `LS-D091A9D91B`, Terminals `LS-FFF4104FE5` / `LS-930330648C` |
| **2. Eden — Vault 25 / Canyon Dam** | `(-722, +5409)` | Limestone gorge, cracked dam spillway, crimson-canopy jungle oasis, turquoise springs, Vault 25 blast door & Vault-Tec backdoor relay. **Scarlet** (no exclusivity). | Vault Doors `LS-8220E36CC0` / `LS-549AED6EBE`, Farm & Greenhouse Pack `LS-B8DD94617F`, Boats Pack `LS-EB555F7227`, Desk Terminal `LS-930330648C` (`0.65x0.7x0.55 m`) |
| **3. Wattz Consumer Electronics — Taylor Mega-Fab** | `(+561, +1914)` | Retro-futurist chip-fab, neon Wattz billboards, automated loading bays, executive office. **D.A.V.E.** + **50% Securitron** robot army (exclusive with Ordo Machina). | **D.A.V.E.** Robobrain `LS-57E0D8B8AD` (`1.1x1.65x1.25 m`), **Securitron** `LS-8C1B5B8FE6`, Protectron `LS-627DD7EC5B`, Nursetron `LS-98AF952AAA` (`0.8x1.75x0.7 m`), Eyebot `LS-45C8B581F8` (`0.8x0.8x0.8 m`), Billboards `LS-D138D52371` |
| **4. Half-Life Syndicate — Fort Worth Stockyards** | `(-2609, -5958)` | Brick livestock barns, neon saloon strip, Armour Meatpacking chem-lab (**Elena Mireles**), freight arms depot (**Victor Harkins**), cattle-auction pens (**Rico Navarro**), Water Gardens (exclusive with Ashen Rose). | FNV Neon Business Signs `LS-F57ACDA57B`, Brick Buildings `LS-C54D3D030C`, Saloon Interior `LS-519D8D4866`, Shipping Containers `LS-25001635C7` (`2.45x2.6x6.1 m`), Office Props `LS-66992DD285` |
| **5. Asphalt Comanches — Nuk-ee’s Atomic Travel Plaza** | `(-713, -3533)` | 120-pump highway travel plaza at Hillsboro I-35E/W split, **60-ft glowing fiberglass beaver sign**, fortified chop-shop, thunderdome. **War-Chief Cutter Rawls** (exclusive with Texas Rangers). | Red Rocket Packs `LS-E4904FCDBD` / `LS-F5353BAEC7`, Drumlin Diner `LS-C8D230AE38`, Port-A-Diner `LS-52DEC7146D`, Atomic V-8 `LS-F939E6C583` (`1.9x1.55x4.9 m`), Coupe Blitz `LS-6D40F8168B`, Motorcycle `LS-FC27E63A44`, FNV Pickup `LS-423B347222` (`2x1.9x5.2 m`), Gas Pump `LS-0FEAD66547` |
| **6. Texas Rangers — New Austin Capitol** | `(+63, +3376)` | Shell-pocked pink-granite Capitol dome, sandbagged colonnade, UT Tower spire, bounty board & caravan yard. **Marshal Harlan Pike** (exclusive with Comanches). | Texas Ranger Uniform `LS-F0D00B198C`, NCR Ranger `LS-ACB15F3D98` (`0.65x1.8x0.45 m`), Road City Pack `LS-2DD25CEA6B`, Street Assets `LS-BE0811D387`, Patrol Cars `LS-1070376154`, Ham Radio `LS-15C8155D2B` |
| **7. Order of the Ashen Rose — San Antone Missions** | `(-824, +7559)` | Fortified Mission San José & Alamo convent, armored medical courtyard, **Deliverance** heavy-flamer armory. **Mother Superia** (exclusive with Syndicate). | Church for Nuclear Fallout `LS-0F2A1B8C32`, Camping Pack `LS-24D93567C6`, First-Aid Kit `LS-7236F47136`, Hospital Bed `LS-7D6AC7BC75` |

### C. Independent Powers & Endgame Stronghold
| Location | Coords `(X, Z)` | Greybox Blockout & Gameplay Hooks | Tier 1 `LS-` Tags & Proxy Sizes |
| :--- | :--- | :--- | :--- |
| **Orthodox Texas BoS — Fort Hood-Waco** | `(-19, -2299)` | Hardened Connally AFB aircraft hangars & blast bunkers; Act I refinery schematics & recon lore (non-exclusive minor power). | FO4 Bunker Pack `LS-6DF06BE788`, Vertibird Pack `LS-3EEEBF466D`, US Army Trucks `LS-149FA9B242`, US Tank `LS-13325E9417`, Humvee `LS-2C5BE374A4`, Power Armor Frame `LS-FA3265F9F9`, T-45d/T-51b Helmets `LS-820747846E` / `LS-6C23139470` |
| **Waco Bridge (Brotherhood Checkpoint)** | `(-56, -1943)` | Fortified highway bridge spanning the Brazos River manned by orthodox BoS paladins; main-quest signal triangulation checkpoint. | Fallout Bridge Pack `LS-6858FE3896`, Broken Bridge `LS-14CC5BFA34` (`14x7x30 m`), Jersey Barrier `LS-5F5625DB66` (`3x2.1x0.65 m`) |
| **Ironhide Horde — Dealey Crater & Reunion Tower** | `(-993, -6619)` | Emerald-radstorm endgame citadel, shattered Reunion Tower, welded iron ramparts, **The Crucible** (FEV furnace chamber), **Secret Corporate Vault** (**Overlord Hephaestus & CALIX**) + Eden backdoor tunnel. | Super Mutants `LS-4DD28A74DD` / `LS-FEE19C765F`, Lucky 38 Tower `LS-72B1F226AA` (Reunion proxy), Vault Doors `LS-8220E36CC0`, Nuclear Reactor `LS-83B47708AC`, Broken Highway `LS-0035ECB641` / `LS-9688873186` |

### D. Notable Scavenging Dungeons & Landmarks
| Location | Coords `(X, Z)` | Greybox Blockout & Gameplay Role | Tier 1 `LS-` Tags |
| :--- | :--- | :--- | :--- |
| **Belton Dam** | `(-403, +105)` | Cracked concrete spillway, feral ghoul nest, Ranger bounty target (Ironhide Demolitionist), early `water`/`metal_scrap`. | `LS-DF68C9D117`, `LS-72576DE34B` |
| **Round Rock Super-Duper Mart** | `(-121, +2621)` | Collapsed pre-war grocery store off I-35; flickering aisles, feral ghouls, Wattz quest stop, rich `food`/`water`. | **Super-Duper Mart Pack** `LS-46308EAAA3`, Nuka Machine `LS-8E6A9676DE` / `LS-136DF49626`, Supermarket Shelf `LS-8292085881` |
| **Inner Space Cavern** | `(-284, +2136)` | Subterranean limestone cave under I-35; fallout shelter bunks, Feral Ghoul Alpha bounty lair. | `LS-29F81A07DC`, `LS-F622C774F8` |
| **Circuit of the Americas** | `(+582, +3743)` | Cracked F1 track off SH-130 with scrap ramps & flaming tire chicanes for Comanche death-race quest. | Race Track Props `LS-C4DABCA32B`, Tires Pile `LS-8E1918DE29`, FNV Trucks `LS-E22FA28C56` |
| **Comanche Peak Nuclear Plant** | `(-3158, -3672)` | Unaffiliated high-rad dungeon: twin containment domes, glowing cooling lake, Glowing Ones, top-tier `circuitry`. | `LS-D091A9D91B`, `LS-07E33CD3B3`, `LS-13535D052B` |
| **Paluxy Deathclaw Canyons** | `(-3169, -3448)` | Chalk limestone canyons, crashed BoS Vertibird wreck, apex **Deathclaw** patrol spawns, military salvage. | **Deathclaw** `LS-CE7566734D` (`1.5x2.8x1.9 m`), Vertibird `LS-3EEEBF466D` |
| **RobCo Dome** | `(-1794, -6146)` | Collapsed pre-war robotics/sports arena turned Ironhide foundry & war-rig pit; holds Vault-Tec relay cipher for *Ghost in the Executive Suite*. | `LS-74953D7919` (Furnace), `LS-A9E93F5DD0`, `LS-5AE0F45295` |
| **Gruene Hall & Landa Park** | `(-237, +5742)` | Wooden Texas dance hall on the edge of Eden's red vines; Ashen Rose pilgrimage rescue flashpoint vs. ghouls & Navarro slavers. | `LS-1B85E7DB43`, `LS-AC8ADD3F80` (`8x5x10 m`) |
| **San Antone River Walk & Tower** | `(-921, +7365)` | Sunken concrete river canals with ghoul nests beneath the leaning Tower of the Americas watch-spire. | `LS-B1F64CF85C`, `LS-2DD25CEA6B`, `LS-4ECAAE7249` (Cityliner Bus) |

---

## 4. ENVIRONMENT FOUNDATION, 6-RESOURCE PICKUPS & AUDIO (`C` + `B`)

* **6-Resource Pickups:**
  * `metal_scrap`: `LS-92992BF9FB` (Rusted Rim), `LS-8750A8EC32` (Toolbox)
  * `wood_scrap`: `LS-63D6322ACA` (Dry Branches), `LS-73B05FE5E3` (Barrel)
  * `food`: `LS-4E15390A0F` (FO Food Kit), `LS-6177D3474D` (Long Life Food)
  * `water`: `LS-6112B4C1B4` (Gallon), `LS-256D16F417` (Sunset Sarsaparilla), `LS-71CB901E10` (Nuka-Cola)
  * `circuitry`: `LS-7E904C6F73` (Circuit Board), `LS-51C9328704` (Multimeter), `LS-5A309ACA95` (Microfusion Cell)
  * `rubber`: `LS-4B89632273` (Old Tyre), `LS-8E1918DE29` (Tire Pile)
* **AAA Terrain PBR & Texas Foliage (`C` CC0):** Asphalt `LS-113A13FA97` / `LS-308F7EB4EC`, Texas Red Dirt `LS-BBF1C4109B`, Burned Ground `LS-79FE36582F`, Dry Riverbed `LS-6EAEDDEAF0`, Cliff `LS-B5A30AE2E0`, Concrete `LS-3D69EA1C02`, Corrugated Steel `LS-37B7CB23B2`, Sunset HDRIs `LS-D35258D026` / `LS-6CD10E9FC3`, Prickly Pear `LS-493A574A2D`, Dry Scrub `LS-1936F0FADB` / `LS-0FC12262F9`, Dry Grass `LS-E4F3A5474D`, Desert Rocks `LS-50514CB18D` / `LS-5B6275A032`, Overpass `LS-06CBE1F794`, Utility Pole `LS-460FA6B22E`.
* **Foley Audio & Viewmodel (`C`):** First-Person Arms `LS-5B94097707`, Bottle Caps `LS-BF41A19293`, Steam Hiss `LS-67466A7A99`, Desert Wind `LS-5C6D6D2996`, Stone/Gravel/Metal Footsteps `LS-39A796F679` / `LS-455D4F7494` / `LS-D8FDB14263`, Workbench Metal `LS-6DC965F58E`, Saloon Squeak `LS-C65D250533`.

---

## 5. DYNAMIC ENCOUNTER & PATROL DIRECTOR (`src/world/encounter_director.gd`)

Seeded per campaign (`corridor_seed`) so every 60-day run plays differently:
* **Roving Faction Patrols:** Asphalt Comanche gun-buggies (I-35/SH-130), Ordo Machina cleric squads (SE), Ashen Rose **Deliverance** pilgrimages (South), Half-Life Syndicate roadside bazaars (NW/Central), Texas Ranger caravans (New Austin–Temple), Wattz **50% Securitron** compliance columns (East/Central), Orthodox BoS T-51 pairs (Waco–Waxahachie).
* **Persistent Threat Zones:** Feral ghoul nests inside all ruined depots/malls/caverns, Glowing Ones in Comanche Peak/Dallas, and **Deathclaw** apex spawns in Paluxy Canyons.

---

## 6. SEQUENTIAL WORLD-BUILD GATES (W0 – W6)

* **Gate W0 — `LS-` Tag Resolver, Handoff Intake & Corridor Backbone:** Ingest `docs/assets/reference_archive/HANDOFF.md` (`dot/asset-catalog-handoff`) into `content/assets/archive_manifest.json` with Fallout-First tiering, implement `src/world/asset_tag_resolver.gd` (bottom at local `Y = 0`), lay down the 14×5 km I-35 + SH-130 + NW/SE/SW road splines, and wire the 6 biome atmosphere volumes in `src/world/biome_director.gd`.
* **Gate W1 — Central Iron Belt:** Align **Brazos Boneyard** `(0, 0)` with **Randy**, Reactor Core, and Vehicle Bay; block out **Belton Dam**, **Waco Bridge (Brotherhood Checkpoint)**, and **Fort Hood-Waco Bunkers**.
* **Gate W2 — Balcones Blacktop:** Block out **New Austin Capitol (Texas Rangers)**, **Wattz Taylor Mega-Fab (D.A.V.E. + 50% Securitrons)**, **Round Rock Super-Duper Mart**, **Inner Space Cavern**, and **Circuit of the Americas**.
* **Gate W3 — Southern Triangle:** Block out **Poseidon Energy Refinery (Ordo Machina)** + pumpjack graveyard, **Vault 25 / Canyon Dam (Eden / Scarlet)**, **Gruene Hall**, **Mission San José (Order of the Ashen Rose / Mother Superia)**, and **San Antone River Walk**.
* **Gate W4 — NW Frontier:** Block out **Nuk-ee’s Atomic Travel Plaza (Asphalt Comanches / Cutter Rawls)** with its 60-ft beaver sign, **Fort Worth Stockyards (Half-Life Syndicate — Mireles/Harkins/Navarro zones)**, **Comanche Peak Nuclear Plant**, and **Paluxy Deathclaw Canyons**.
* **Gate W5 — The Glowing Metroplex (Endgame):** Block out **RobCo Dome** (Ironhide foundry & relay) and **Dealey Crater / Reunion Tower / The Crucible / Secret Corporate Vault (Overlord Hephaestus & CALIX)** inside permanent emerald radstorm fog.
* **Gate W6 — Living Corridor, Pending Tag Report & Telemetry Lock:** Wire `src/world/encounter_director.gd`, Map/Fast-Travel discovery markers + `VehicleSpawn` points for all 20+ POIs, generate `docs/PENDING_ASSET_TAGS.md`, run `bash tools/render_qa.sh` + `bash tools/verify.sh` (exit `0`), and verify Arc A750 budgets.