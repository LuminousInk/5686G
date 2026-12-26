---
name: character-rig
description: Plan and verify source-faithful multipart human NPC rigs using Blender and Godot 4.6.
---

# Character Rig

Original Godot 4.6 + Blender workflow adaptation. Inspiration and reference: [MengTo/Skills upstream](https://github.com/MengTo/Skills/blob/main/agent-skills/game-development/character-rig/SKILL.md), [repository MIT license](https://github.com/MengTo/Skills/blob/main/LICENSE), Copyright (c) 2026 Meng To. Actual upstream skill document and repository license inspected 2026-12-26; moving main reference, not immutable commit pin. No upstream implementation, samples, assets or text copied. No external service, spend or model acquisition.

## Workflow
1. Pin approved human actor, model hash, source license, original appearance and reproducible existing scene/pose. Copy the source, never overwrite it. Record units, up/forward axes, rest/bind transforms and hierarchy.
2. In Blender, inventory meshes, materials, joints, weights, armature modifiers and nonfunctional costume attachments. Verify neutral mesh and joints before transfer; normalize deform weights and diagnose unassigned vertices. Keep source face, silhouette and distinctive outfit. Do not add new identities or change gameplay dimensions.
3. Export a separate GLB in agreed units/axes. Import using Godot's Skeleton3D, BoneMap/SkeletonProfileHumanoid when compatible. Resolve missing/duplicate mappings; bone names alone do not establish shared rest transforms. Retain animation clips and accessory tracks explicitly.
4. Compare neutral, walk, turn, crouch and stop. Inspect front/side/back foot plant, pelvis timing, visible outfit contact and seam behavior. Use AnimationTree as sole playback owner where configured. Independent actor instances must not share mutable pose state.
5. Keep native matched captures and measured rig/clip/source hashes; use a second lighting/viewport control. If same failure recurs twice, isolate one joint or rest-transform mismatch, not an unrelated cosmetic change.

## Acceptance
Original appearance and rest/rig ownership confirmed; no visible foot skating or body/clothing interpenetration in the tested poses; stable repeat and two instances; no missing tracks and no import warnings unresolved. Measure foot drift in world units against declared project tolerance rather than invent a limit. Player-scale visual review required. Report absent devices/target scene as HOLD, not a pass. No technical work on weapons or functional protective devices.

## References
- [Godot 4.6 scene import](https://docs.godotengine.org/en/4.6/tutorials/assets_pipeline/importing_3d_scenes/index.html)
- [Godot 4.6 skeleton retargeting](https://docs.godotengine.org/en/4.6/tutorials/assets_pipeline/retargeting_3d_skeletons.html)
- [Godot 4.6 AnimationTree](https://docs.godotengine.org/en/4.6/classes/class_animationtree.html)

Scope: instructions only. Do not write outside the permitted lane. If necessary gameplay or rendering integration is outside ownership, hand off a tested asset/report instead of changing it. No live execution claimed.
