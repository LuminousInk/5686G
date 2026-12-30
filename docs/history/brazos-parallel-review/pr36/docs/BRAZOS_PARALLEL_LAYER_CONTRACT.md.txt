# Brazos parallel layer integration contract

Base: `b660afa6eec0349d1b17e271ec54cdc5dc0c4b61`. This is a review-only composition of four isolated lanes; no owner runtime loader changes, source art redistribution, production approval, or device performance claim. Keep the original owner Boneyard sector and native Cutout test unchanged.

| Lane | Sole content path | Source/entrypoint ownership |
|---|---|---|
| Roads | `content/world_layers/brazos/roads.json` | Road source associations/reservations; original roads/pavement retained |
| Terrain scatter | `content/world_layers/brazos/terrain.json` | `src/world_layers/terrain/`; native brush generator and actual accepted instances, one MultiMesh |
| Buildings | `content/world_layers/brazos/buildings.json` | `src/world_layers/buildings/`; isolated project-native building |
| Props | `content/world_layers/brazos/props.json` | Existing authored anchor/source-member associations only |
| Integration | this document; `tools/world_layers/validate_brazos_layers.py`; `src/world_layers/integration/` | no writes to other lane code or shared game paths |

Every manifest uses schema `brazos-layer-v1`, its exact unique layer ID, and base commit. The original validator supports file-specific schemas at `tools/schemas/content/world_layers/brazos/<layer>.json`; no validator routing change is needed. Merge these branches only via review; do not merge the owner branch or enable generic archive mounts.

## Frame and instance records

Positions are Boneyard simulation metre coordinates (x east, z south); existing source anchor y is its authored terrain-relative offset, while new project-native y is actual measured simulation height. Rotations are degrees about +Y, scale is positive xyz. `bounds_local_min_m/max_m` are the untransformed local bounds: apply scale and yaw exactly once. Source extent units are not assumed metres. Instance IDs are unique across the four layers; each original authored slot can be owned by at most one association.

Fields: `instance_id, source_id, source_sha256, position_m, rotation_y_deg, scale, bounds_local_min_m, bounds_local_max_m, collision_role, road_exclusion, rights_status, native_status, placement_mode`.

* `reference_only`: no actual scene mount, collisions or source replacement. Metadata only.
* `existing_placeholder`: exact `authored_instance_id`, original pose, local fallback footprint, collision role preserved; no extra duplicate actor/model. No source import into live game. Road exclusion is `preserve_existing_footprint` or a boolean.
* `new_project_native`: actual independently authored/tested project-native geometry only; positive bounds, source-code pin, separate integration entrypoint; `road_exclusion:true`. New collisions are either `static_box` or `segmented_static` with every actual local box listed; collision-free visuals use `none`.

Roblox/third-party source ID, exact private source hash, actual native whole-file import, exact member/group fit, legal permission, authored fallback, and active placement are **independent fields**. A/B tags are triage labels, not rights/adoption. Public-safe rows may omit private source SHA only under rights HOLD; a local private QC receipt may resolve exact identity, otherwise HOLD. Group proof identifies exact source subgroup/triangle/vertex/bounds and its actual native receipt; whole-pack load never proves group fit. No private source paths, raw binary data, or private access URL belongs in Git. No original Fallout authenticity/commercial rights claim.

## Compose and verify

Order: roads (existing collision and reservations), terrain scatter (existing terrain; visual-only), buildings (separate native geometry), props (existing anchor references). No gameplay systems, shared owner asset resolver, collision generation, source catalog adoption or project.godot are overwritten. Generic archive mount is specifically prohibited because fallback-only collision adjustments differ from mounted paths.

Static gate pins the exact owner Boneyard/asset manifest/Cutout test, checks original anchor bounds and ownership, actual private QC input+native log source association, exact private group fit receipts when available, and conservative rotated AABB collision/road exclusions. It uses the actual authored access lane and Cutout route waypoints; its added design clearance is conservative, not a measured vehicle/capsule sweep. Existing terrain and props are not added as duplicate colliders. Multiple segments within one original shelter may meet/overlap; cross-instance intersections are rejected.

The terrain configuration remains brush definitions and an empty instance array, never fabricated 84-cap placement rows. Integration enriches a separate private plan with exactly the native accepted tufts from the actual 188-ray receipt, and regenerates/compares those rows using its real generator. The buildings stage uses the actual separately owned builder and lists the 5 measured collision boxes, not a guessed solid shell. Roads remain reference-only if native support or fit is HOLD. Props native group fits are isolated source fit proof, not actual source visual replacement.

From a disposable **combined staging copy** of the exact base with reviewed lane files:
```sh
python tools/world_layers/validate_brazos_layers.py --base . \
  --qc-dir <private-qc-receipt-folder> \
  --layer content/world_layers/brazos/roads.json \
  --layer content/world_layers/brazos/terrain.json \
  --layer content/world_layers/brazos/buildings.json \
  --layer <props-private-verified-manifest> \
  --terrain-native-log <actual-terrain-native-receipt-log> \
  --props-native-log <actual-props-native-receipt-log> \
  --plan-out <new-private-plan.json>
godot --headless --path src --fixed-fps 60 \
  --script res://world_layers/integration/brazos_native.gd -- <absolute-private-plan.json>
```

The native witness executes the original stock drive baseline, then stages reviewed independently owned native additions under separate roots. It compares the original 14 authored anchors and exact collider shape identities/transforms/sizes, actual access support rays before/after, and native new segmented-box/visual envelopes. It executes the unchanged real Cutout walk, salvage, and save restore; stage roots are freed. This is not a composed vehicle-drive or device/render/FPS claim. If any actual group/source/native support/shape/route proof fails, HOLD the candidate; no fallback hiding, invented source geometry, relaxed gate, or owner adoption.

Private receipts remain local or owner-authorized private storage, not Git. The source-only integration branch does not itself contain the other lanes, so run the integrated entrypoint only on a disposable composed staging tree. Source-only schema validation alone is not native evidence.


## Verified combined candidate receipt

Review dependencies: props [#32](https://github.com/LuminousInk/5686G/pull/32), buildings [#33](https://github.com/LuminousInk/5686G/pull/33), terrain [#34](https://github.com/LuminousInk/5686G/pull/34), road reference-only commit [c5bed91](https://github.com/LuminousInk/5686G/commit/c5bed91dcf9ecff01393cadabeee33aa8167ab4d). These are separate review branches; this integration branch does not merge them or replace any owner paths.

Actual disposable combined candidate, Godot 4.6, fixed 60 Hz:

* Project content validator: 48 PASS.
* Static integration: four ordered layers, 36 placements (27 accepted tufts, 1 shelter, 8 original anchors), 2 reference-only road candidates, 5 new segmented shelter collider boxes. 814 exact native whole-file QC evidence rows indexed; zero source-association holds in the private receipt comparison. No rights clearance inferred.
* Native stage: all 14 existing authored nodes retained; 27 accepted tufts/81 triangles in 1 collision-free MultiMesh; 1 actual project-native shelter; 8 exact original prop anchors. 21/21 original access support rays unchanged.
* Original real Cutout traversal after staging: 4,899 walk ticks, 299 unobstructed mast-crown samples, salvage and save restore succeeded, ordinary interaction re-entered parked buggy. Original stock drive-in happened before staging.
* Native result: PASS. Not a composed vehicle-driving test, native renderer/device/FPS claim, source-art adoption, or owner-world deployment.

The combined test used private local QC inputs; they are deliberately not committed. This source-only branch contains only the integration contract, static gate and native witness. Lane source reviews and integration remain reversible and separately owned.
