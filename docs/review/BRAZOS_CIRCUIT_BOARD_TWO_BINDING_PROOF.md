# Circuit board source intake — actual two-binding native streaming A/B

Exact world revision: c9ae15e781d6064f7afb22a706246a609a5f0962. Independent isolated copy, no changes to world owner branch. [Poly Haven Circuit Board, Benny Weimer, CC0](https://polyhaven.com/a/circuit_board). All five creator source files acquired normally and matched existing byte/MD5/SHA-256 pins. Existing packer derived exact 4,142,884-byte GLB SHA-256 `012f9fa7d520661d7c12f5e337eee1fa9ed4f110a737a9c8297075816c711ca0`. Raw GLB and Godot 4.6 native import passed. No asset binary committed.

The exact source tag is LS-7E904C6F73, prop.circuitry. On this world revision the two bindings are homogeneous and the source-only manifest must enumerate BOTH:

- content/zones/comanche_peak.json:circuitry_06
- content/zones/boneyard.json:cutout_set

[Native two-binding source-local fit witness](https://github.com/LuminousInk/5686G/blob/44e2aee09fc5cb3961f4c9716391d7b8d3e82a75/docs/review/CIRCUIT_BOARD_TWO_BINDING_NATIVE_WITNESS.gd.txt) passed: one mesh, two surfaces, 14,430 triangles; four native 1024px decoded texture objects; no auto scaling; both same original BoxShape3D, source visual size .403506×.078296×.397384m and source minY −.006042m. Receipt SHA-256 `dd7b272694b0146c2ec48780fb5e8fd08a100f3e3f22741c636128ec383d011d`.

[Actual sector publisher A/B witness](https://github.com/LuminousInk/5686G/blob/76a3e528e30fc9d7a478e2e5a38bcb1a825ceae2/docs/review/CIRCUIT_BOARD_STREAM_WITNESS.gd.txt) verified both original fallback and actual resolved source across two live sector requests with unchanged source placements, original local collider center and extents, sector-child counts and inventory. Native engine, no graphical game frame.

| Instance | Actual streamed position (m) | Yaw | Collider size (m) | Sector children | Geometry |
|---|---|---:|---|---:|---|
| boneyard_cutout_set | (96, −0.27, −92) | 14° | .414×.073×.398 | 15 | 12→14,430 tris |
| comanche_peak_circuitry_06 | (−3187, .637516, −3700) | 0° | .414×.073×.398 | 8 | 12→14,430 tris |

Fallback native log SHA `653e4700432689a3182292931f019839be3690fbb1e94f22ee12a1d07fd589f1`; resolved source native log SHA `701145aee6198904b54bb61248f436ddc249a0845cee446be0e2966ff37cd2ba`. Both zero failures. Separate Blender source inspection shows recognizable computer motherboard; not necessarily final retro-Fallout art. Mobile draw/texture budget and actual route playtest/visual review remain HOLD; 14,430 triangles for this small prop require deliberate use, no bulk placement. No terrain changes, no gameplay reward changes, no automatic adoption.

Owner next: update the existing intake record to include both exact bindings, rerun scoped audit/packer, preserve existing data/scale/colliders, verify actual in-world route and rendering with graphical evidence, then decide art suitability. No existing evidence hashes rewritten.