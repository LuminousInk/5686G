# Fallout: Lone Star — Gameplay-First & I-35 World Masterplan

**Engine:** Godot 4.6 (`Forward+`, Vulkan, Jolt Physics, `AgX`)  
**Hardware Budget:** Intel Arc A750 (8 GB VRAM, ≤ 6.0 GB working set, ≤ 2,000 draw calls, ≤ 4.5M visible tris, ≤ 2K textures)  
**Asset Archive (Compiled by Dot):** `https://github.com/LuminousInk/Lone-Star-Asset-Archive`  
**Character Pipeline Note:** Player/NPC 3D character meshes will be generated via Tripo tomorrow. All NPC/enemy/companion scenes MUST preserve the `VisualRoot` (`180°` Y-rotation, glTF `+Z` forward, `SkeletonProfileHumanoid`) and JSON `mesh_path` fallback contract so Tripo `.glb` files drop in with zero code rewrites.

---

## 1. Core Design Locks (Scope Guardrails)

### Explicitly OUT of Scope (Do NOT Build)
- **NO V.A.T.S.** (no slow-motion limb-targeting camera or V.A.T.S. AP queue).
- **NO Limb Damage / Crippled Limb System** (single HP pool + optional simple headshot multiplier only).
- **NO Deep Stealth System** (optional lightweight crouch = 0.65× enemy detection radius ONLY if trivial; zero light-gem meters, noise propagation graphs, or stealth perk trees).
- **NO Bloated Junk Taxonomy** (no 30-component Fallout 4 adhesive/ballistic-fiber economy).
- **NO Test Theater** (strictly 1 lean end-to-end integration test per gate + schema validity; zero exhaustive negative/fuzz loops or utility unit tests).
- **NO Premature Map Building** (do NOT install `Terrain3D` / build the San Antonio–Dallas world until Gates 1–6 gameplay systems are 100% green inside the Roundhouse sandbox).

### Explicitly IN Scope
1. **Six-Resource Economy (Hard Cap: Exactly 6 Resources):**
   - `metal_scrap` — Metal Scrap (weapons, armor, settlement walls/turrets, vehicle hull/weapons)
   - `wood_scrap` — Wood Scrap (barricades, structures, campfires, basic mods)
   - `food` — Food (HP recovery, cooking, settlement upkeep)
   - `water` — Water (HP/stamina recovery, settlement wells, trading)
   - `circuitry` — Circuitry (auto-turrets, power generators, energy/optic weapon mods, vehicle weapon mounts)
   - `rubber` — Rubber (vehicle tires/repair, weapon grips, seals, armor/turret joints)
2. **New Vegas–Style Perks & Simple Leveling:**
   - XP from kills, quests, and exploration; level-up grants **1 Perk Point every 2 levels** (plus minor base stat/HP bump per level).
   - Data-driven `content/perks/perks.json` (12–16 punchy, flat perks with simple prerequisites: e.g., *Junkyard Mechanic*, *Heavy Foot*, *Lead Slinger*, *Pack Mule*, *Road Warrior*, *Scrounger*, *Toughness*, *Grease Monkey*).
3. **Customizable Wasteland Vehicles (Priority Feature):**
   - Drivable Jolt Physics wasteland car/buggy/truck with enter/exit, third-person + hood camera toggle, trunk storage, hull durability (repaired with `metal_scrap` + `rubber`), and **customizable mounted weapon hardpoints** (e.g., Roof Turret, Hood Gun, Front Ram Bumper) swappable at a Vehicle Bay using the 6 resources.
4. **Architecture Hygiene:**
   - Keep `src/core/` scripts isolated, deterministic, and `< 350` lines each.
   - All player verbs (shoot, reload, heal, craft, pick_perk, enter_vehicle, fire_vehicle_weapon, install_vehicle_mod, place_building, connect_wire, save, load) must be directly callable from headless integration tests.

---

## 2. Pinned Prebuilt Godot 4.6 Addons (Install ONLY at Their Assigned Gate)

> **Headless CI Rule:** Every installed addon MUST load cleanly under `godot --headless` on Linux x86_64. If a GDExtension binary lacks Linux headless support in the sandbox, isolate or fall back cleanly without breaking `tools/verify.sh`.

| Gate | Addon & Exact Pin | Type | Purpose |
| :--- | :--- | :--- | :--- |
| **Gate 2** | `nathanhoad/godot_dialogue_manager` **PIN `v3.10.4`** | GDScript (MIT) | Plain-text `.dialogue` trees for Ticket, Dealer, traders |
| **Gate 2** | `ramokz/phantom-camera` **`v0.12.1.1`** | GDScript (MIT) | Smooth blends for dialogue close-ups, workbench/vehicle bay, driving cams |
| **Gate 3** | `claudehohl/SpatialAudio3D` *(Godot 4.6.1)* | GDScript | Raycast reverb, wall occlusion, distance delay for gunshots/engines |
| **Gate 3** | `limbonaut/limbo_console` | GDScript (MIT) | Dev cheat/playtest console (`give_res`, `spawn_car`, `grant_xp`, `spawn_wave`) |
| **Gate 4** | `limbonaut/limboai` **PIN `v1.7.1`** | GDExt + GDScript (MIT) | Enemy behavior trees & state machines (Raiders, Ghouls, Bots) |
| **Gate 4** | `DanilKhmyrov/godot-active-ragdoll` **`v0.5.0`** | GDScript | Jolt-compatible hit stagger, knockdown, and death ragdolls |
| **Gate 6** | `Ralane/godot4-catenary` | 2-file GDScript + Shader | Sagging physical power cables between generators, pylons, and turrets |
| **Gate 7** | `TokisanGames/Terrain3D` **`v1.1.0`** | GDExt (MIT) | I-35 San Antonio → Dallas scaled desert terrain + foliage instancing |
| **Gate 7** | `TheDuckCow/godot-road-generator` | GDScript (MIT) | Procedural I-35 highway splines, overpasses, Terrain3D flattening |
| **Gate 7** | `HungryProton/scatter` **`v4.2.0`** | GDScript (MIT) | Desert brush, rocks, scrap piles with road exclusion masks |
| **Gate 7** | `TokisanGames/Sky3D` **`v2.1.0`** | GDScript (MIT) | Dynamic day/night sky with Godot 4.6 volumetric fog support |

*Code Reference Only (DO NOT install over `src/core/`):* `bukkbeek/GodotFPS-Template` (ADS/recoil/vehicle patterns), `ChrisTutorials/grid-placement-lite` `v6.3.4` (socket snap / ghost shader patterns).

---

## 3. Sequential Gate-by-Gate Execution Roadmap

### Gate 0 — Baseline Sync, Asset Archive Intake & Addon Readiness
- Sync latest `main` / merged PR #9 (Phase 3 core loop).
- Inspect `https://github.com/LuminousInk/Lone-Star-Asset-Archive` (clone/fetch manifest or submodule/cache script per repo policy; do NOT bloat Git with raw multi-GB binaries if archive is external—create `content/assets/archive_manifest.json` mapping available `.glb` weapons, props, vehicles, and `.wav`/`.ogg` SFX into existing `mesh_path` / `local_path` JSON slots).
- Enforce lean testing policy in `AGENTS.md` (1 integration test per gate, zero test bloat).
- **Gate Exit Check:** `bash tools/verify.sh` exits `0`; record current verification in the active integration ledger. The original Gate 0 ledger is preserved in the [historical archive](HISTORY_ARCHIVE.md#historical-milestones).

### Gate 1 — The 6-Resource Economy, Scrapping & Unified Inventory/HUD
- Refactor/standardize `content/items/` and `src/core/inventory_state.gd` around the **6 canonical resources**: `metal_scrap`, `wood_scrap`, `food`, `water`, `circuitry`, `rubber` (plus Bottle Caps and Ammo).
- Implement **Loot & Scrap Loop:** World loot pickups (using `mesh_path` hooks from the Asset Archive) + instant "Scrap Junk" conversion into the 6 resources + consuming `food`/`water` to restore HP/stamina.
- Build a clean tabbed **Field Pad UI** (Inventory / Resources / Perks / Quests) + updated HUD counters.
- Update `save_manager.gd` (`save_state.v2` or backward-compatible `v1` extension) to persist all 6 resources cleanly.
- **Gate Exit Check:** 1 headless integration test proving loot -> scrap into 6 resources -> consume food/water -> save/reload parity. Commit & push.

### Gate 2 — New Vegas–Style XP, Simple Perks & Dialogue/Camera Polish
- Install **`Dialogue Manager v3.10.4`** and **`Phantom Camera v0.12.1.1`**.
- Implement `src/core/progression_state.gd` + `content/perks/perks.json`: XP gain, leveling curve, and 12–16 flat New Vegas–style perks (affecting gun damage, reload speed, carry/scrap yield, turret damage, vehicle armor/weapon damage, cap prices, max HP).
- Connect `Dialogue Manager` to Ticket and The Dealer with `Phantom Camera` smooth focus transitions and simple perk/level dialogue checks.
- Persist XP, level, and unlocked perk IDs in `save_manager.gd`.
- **Gate Exit Check:** 1 headless integration test proving XP -> level-up -> perk unlock -> measurable stat effect -> dialogue perk check -> save/reload parity. Commit & push.

### Gate 3 — Gunplay Feel, Weapon Workbench & Spatial Audio
- Install **`SpatialAudio3D`** and **`Limbo Console`** (register dev cheats: `give_res`, `grant_xp`, `spawn_wave`, `spawn_car`, `god`).
- Upgrade first-person gunplay: smooth ADS FOV zoom, procedural kick/recoil recovery, muzzle flash at `MuzzlePoint`, pooled hit decals/sparks, weapon switching across `weapons.json` slots, and binding real weapon `.glb` meshes & gunshot/reload SFX from Dot's Asset Archive where present (falling back cleanly to placeholders).
- Add a **Weapon Workbench** inside the Roundhouse allowing simple tier/attachment upgrades (e.g., Heavy Receiver, Extended Mag, Optic, Compensator) paid strictly with the **6 resources** (`metal_scrap`, `wood_scrap`, `circuitry`, `rubber`) and persisted in saves.
- **Gate Exit Check:** 1 headless integration test proving weapon switch, workbench upgrade deducting 6 resources & boosting damage/mag, firing + SpatialAudio3D hook, and save/reload parity. Commit & push.

### Gate 4 — Enemy AI (`LimboAI`), Active Ragdolls & Tripo NPC Plug-In Ready
- Install **`LimboAI v1.7.1`** (verify Linux headless `.so` load; fall back to clean GDScript BT wrapper only if CI lacks binary) and **`godot-active-ragdoll v0.5.0`**.
- Build 3 distinct AI profiles reading `content/enemies/`:
  1. **Feral Ghoul:** Fast melee rush, stagger on hit, active ragdoll collapse on death.
  2. **Wasteland Raider:** Ranged firearm combat, seeks cover/distance, melee fallback.
  3. **Security Bot / Turret:** Steady patrol/suppression, drops `circuitry` + `metal_scrap`.
- Optional lightweight crouch (`Ctrl`/`C`) giving a simple `0.65×` enemy sight-range multiplier (zero complex stealth meters).
- Finalize **Tripo NPC Drop-In Contract (`docs/TRIPO_NPC_IMPORT.md`)**: verify `VisualRoot` (`180°` Y-flip, `+Z` forward, `SkeletonProfileHumanoid`) and `mesh_path` auto-loading so tomorrow's Tripo NPCs drop straight into `assets/characters/` and animate immediately.
- **Gate Exit Check:** 1 headless integration test proving AI spawns, detects/engages player within range, takes damage, triggers ragdoll/death state, drops 6-resource loot, and cleans up cleanly. Commit & push.

### Gate 5 — Customizable Wasteland Vehicles & Mounted Weapons
- Build `src/vehicles/wasteland_vehicle.gd` using **Godot 4.6 Jolt Physics** (`VehicleBody3D` / raycast suspension tuned for stability—no flipping on tiny bumps) using a vehicle `.glb` from Dot's Asset Archive (or clean articulated chassis placeholder with 4 wheel nodes + weapon mount sockets).
- **Driving & Utility:** Seamless E-key enter/exit (re-parent/hide player cleanly, switch `Phantom Camera` to chase/hood cam), hull HP, repair action (`metal_scrap` + `rubber`), and vehicle trunk inventory connected to `inventory_state.gd`.
- **Customizable Vehicle Weapons (Core Deliverable):**
  - Define `content/vehicles/vehicle_mods.json` with hardpoint slots:
    - `roof_mount`: None / Scrap Heavy MG / Rapid Auto-Turret (AI or driver-fired) / Rocket Pod
    - `hood_mount`: None / Twin Submachine Guns / Harpoon or Flamethrower
    - `bumper_mount`: None / Spiked Ram (increases collision damage to enemies & reduces self-damage)
    - `chassis_armor`: Stock / Welded Plate (`metal_scrap` + `rubber` boosts hull HP)
  - Build a **Vehicle Bay Terminal** in the Roundhouse yard allowing players to craft & swap mounts using the 6 resources, visually toggling/loading the mount mesh at `RoofMount` / `HoodMount` / `BumperMount` sockets, and firing mounted weapons while driving (`LMB` primary, `RMB` secondary).
  - Persist vehicle transform, hull HP, trunk items, and equipped mods in `save_manager.gd`.
- **Gate Exit Check:** 1 headless integration test proving vehicle spawn, enter/drive/exit, installing a roof weapon mod via 6 resources, firing mounted weapon to kill an enemy target, repairing hull damage, and save/reload parity. Commit & push.

### Gate 6 — Settlement Upgrades, Power Cables & Full Gameplay Lock
- Install **`godot4-catenary`** (2-file sagging power cables).
- Reconcile all `content/buildings/settlement_pieces.json` recipes to use ONLY the **6 resources** (`metal_scrap`, `wood_scrap`, `circuitry`, `rubber`, `food`, `water`).
- Add power-grid wiring: placing a Generator and connecting it via `godot4-catenary` wire to Auto-Turrets/Lights powers them (unpowered high-tier turrets stay offline until wired).
- Integrate Asset Archive props into the Roundhouse settlement pieces and run a **Full Gameplay Lock Pass**: run `bash tools/render_qa.sh` + `bash tools/verify.sh` to confirm lighting, HUD, vehicle bay, turrets, and all 6 gameplay gates work together with zero regressions.
- **Gate Exit Check:** 1 headless integration test proving generator placement -> catenary wire connection -> turret powers on -> wave defeated -> save/reload restores wires & structures. Commit & push.

### Gate 7 — Map Foundation: San Antonio → Dallas (I-35 Scaled Corridor)
*(DO NOT START until Gates 1–6 are committed, pushed, and verified green!)*
- Install **`Terrain3D v1.1.0`**, **`godot-road-generator`**, **`ProtonScatter v4.2.0`**, and **`Sky3D v2.1.0`**.
- Configure the **1:25–1:30 compressed I-35 Texas Corridor** (~14 km South→North × 5 km West→East):
  - **South Anchor (0 km):** San Antonio Outskirts & Roundhouse Depot (seamless drive-out gate from your Roundhouse yard).
  - **Lower I-35 (~3.5 km):** San Marcos / New Braunfels bridge chokepoint.
  - **Midpoint (~6.5 km):** Austin Ruins + SH-130 eastern car-combat bypass.
  - **Upper I-35 (~10.5 km):** Waco Brazos River crossing & scrapyard.
  - **North Anchor (~14 km):** Dallas Skyline Ruins.
- Lay the primary `godot-road-generator` I-35 spline flattening `Terrain3D`, scatter desert scrub/rocks with road-exclusion masks (`ProtonScatter`), add distance-based zone/landmark streaming triggers (`content/zones/i35_corridor.json`), and verify driving a customized vehicle from the Roundhouse yard onto I-35 under the Arc A750 draw-call/VRAM budget.
- **Gate Exit Check:** `bash tools/verify.sh` + `bash tools/render_qa.sh` (including 1 highway driving camera bookmark) pass with exit `0`. Commit & push.
