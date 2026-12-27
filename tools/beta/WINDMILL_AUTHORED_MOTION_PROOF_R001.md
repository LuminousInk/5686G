# R001 — authored windmill motion proof (optional private intake)

Asset: [Rural Windmil, dbPieter](https://sketchfab.com/3d-models/rural-windmil-89ed36cc8b30449b8f863cb325185557). Source receipt reports CC BY-SA 4.0, UID `89ed36cc8b30449b8f863cb325185557`. Exact private GLB SHA-256 `a0a2683624ad0020a57a19937f0eef31d38887ab1fc90cefeb44247e55a41fff`, 16,075,560 bytes, 6,222 source triangles. Verify attribution and applicable share-alike obligations before any public distribution. Source bytes not included.

Godot v4.6.stable.official.89cea1439, headless GLTFDocument ingest in isolated project: **9 passed, 0 failed**. One original source armature, 4 joints (`_rootJoint`, `VerticalRotation_00`, `FanRotation_01`, `FanRotation_end_02`), one authored animation `WindMill Armature|WindMill ArmatureAction_001`, duration 12.5 s, 3 tracks. Native fan bone comparison measured 3.13883 radians relative to starting pose at 95% of clip. No added motion, mesh or texture changes. Scene teardown verified.

Reproduce with your separately authorized exact source file: `GLTFDocument.append_from_file`, `generate_scene`; attach to isolated SceneTree, locate `Skeleton3D` and `AnimationPlayer`, play the non-RESET clip, seek 0 and 0.95 times duration with update=true, compare `get_bone_pose_rotation(FanRotation_01).angle_to()`; assert >0.2 rad. Check SHA, one skin, one player, nonempty tracks, motion, teardown. Run `godot --headless --path <isolated project> --script <witness.gd>`.

This is an animated environment candidate, not a gameplay build, installed addon, world placement, mobile FPS result, or permission to redistribute raw files. No owner branch changes.
