---
name: video-to-animations
description: Author harmless character and environment animation from user-provided video observations using Blender and Godot 4.6.
---

# Video To Animations

Original Godot 4.6 + Blender workflow adaptation. Inspiration and reference: [MengTo/Skills upstream](https://github.com/MengTo/Skills/blob/main/agent-skills/game-development/video-to-animations/SKILL.md), [repository MIT license](https://github.com/MengTo/Skills/blob/main/LICENSE), Copyright (c) 2026 Meng To. Actual upstream skill document and repository license inspected 2026-12-26; moving main reference, not immutable commit pin. No upstream implementation, samples, assets or text copied. No external service, spend or model acquisition.

## Workflow
1. Use only authorized local visual reference or clearly cleared footage; no music extraction or protected reconstruction. Record source hash, frame-rate and exact presentation timestamps. Obtain action requirements and target human rig. Use walking, locomotion, gesture or benign object interaction.
2. Build a timestamped observation table (frame, visible landmark, planted foot, body orientation, uncertainty). Distinguish occluded depth or offscreen contact from witnessed facts. Do not claim a still implies timing.
3. In Blender author an Action from source-observed timing, using the existing rig/rest axes. Retarget only approved motion; align visible landmarks and planted foot, preserve source character proportions. Store explicit clip start/end and loop/contact markers.
4. Export separate GLB, import BoneMap as appropriate and compare AnimationTree playback at normal speed, slow motion and paused points. Where the owner allows, animation playback consumes authoritative existing game state; marker callbacks are presentation-only. Keep actor clips independent.
5. Test transition back to idle, interruption, loop seams, two instances and source pose comparison. Label unobserved angles and speculative timing; do not silently invent missing clips.

## Acceptance
Pin source video and reference times; actual target rig/clip hashes, matched contact frames, timing drift and ground-contact checks requested from actual native playback. Report missing rig/video or unavailable runtime as HOLD. No real weapon movement/tactics, no external protected video/audio, no music import.

## References
- [Godot 4.6 skeleton retargeting](https://docs.godotengine.org/en/4.6/tutorials/assets_pipeline/retargeting_3d_skeletons.html)
- [Godot 4.6 AnimationTree](https://docs.godotengine.org/en/4.6/classes/class_animationtree.html)
- [Godot 4.6 scene import](https://docs.godotengine.org/en/4.6/tutorials/assets_pipeline/importing_3d_scenes/index.html)

Scope: instructions only. Do not write outside the permitted lane. If necessary gameplay or rendering integration is outside ownership, hand off a tested asset/report instead of changing it. No live execution claimed.
