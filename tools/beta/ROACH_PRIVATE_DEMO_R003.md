# Independent giant-cockroach private gameplay witness, R003

Not an authentic Fallout Radroach. Creator Drillimpact's independent CC BY 4.0 [Giant cockroach](https://sketchfab.com/3d-models/giant-cockroach-4b19ed8851f74c278eef835250a82896). Exact official 512 GLB sha256 b36decdfd285d848703d8d0de9a074b93fdb7686b5dd0a55dcc6407c59264cc6, 545408 bytes, 576 triangles, 38 joints and six creator-authored clips. No raw model bytes in Git; obtain original through official creator download or the owner's authorized private archive. Underlying rights and attribution must be preserved.

This source-only script was run against Dot's already-tested isolated private v0.1.7 project, **not the current owner branch**. It instantiates a single existing ghoul behavior in a private scenario, uses source clip names, preserves HP/profile/XP and original source geometry, and changes only that temporary actor's visual and fitted collider. No canonical save/world/actor change; no physical device or production release claim.

Run on the corresponding private project with `ROACH_GLB` absolute original path and `ROACH_PROOF=1` using Godot 4.6 --headless --path <private source> --script <this script>. R002 scale .4 failed fit; R003 scale .36 preserves proportions and keeps live envelope below 1m height. Actual death floor visual alignment remains HOLD (-0.255m), not claimed polished; existing defeat disables collision.

Actual output (exit 0):

```text
Godot Engine v4.6.stable.official.89cea1439 - https://godotengine.org

PASS exact private original roach SHA
PASS native direct GLTFDocument
PASS exact source single rig/player/mesh
PASS exact 38 original joints
PASS exact 576 source triangles
PASS actual native CPU weighted source groups
PASS native rest bounds match raw source within 1mm preview
PASS source authored giant_cockroach_armature|idle
PASS exact source duration idle
ROACH_NATIVE_CLIP_BOUNDS idle [P: (-1.071714, -0.018532, -2.085668), S: (2.143428, 1.418747, 3.189825)]
PASS source authored giant_cockroach_armature|walking
PASS exact source duration walking
ROACH_NATIVE_CLIP_BOUNDS walking [P: (-1.110293, -0.069576, -2.108252), S: (2.221378, 1.403212, 3.508164)]
PASS source authored giant_cockroach_armature|Attack
PASS exact source duration Attack
PASS source one-shot Attack
ROACH_NATIVE_CLIP_BOUNDS Attack [P: (-1.405309, -0.102924, -2.052712), S: (2.456925, 2.550826, 3.183267)]
PASS source authored giant_cockroach_armature|death_start
PASS exact source duration death_start
PASS source one-shot death_start
ROACH_NATIVE_CLIP_BOUNDS death_start [P: (-1.133279, -0.811892, -2.106677), S: (2.422173, 3.473872, 3.434741)]
PASS private roach collider calibration envelope
PASS source live idle/walking floor contact plausibility
ROACH_POST_DEATH_VISUAL_HOLD source floor displacement=-0.2552286028862
ROACH_PRIVATE_CALIBRATION {"box_center":"(0.05296, 0.459149, 0.127501)","box_size":"(0.905902, 0.918297, 1.262939)","death_floor":-0.2552286028862,"idle_walk_floor_range":0.0372686022520065,"not_canonical":true,"preview_floor_shift":0.0370526146888733,"scale":0.36,"source_live_max":"(1.111085, 2.447902, 1.399912)","source_live_min":"(-1.405309, -0.102924, -2.108252)"}
ROCKETBOX_ACTUAL_MOUNT_IDLE_PASS RocketboxExisting bones=81
ROCKETBOX_ACTUAL_MOUNT_IDLE_PASS RocketboxExisting bones=80
PASS actual private authored idle through existing Rig
PASS existing fictional ghoul HP/profile unchanged
PASS real existing pursuit uses authored walking
PASS existing virtual encounter event drives authored Attack
PASS unchanged existing event interval
PASS actual existing defeat drives original death_start
PASS existing cleanup after authored death
ROACH_PRIVATE_RESULT passed=26 failed=0
```
