# North of the Brazos

Run `git rev-parse HEAD` on `codex/brazos-dallas-north` for the exact checkout.
The integrated base is `3660599a65dc09183296fa09883c452b69aa5ff5`.
Use `a66d9b99dd6d8912b3aa7cc6f88e9760efcc9460` for the previous
142-placement save comparison. It passed 357/357 and GitHub CI.
Roundhouse remains the only start.

## Installed game

The normal streamer resolves 256 placements across seven sectors from 77
local models. A bare checkout still uses collision fallbacks. Keep the
staged meshes outside Git. See the [install and native test guide](tools/waco_exchange/README.md).

| Sector | Count | Route and purpose |
| --- | ---: | --- |
| Waco Bridge | 42 | Follow the incoming coach to the exchange. The loading lane loops to the cold drinks. Check all 22 stock bounds against their shelves. |
| Fort Hood | 8 | A disabled transport shields a radio bench and spare board. Leave the bunker door and room shell intact. |
| Nuk-ee’s | 136 | Stop at the Cotton Belt camp and Hillsboro wreck. At the plaza take an aisle past the motorcycle to the original rubber salvage. |
| Comanche Peak | 13 | Pass the live nest and loader for tools and a circuit board. The board retains its original ID, collision and reward. |
| Stockyards | 33 | Night Mail leads past a donor car to the repair shop. Mireles has a treatment station behind the desk and Navarro runs the auction counter. |
| Paluxy | 8 | The camera in the abandoned west-rim post points at the military crate. Retrieve water and circuitry, then return by the sheds and mine crossing. |
| Dealey | 16 | The vault filing bank leads to the payroll phone and typewriter. Recheck both salvage deltas on return. |

## Review the grade before integration

Please have the terrain owner review the paired `PADS` and `LEVELS` data
in `src/world/relief.gd` for Nuk-ee’s. No changes to terrain logic, roads,
rail, the bridge, Temple, actors, vehicles or saves. The plaza cut reaches
7.68 m. The 98 additional pump substitutions keep authored transforms
and IDs. World heights follow the new surface. Each box matches the
1.078 × 1.5932 × 0.7384 m pump instead of the older narrow fallback.

- The initial court left a shop threshold over 2 m high and the store
  corner over 3 m high. Shared foundations now support all four shop
  fronts, both arena walls and the store. These buildings remain sealed.
- A first cut blocked 79 four-wheel fits beyond the shops. A gradual
  north bank brought the worst sampled crossing from 19.65° to 11.14°.
  All 1,527 exterior poses, 11 parking spots and 18 sealed fronts passed.
- Keep the V8, Harkins desk and rubber pickup on their existing bindings.
  Their candidates failed access, pavement or contact. The Comanche
  interceptor has a custom model. Preserve it and the patrol.

## Reproduction notes

- `python tools/validate.py` and `python tools/world_intake.py list` passed.
  The first grade test had a GDScript inference error. Explicit typing
  fixed it. With `grade.gd`, 4,905 road, shoulder and edge samples and
  270 supporting lattice nodes matched at native precision.
  `plaza_save.gd` restored the prior player and dismounted buggy saves,
  walked out and remounted. Saving while driving remains disabled.
- `islands.gd` checks both the base vertices and the full projected box
  with the original 25 mm limit. All 120 passed, with one shared mesh,
  material and collision shape. The buggy cleared the 94 m lane.
- `model_audit.gd` passed all 77 models. All 179 repeats shared resources.
  All 151 textures are ≤2K and all 26 packed normal maps resolved.
  Four source materials use blend mode with opaque images. Keep the
  original maps. The 1,314,397 full-detail triangles span seven sectors.
- Some bookmark captures log resource leaks at shutdown. Earlier recording
  failed with exit 132 after a worker change. A fresh Mesa cache recovered
  the recording. The existing Harkins actor can be targeted but has no
  focus prompt.
- `plaza.gd` completed 8,139 walk ticks and five drives with no
  impacts. `bank.gd` passed a further 1,349 parking positions, three
  climbs or descents and the crossing behind the shops. Earlier scratch
  runs reported unexplained 8 HP loss behind the shops. Two instrumented
  repeats recorded two 4 HP attacks with matching cooldown, range and
  zero vehicle contacts. Any unexplained damage fails the drive.
- Fresh 77-file export passed the native resolver, import, both save
  comparisons, model audit, pump checks and plaza tests. The first
  highway test reached 9,500 m before the coach was attached. It failed
  the stream check. Two unmodified repeats passed all four checks at
  speed, each covering 2,491.1 m with <0.84 m lateral error. The
  65-object route passed on the same export. Review publication order
  in Waco before adding further small details.
- Clean source passed `python tools/validate.py`,
  `SKIP_WORLD_CAPTURE=1 bash tools/render_qa.sh` (12 frames) and
  `bash tools/verify.sh` (357/357 and strict data). Software Vulkan
  measurements do not cover mobile or Arc hardware.
- `ISOLATE_VIEWS=1 bash tools/render_qa.sh world` still reports
  `Unsettled sector highway_hero` in the stock capture helper before
  frame one. Leave the shared capture code for its owner. No world
  sign-off from that invocation.
