---
name: game-vfx
description: Design and review nonfunctional game presentation effects in Godot 4.6.
---

# Game Vfx

Original Godot 4.6 + Blender workflow adaptation. Inspiration and reference: [MengTo/Skills upstream](https://github.com/MengTo/Skills/blob/main/agent-skills/game-development/game-vfx/SKILL.md), [repository MIT license](https://github.com/MengTo/Skills/blob/main/LICENSE), Copyright (c) 2026 Meng To. Actual upstream skill document and repository license inspected 2026-12-26; moving main reference, not immutable commit pin. No upstream implementation, samples, assets or text copied. No external service, spend or model acquisition.

## Workflow
1. Select a harmless visual game event (building placement, trade acknowledgement, steam ambience, surface step). Pin the actual event/state owner, sample start, world point and repeatable input trace. Preserve the simulation contract.
2. Plan one readable visual beat: anticipation when relevant, state acknowledgement, quiet recovery. Keep cue effect bound to an already resolved presentation event; never derive gameplay outcome from particles, animation or sound.
3. Prototype in Blender where mesh/animation is necessary; import with existing material conventions. In Godot consider GPUParticles3D with ParticleProcessMaterial for optional dust/steam or a simple mesh/animation for lower-end fallback. Respect existing lighting and renderer ownership.
4. Record captures at first event, peak and cleanup; use the real viewport and muted SFX/reduced-motion state. Pool or retire presentation objects on completion, suppress duplicate event IDs. Compare normal load and repeated events, ensure scene unload leaves no emitters.
5. If an effect fails twice, inspect event timing, depth and visible support first. Do not increase count or brightness blindly.

## Acceptance
Visual effect reads without audio, respects existing event identity and state, no duplicate/collateral presentation, no reduced-motion loss of essential state. Report p95 frame-time/active emitters and reproducible screenshots for actual device; threshold comes from project budget and baseline, not a fabricated benchmark. Never implement gameplay damage, aiming, real weapon behavior or functional weapons.

## References
- [Godot 4.6 scene import](https://docs.godotengine.org/en/4.6/tutorials/assets_pipeline/importing_3d_scenes/index.html)
- [Godot 4.6 GPUParticles3D](https://docs.godotengine.org/en/4.6/classes/class_gpuparticles3d.html)

Scope: instructions only. Do not write outside the permitted lane. If necessary gameplay or rendering integration is outside ownership, hand off a tested asset/report instead of changing it. No live execution claimed.
