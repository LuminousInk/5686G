# Original uniform and motion audit

[Launch tree](https://github.com/LuminousInk/5686G/tree/8847f387e197baad0f6d4d7ecfc0413e1ed6815d) · [source pins](../../src/tests/mutant_lab/roster.json) · [first coordination note](https://github.com/LuminousInk/5686G/issues/1#issuecomment-8136581140)

## What can be used

The owner supplied original Texas Field Crew art. Its OPEN-ME and THIRD_PARTY_NOTICES files identify the [MakeHuman Community hm08](https://github.com/makehumancommunity/makehuman/tree/a8bc2d54ff0ac92e78ff71431b1023eda42bf482/makehuman/data) head source as CC0. Treat the finished uniforms, artwork, textures, equipment, motion and all derived assets as private project material. There is no general CC0 license for the cast. The scene loads only verified archives prepared locally.

| Key | Owner label | Source vertices | Triangles | Surfaces |
| --- | --- | ---: | ---: | ---: |
| austin-1 | Austin Civic Mutants | 52,294 | 57,180 | 11 |
| austin-2 | Nightkin Peacekeepers | 59,569 | 65,872 | 11 |
| crusher-1 | San Saba Mutineers | 56,919 | 61,212 | 11 |
| crusher-2 | Nightkin Scouts | 59,569 | 65,872 | 11 |
| ironmongers-1 | Battlewagon Crew | 56,287 | 61,272 | 12 |
| ironmongers-2 | Forge of Giants | 49,160 | 51,312 | 11 |
| shale-1 | Attis Warband Veterans | 52,089 | 57,212 | 11 |
| shale-2 | Stockton Vats Overseers | 61,932 | 63,904 | 11 |

Eight labels resolve to seven distinct position/index streams. Austin-2 and Crusher-2 share the exact same shape. Geometry hashes alone do not establish visual variety. Judge the hood, optics, loadout and outline at game distance. Shale-2 has different limb and torso scales.

## Native evidence

Godot 4.6.stable.official.89cea1439 loaded each external glTF at unit scale via GLTFDocument. Each has one Skeleton3D with 20 binds, one skinned costume and an AnimationPlayer. Each original clip has 40 channels. Watch spans 121 samples over 4 seconds. March spans 37 samples over 1.2 seconds. Only duplicates in the lab preview library loop.

The source witness read all nine material-bound texture tiles back from Godot, compared decoded RGBA bytes and checked native UVs against the input stream. Vector coordinates, lengths, joint indices, weights and winding-adjusted triangles are checked separately. The local -Z body has exactly one 180° Y rotation at VisualRoot for +Z art.

Both the headless and Forward+ software Vulkan passes compared **70,755,402** skinned vertex samples. Maximum native versus source distance was **0.000463 mm**. The minimum skinned vertex per frame was 0.100 mm above grade for Watch and 0.090 mm for March. Both motions closed at the loop boundary. The 20 mm floor gate checks the lowest point on level ground. It does not measure stride drift, stairs or armor contact.

The audit uses the actual native AnimationPlayer, Skeleton3D transforms, Skin bind poses and imported mesh arrays. Python performs the weighted vertex evaluation independently on these streams and on the source glTF. This measures CPU pose equivalence. Inspect rendered frames separately for lighting and deformation.

## Retarget boundary

The project’s [standard humanoid contract](../TRIPO_NPC_IMPORT.md) assumes connected hips and torso, named head and toe bones and an UpperChest ragdoll. These rigs branch at the root. Field kit drives Hip and both leg chains. Chest drives Neck and a separately scaled Armament → Spine branch with the shoulders and a sibling Weapon joint. There is no standard UpperChest or toe chain.

Keep a positive-X left side, maintain the supplied nonuniform rest scales, and preserve both hand contacts with the independent Weapon transform. A generic humanoid name substitution would distort the lower body and release the grip. Never enable the shared humanoid ragdoll on this palette. The source carries Watch and March only.

## March on level ground

March is an in-place cycle. The native preview moves the capsule forward, projects the actual displacement onto its forward axis and inverts a half-step distance curve to choose the animation time. The curve uses the depth scale on Field kit and a measured correction through the toe roll. Reproduce the calibration with `stride.py`. It evaluates the owner's weighted boot surfaces at eight substeps per source frame. No root keys or source clips change.

| Uniform | Distance per cycle | Nominal speed | Mean forward slip, linear → matched | Peak stance shift, linear → matched |
| --- | ---: | ---: | ---: | ---: |
| Austin-1 | 1.25470 m | 1.046 m/s | 58.006 → 4.904 mm/s | 22.529 → 13.707 mm |
| Shale-2 | 1.10062 m | 0.917 m/s | 51.017 → 4.395 mm/s | 19.682 → 11.864 mm |

The witness compares the same displacement at 60 physics ticks per second. Mean slip weights each material point by proximity to the lowest boot surface, using a Gaussian with weight 1/e at 1 mm. Peak shift tracks horizontal displacement of a single material point from its first tick within 1 mm of grade, including plants that cross the loop boundary. During double support both boots briefly roll in different directions. Residual sliding is measurable. Across eight bodies the minimum boot height ranged from −0.196 to +0.090 mm. This test covers straight travel, a level floor and capsule contact.

`Stride.footfall(side, at_metres)` emits once per forward crossing. The original first planted keys are left at frame 8 and right at frame 26 of 36 at 30 Hz, with frame 0 at the loop start. Use distance crossings for playback, since the corresponding time changes with speed and obstruction. Pause, manual frame stepping and a complete stop produce no sound events. No audio samples are included.
