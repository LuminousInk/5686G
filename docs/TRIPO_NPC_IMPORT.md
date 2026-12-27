# Roundhouse humanoid imports

Place a licensed binary glTF under `src/assets/characters/`. Each JSON mesh_path is a Godot resource path rooted at src. The default stems are ticket, dealer, super_mutant_skirmisher, super_mutant_brute and mutant_hound. Hostile vehicles go under `src/assets/vehicles/` as mutant_technical and mutant_rammer. Change the path in content/characters/yard.json or content/enemies/enemies.json to use a different file. An optional wave group mesh_path takes priority.

## Export and retarget

- Use metres, feet at the origin, +Y up, +Z forward and unit scale. Apply transforms in the authoring tool. Keep the foot offset within 2 cm. VisualRoot supplies the 180 degree Y rotation for Godot movement along local −Z. Avoid a second rotation on export.
- Deliver one Skeleton3D retargeted to SkeletonProfileHumanoid. If bone names differ, select the skeleton in Godot Advanced Import, assign a BoneMap with SkeletonProfileHumanoid, map the bones and reimport. Use the standard Hips, Spine, Chest, UpperChest, Neck, Head and paired UpperArm, LowerArm, Hand, UpperLeg, LowerLeg, Foot and Toes. The active ragdoll profile depends on these names and human proportions.
- Include an AnimationPlayer with in-place clips containing idle, run and attack in their names. Loop idle and run. Optional cover and stagger clips may supplement the physical reaction. The importer cannot create missing animations or a missing rig. Keep collision and controllers out of the GLB. Use textures at most 2048 pixels on either axis.
- Run `godot --headless --path src --import` then `bash tools/render_qa.sh` and `bash tools/verify.sh`. Check feet and facing at the Dealer and during wave three. A conforming rig needs no code changes. Missing humanoid enemies use a physical mannequin. Ticket and the Dealer retain their capsule fallback. The hound and vehicles use primitive fallbacks and skip humanoid physics.

## Hounds and vehicles

- Every hostile mounts under VisualRoot with the same 180 degree Y rotation. Export with +Z forward, feet or tires at y 0.
- Hounds are quadrupeds, so skip SkeletonProfileHumanoid and the BoneMap. Include idle, run and attack clips. Keep the body near 1.3 m tall to match the collider.
- Export a vehicle as hull and wheels only, about 1.9 by 3.8 m. The `mounts` list in enemies.json fits Gate 5 parts at fixed sockets: RoofMount (0, 2.08, 0), HoodMount (0, 1.27, 1.4), BumperMount (0, 0.69, 2) and ChassisArmor (0, 0.88, 0).

## Runtime

LimboAI v1.7.1 controls the state transitions. The checked-in Godot 4.6 GDExtension contains the Linux x86-64 editor and release libraries from the upstream zip with SHA256 ceb1757103744454d87ef12884e9d30978ff6edda6b4f09ff8da4d88e11a814e. Other platforms need their corresponding libraries from that release. Active Ragdoll v0.5.0 drives stagger and physical death on Jolt. Physical bones use collision layer 10. The combat capsule owns the single HP pool.
