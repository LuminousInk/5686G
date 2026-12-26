---
name: aaa-realism-persistence
description: Run evidence-led source-faithful realism review loops for Godot 4.6 scenes and Blender assets.
---

# Aaa Realism Persistence

Original Godot 4.6 + Blender workflow adaptation. Inspiration and reference: [MengTo/Skills upstream](https://github.com/MengTo/Skills/blob/main/agent-skills/game-development/aaa-realism-persistence/SKILL.md), [repository MIT license](https://github.com/MengTo/Skills/blob/main/LICENSE), Copyright (c) 2026 Meng To. Actual upstream skill document and repository license inspected 2026-12-26; moving main reference, not immutable commit pin. No upstream implementation, samples, assets or text copied. No external service, spend or model acquisition.

## Workflow
1. Select an existing editable source asset and exact player scenario. Record commit, model/texture versions, ownership, camera, viewport, scene/time/light state and input sequence. Capture a baseline with actual game entry point; do not stage a synthetic screenshot as gameplay.
2. State a concrete visible target with source identity fixed: grounded scale, believable material separation, natural light, stable motion. Rank the most conspicuous defect. Declare one root-cause hypothesis and falsifying observation.
3. Work on a private asset derivative in Blender or a permitted scene resource. Make one purposeful change. Keep an unchanged comparison control; never change source material, shaders or camera in multiple places to hide a defect.
4. Recreate the original view and a challenging second route or viewing angle; test actual motion, source role/contact, viewport and frame-time on supported hardware. Compare before/after in identical conditions, with separate technical and visual findings.
5. Stop repeating an unsuccessful adjustment after two attempts; investigate actual asset loading, transform, scale, lighting provenance or representational limit. Preserve strongest proven baseline; park unresolved missing dependencies.

## Acceptance
Actual before/after matched native gameplay images, source/identity and scenario hashes, reproducible acceptance checks and measured frame cost. Technical success is not photoreal approval. Require independent whole-frame art judgement and no regression in play. If baseline or native entry point missing, deliver source-only review and explicitly HOLD live proof. No changes to rendering core or unauthorized external assets.

## References
- [Godot 4.6 scene import](https://docs.godotengine.org/en/4.6/tutorials/assets_pipeline/importing_3d_scenes/index.html)
- [Godot 4.6 AnimationTree](https://docs.godotengine.org/en/4.6/classes/class_animationtree.html)

Scope: instructions only. Do not write outside the permitted lane. If necessary gameplay or rendering integration is outside ownership, hand off a tested asset/report instead of changing it. No live execution claimed.
