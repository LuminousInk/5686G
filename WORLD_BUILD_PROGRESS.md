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
