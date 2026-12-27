# World build

Branch feature/world-locations-map starts at 808e03d. The supplied world bible and masterplan are preserved in docs/. Existing internal IDs stay compatible with saves. Coordinates in the location tables take precedence over the rounded 14 km length. The 5 km strip is offset west of the Boneyard to include the chalk basin.

Each entry cites the verified base SHA. The gate commit itself is identifiable by its W-number in git history.

## W0 · 808e03d → backbone

No POIs yet. Nine routes including rail, west fork and access. Six weather regions.
12 roadside bindings, 0 resolved and 12 pending. Synced archive 13ebcdcf5f68
and handoff 65f668a. The 3,058 reference records yield 1,262 candidate references
after filtering. No verified GLBs in the tree. The addendum IDs LS-1070376154,
LS-25001635C7, LS-820747846E, LS-376108731F and LS-8292085881 were absent.
An incorrect QA loop expected a paired world bookmark. Fixed and refreshed all 12
baseline views. verify.sh exited 0 with 157 passes, zero errors. The 2 ms slice
covers sector publication, separate from legacy road, relief and foliage generation.

## W1 · 5bda123 → Central Iron Belt

Brazos Boneyard, Belton Dam, Waco Bridge and Fort Hood-Waco. Corrected world origins and moved Randy off the generator pad. Measured sector publication peak 389 µs on the verified run. Baseline imagery refreshed.

4 POIs, 0 resolved and 41 pending unique location and roadside tags. verify.sh exited 0, 158 passed and no script errors.

## W2 · cd39b65 → Balcones Blacktop

New Austin Capitol, Wattz Taylor Mega-Fab, Round Rock Super-Duper Mart, Inner Space Cavern and Circuit of the Americas. Shifted footprints off the tracks. D.A.V.E. has two Securitrons in a four-guard detail. Sector publication peak 608 µs in isolation. An earlier concurrent rendering run peaked at 7,470 µs, so the slice is a scheduling target, not a hard realtime guarantee.

9 POIs, 0 resolved and 69 pending unique location and roadside tags. verify.sh exited 0, 159 passed and no script errors.

## W3 · 8d2c651 → Southern Triangle

Poseidon Energy Refinery, Vault 25 at Canyon Dam, Gruene Hall, Mission San José and San Antone River Walk. An isolated tour measured 1,945 µs. Under simultaneous Vulkan rendering the suite recorded a 3,098 µs peak.

14 POIs, 0 resolved and 99 pending unique location and roadside tags. verify.sh exited 0, 160 passed and no script errors.

## W4 · 5fd96f5 → Northwest frontier

Nuk-ee’s Atomic Travel Plaza (120 pumps, 18.288 m sign), Fort Worth Stockyards, Comanche Peak, Paluxy and Carswell Crater. Peak 2,127 µs during the test tour. W6 needs a scatter exclusion around the fuel court and timing follow-up.

19 POIs, 0 resolved and 132 pending unique location and roadside tags. verify.sh exited 0, 161 passed and no script errors.

## W5 · 42fa837 → Glowing Metroplex

RobCo Dome and Dealey Crater with Reunion Tower, the Crucible, corporate vault, Hephaestus and CALIX. Total sector publication peak reached 5,124 µs during the cumulative tour. W6 telemetry work remains.

21 POIs, 0 resolved and 149 pending unique location and roadside tags. verify.sh exited 0, 162 passed and no script errors.

## W6 · 1b92afb → Living corridor

All 21 POIs have discovery beacons and VehicleSpawn markers. Approach within 250 m, open N, then right-click a discovered gold ring. Discovery, salvage IDs and the campaign seed persist across saves. Eight seeded patrol routes use moving proxies. Nearby nests activate threats, including a Deathclaw at Paluxy. The W6 test follows discovery through save restoration, travel, vehicle arrival, encounter activation and map hit testing.

0 resolved and 161 pending unique tags including runtime encounters. See [the binding report](docs/PENDING_ASSET_TAGS.md). The seven world cameras include the Nuk-ee’s pump court and Dealey storm. The bridge shot reads dry, while the bank view shows water. These are blockouts.

Sector JSON loads on worker threads. Mesh and collision resources are reused, with one object prepared per tick and attachment deferred to the next tick. The 2 ms slice is a target. Individual engine operations cannot be preempted and legacy terrain and road generation still run synchronously.

| Gate | Published commit | Passing tests |
|---|---|---:|
| W0 | 5bda123 | 157 |
| W1 | cd39b65 | 158 |
| W2 | 8d2c651 | 159 |
| W3 | 5fd96f5 | 160 |
| W4 | 42fa837 | 161 |
| W5 | 1b92afb | 162 |
| W6 | d925eb8 | 163 |

W6 verification on Godot 4.6 Forward+ with Vulkan llvmpipe

- bash tools/render_qa.sh exited 0. All 12 gameplay and seven world frames passed. World peaks were 313 draws, 1,185,209 reported primitives and 2,315,237,003 estimated bytes including reserve. See artifacts/world_budget.json. No physical Arc A750 was available.
- bash tools/verify.sh exited 0 with 163 passes, 0 failures. Both logs had zero SCRIPT ERROR, ERROR: or Parse Error lines.
- The final headless sector tour peaked at 2,464 µs, missing the 2,000 µs ceiling by 464 µs. Earlier runs also exceeded the target. Stopping with the timing issue open under the retry cap.

## Garden and landmark pass · base d925eb8

- Replaced the camera-following silhouettes with a wider SRTM30 Plus elevation grid. The playable corridor retains its scale, relief exaggeration and local shaping. See docs/TEXAS.md.
- Added the buildable sliding Boneyard boxcar gate, a Red Rocket motor pool for the Asphalt Comanches, the Poseidon tank tower and process plant, and the Paluxy suspension crossing and mine. These are replaceable blockouts. The archive has 0 resolved and 172 pending unique tags.
- Added sparse sector mutations, asynchronous preparation, indoor probes and static shells, occlusion, practical eye adaptation and an FSR 2 Quality switch. See docs/GARDEN.md and docs/GARDEN_ROOMS.md. Interior lightmap baking remains an editor step.
- The isolated model check initially timed out after 180 seconds because the resolver's dressing dependencies were missing from its temporary project. Included the dependencies, bounded the script lifetime and verified both prop.water slots using a disposable test GLB. No models staged.
- Fixed the first Dallas capture (ERROR: Blank frame at /workspace/5686G/artifacts/visuals/skyline_approach.png) by reducing exterior exposure and storm scattering. Kept the original thresholds. Reframed the gate to clear a parked car.
- Final bash tools/render_qa.sh exited 0 with 12 gameplay and 12 world views on Godot 4.6 Forward+ llvmpipe. World peaks were 440 draws, 1,060,989 reported primitives, 2,325,210,155 estimated bytes. Gameplay peaks were 808 draws, 1,334,371 reported primitives and 2,332,726,811 estimated bytes. No Arc hardware test.
- bash tools/verify.sh exited 0 with 165 passed and 0 failed. Both final logs had zero SCRIPT ERROR, ERROR: or Parse Error lines. CCD passed at both endpoints with zero stationary drift and under 0.46 mm maximum camera/weapon error.
- Open performance issue under the retry cap. Sector publication peak us 6256 stage sector mean us 283.690582959641 over budget 14/892. The 2 ms ceiling is still unmet. Separate terrain and road work is outside this counter.

## City survey and private beta · base 6ea819b

- Adapted Census major roads, block groups and urban footprints for Dallas–Fort Worth, San Antone, New Austin and Waco. Across four districts the runtime counts 6,260 sites, with 4,382 ruined. DFW has seven impact bowls and 1,946 irradiated sites. See [CITY_SURVEY](docs/CITY_SURVEY.md) for the inferred streets and fictional structures.
- Updated the Capitol, Mission San José, Stockyards, River Walk and Dealey approaches. The follow-up image review informed a second pass on skyline variation, exposures and surface repetition. The archive still has 0 resolved and 174 pending unique tags. Existing first-party and supplied yard art stays mounted.
- Ran bash tools/verify.sh twice, both exit 0 with 166 passes, zero failed and zero engine errors. CCD at both endpoints showed zero stationary drift. The 2 ms publication ceiling remains open. With both world renderers suspended, 45 of 923 sector ticks exceeded budget (33.179 ms peak), as did 87 of 1,231 city ticks (24.744 ms peak). The busier run reached 42.165 and 81.456 ms respectively. The playtest masks direct destination changes with a travel screen. Continuous driving can still hitch.
- Standalone beta exports use [tools/beta](tools/beta/README.md) and isolated saves. The release project copies the data, generates original effects and substitutes native 3D emitters after the reverb plugin returned a null playback object. Editor presets with missing demo references are excluded. The early headless three-frame shutdown reported two resources in use, which did not recur after normal startup or during the complete release checks.
- Local Wine 10.0 initialization twice returned `free(): invalid pointer` (exit 134) before launching the game. Windows runtime remains untested. No generated deliverables or replacement binaries are tracked.
- Tested the release with Godot 4.6 Linux x86-64 and Mesa Vulkan. Both the exported executable and a separate extraction with a fresh user profile passed 48 checks, including all six travel routes, motion, saving, reloading, shots, reloads and starting a raid. A new reviewer caught a too-wide Quit target and confusing F9 hint. Rebuilt with both corrected, confirmed the menu and yard on Forward+ and verified both ZIP CRCs. Windows x64 passed static executable and DLL checks only. This is a single-player field test. The Boneyard contains the gameplay loop, city visits are exploration previews and the asset rights have not been cleared for public distribution.
- Renderer evidence on Godot 4.6 Vulkan llvmpipe. SKIP_WORLD_CAPTURE=1 bash tools/render_qa.sh passed all 12 gameplay views. The world pass captured 16 views before the long hidden-frame wait at the refinery. Stopped that process and finished relief and Poseidon in separate Forward+ runs with the same resolution, fixed clock, camera setup and 16 settling frames. The capture script now drains the refinery queue before settling. Verified 18 distinct nonblank world captures and clean combined engine logs. python tools/world_budget.py artifacts/visuals passed with peaks of 736 draws, 1,997,861 reported primitives and 2,435,328,779 modeled bytes including reserve. No Arc hardware was measured.

## Night Mail city pass · portable playtest · base 7157f78

- Added a five-stop courier story in the staged desktop edition. Recover the dispatches in any order at the Capitol, Mission San José, River Walk, Fort Worth Stockyards and Dealey. The journal pauses the game. Each letter pays once, using sector deltas in the existing save file. Travel resets job tracking.
- Added Ranger intake and missing-persons board, apothecary and cots, cantina tables, market stalls and an irradiated checkpoint. Each streams with its district. Original local sounds include bells, water, radio interference, rattling hardware and electrical ticks. The unresolved block kit now layers four damaged structures, tower fittings and storefront treatments into the existing batches. No additional archive models were mounted. The earlier 174 pending tags are unchanged.
- See tools/beta/README.md to stage the playable edition. These changes are isolated from the foundation sandbox and its earlier evidence. The previous renderer budget is not a performance measurement for the extra street detail.
- bash tools/verify.sh passed 166 tests with no engine errors. The Linux release passed 73 checks including walking up to each case, reading via E, journal paging, saving and restoring, checking duplicate payments and starting a raid. The initial photo harness needed an explicit boolean type. The first journal proof used light text on paper, corrected to dark ink. Static actors, repeating exterior structures and incomplete interiors remain visible. Native Windows runtime and Arc frame rate are unverified.

## Dealey arrival and travel verification · base 399ccc3

- In the portable build, extended Reunion Tower footings below the rim, added bracing and surface distress, and confined most close-range radioactive emission to the joints and runoff. The distant 70% DFW survey remains in effect. No asset tags changed.
- The first direct Dallas capture on Vulkan llvmpipe exposed a 20-second menu timeout. It dropped the player into the crater before the tower appeared. Travel now prioritizes foreground sectors and waits for both queues. The smoke route checks the queues at every stop. The repeat capture with --beta-capture --cities --dallas showed the base and skyline on arrival.
- bash tools/verify.sh returned 166 passes with a clean engine log. bash tools/beta/export.sh /workspace/beta/arrival produced both x64 packages. The Linux --headless -- --beta-smoke route passed 73 checks, then passed all 73 again from a fresh extraction and clean profile. Both ZIP CRCs passed. Checked the Windows package and libraries only.
- No 2 ms or hardware FPS claim. Under concurrent software rendering the city test reported a 129872 µs peak and 226 of 1534 updates over budget. The foreground slope remains steep. The gameplay preview is an edited capture, not a benchmark.
