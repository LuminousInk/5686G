# Private rig inspection in Godot 4.6

The isolated scene in `src/tests/mutant_lab` reads **one explicitly supplied local GLB**. It has no default character. The previous roster and travel calibration have been retired. The game, release packer, save system and central test runner do not load this scene.

Keep the model, source receipt, checksums, measurements, captures, clips and logs outside Git. The owner must supply the exact authorized file and expected digest through a private channel. A hash verifies identity. It cannot establish rights to distribute the artwork.

For a denser surface on the verified rig, follow the [display guide](detail.md), then run the [equipped contact check](wardrobe.md#check-the-actual-display-geometry) and [interactive heat review](heat.md) with that same display pin.

Compare multiple outfits with the [private lineup viewer](lineup.md). Each wearer uses one verified display on its own skeleton.

Check [held equipment](equipment.md) on individual wearers, then use the [firing line](firing_line.md) to try the group dodge drill.

For an equipped encounter, start with [close quarters](clash.md). It connects a chosen opponent's approach, swing, gunfire, weapon reload and defeat in one disposable session. The [group rehearsal](fall.md#playable-session-rehearsal) remains available with all six shooters.

Enable [spatial sound](audio.md) to hear the five weapon patterns, armor contacts and landings in either scene. The separate mobile setting enables [texture limits](wardrobe.md#optional-mobile-texture-profile), [distance-based idle timing](guard.md#distant-idle-poses) and [lighter distant shadows](guard.md#distant-shadows).

For the [outdoor rehearsal](outdoor.md), load a disposable host session with the approved sector and its current paths. The stationary [return-fire exercise](outdoor.md#return-fire-with-the-session-weapon) gives the player normal hit confirmation and allows the actors to respond to real shots.

## Run from a source checkout

Use Godot 4.6 stable and the project renderer. In a private shell set `MUTANT_LAB_SOURCE` to the absolute path of an external, self-contained GLB and `MUTANT_LAB_SHA256` to its expected digest. Use real absolute filesystem paths outside Git for source, temporary files and captures. The lab rejects linked paths and Godot virtual paths. Do not place values in project settings or versioned scripts.

```sh
godot --headless --path src --import
godot --path src res://tests/mutant_lab/range.tscn
```

The loader reads the file once, verifies the bytes, checks the GLB header and rejects external resource references. Godot imports the verified buffer directly. The viewer requires one skin, one skeleton, an animation player, indexed triangular surfaces and images no larger than 2K. It retains the source hierarchy, units, UVs, animation resources and bind order. One half-turn at VisualRoot converts the visual's +Z facing for a local −Z body.

| Input | Action |
| --- | --- |
| Mouse, W A S D, Shift | Look, walk, sprint using the project FPS controller |
| Wheel, Q / E | Zoom or rotate the subject |
| P, T | Pause or toggle quarter speed |
| ← / → | Pause and move one 60 Hz sample |
| M | Compare the specular/glossiness preview with the imported material when available |
| Space | Select the next clip or restart the only one |
| R, H | Restore the FPS view or hide the overlay |
| Escape, left click | Release or recapture the mouse. Escape again exits. |

The subject has the standard evaluation capsule. It is independent of the visual rig. Check fit before any gameplay handoff. The viewer seeks the original clips manually and wraps the preview clock without changing imported loop settings.

## Source material review

For supported opaque, double-sided materials, the graphical lab opens with the original diffuse, specular/glossiness, normal and optional emission maps. It uses an in-memory override per surface. Press **M** to restore Godot’s converted material. This leaves the GLB and imported materials unchanged. The glTF conversion warning can still appear during import. Unsupported configurations retain the imported material and omit the toggle.

The preview follows the [glTF specular/glossiness factors](https://github.com/KhronosGroup/glTF/blob/main/extensions/2.0/Archived/KHR_materials_pbrSpecularGlossiness/README.md) for UV0 with repeating, trilinear sampling. It reads color channels in linear light and keeps gloss alpha linear. It accounts for emissive strength and builds mip chains without flipping the base image. The shader approximates colored reflectance using luminance and the [Forward+ dielectric equation](https://github.com/godotengine/godot/blob/4.6-stable/servers/rendering/renderer_rd/shaders/scene_forward_lights_inc.glsl#L56). It cannot retain specular tint or reflectance above 0.16. It keeps both material sets resident for comparison. Profile memory separately before any runtime handoff.

## Checks

After importing, run these two checks on the intended host checkout. Neither requires private inputs. The first loads every lab script and packed scene under the host's global class list. It flags script aliases that shadow host types, even when a playthrough skips the affected panel. The second exercises native panel layout and controls. Treat parse or compile errors in the log as failures even if the editor import succeeded.

```sh
godot --headless --path src -s res://tests/mutant_lab/compile_witness.gd
godot --headless --fixed-fps 60 --path src -s res://tests/mutant_lab/panel_witness.gd
```

The optional Python comparison requires NumPy and SciPy. Keep the system temporary directory outside the repository.

```sh
python tools/validate.py
bash tools/verify.sh
godot --headless --path src -s res://tests/mutant_lab/inspect.gd
python tools/characters/mutant_motion/audit.py
```

The scene check covers eye height, facing, clip motion and single-sample stepping. The Python check reads native surfaces, canonicalizes winding and compares positions, UVs, joint indices and weights against the GLB. It evaluates each channel at its own timestamps, composes parent transforms and inverse binds, then compares every weighted vertex against the Godot skin palette at 60 Hz. The native comparison uses temporary local files. The tolerance is 0.25 mm. It reports the lowest and highest point per clip without applying a floor offset.

The comparison currently needs a common skin, named LINEAR clips, four influences per vertex and inactive morph targets. It rejects unsupported data. Its CPU checks cannot establish material fidelity, armor clearance or collision parity. Inspect engine warnings and rendered output separately.

For private graphics checks, use a real rendering device and a fresh external directory. On a software Vulkan host, prefix the graphical commands with `xvfb-run -a`.

```sh
capture="$(mktemp -d)"
godot --path src --audio-driver Dummy --resolution 1280x720 --fixed-fps 30 \
  -s res://tests/mutant_lab/inspect.gd -- "$capture"
godot --path src --audio-driver Dummy --resolution 1280x720 --fixed-fps 30 \
  -s res://tests/mutant_lab/material_witness.gd -- "$capture"
python tools/characters/mutant_motion/audit.py --rendered
```

Run the material check only on a supported specular/glossiness source. It decodes the embedded PNG or JPEG data a second time, compares every base pixel and checks mip levels. It exercises the viewer’s material key twice and verifies the surface references, skeleton and camera throughout. The optional images are for human comparison. Temporal antialiasing can vary between frames.

The fixed simulation rate makes captures repeatable. Use real elapsed time on the intended hardware to measure performance.

## Checking a custom rig

`audit.py` validates the full native bone hierarchy and global rests, including helper nodes outside the skin palette. It checks inverse binds separately, then tests each positive vertex influence and the blended rest surface against the authored mesh transform. Unweighted controls still matter for the hierarchy. The comparator also checks original normals and tangents when supplied. Godot packs these directions, so the vector tolerance is 0.0004 and tangent signs must match exactly.

Use a private terminal to inspect the palette. Do not paste its output into a public review.

```sh
python tools/characters/mutant_motion/rig.py --list
python tools/characters/mutant_motion/rig.py --roles "$MUTANT_LAB_ROLES"
python tools/characters/mutant_motion/rig_controls.py --roles "$MUTANT_LAB_ROLES"
```

Set `MUTANT_LAB_ROLES` to the absolute path of a private JSON object. The `expected` field holds the source SHA-256. The `roles` object maps each anatomical role to the zero-based `skin` index printed by the list command. Node and native bone indices can differ from skin indices. Review left and right in the source’s +Z forward, +Y up frame before assigning roles.

| Group | Roles |
| --- | --- |
| Torso and head | `hips`, `spine`, optional `mid_spine`, `chest`, `neck`, optional `neck_end`, `head` |
| Each arm | `scapula`, `upperarm`, `forearm`, `hand` |
| Each leg | `thigh`, `calf`, `foot`, `toe` |
| Optional twists | Add `_twist1` and `_twist2` to an upperarm, forearm, thigh or calf role |
| Optional digits | `thumb`, `index`, `mid`, `ring` or `pinky`, followed by 1, 2 and 3 |

Prefix each limb, twist and digit role with `l_` or `r_`. A supplied twist or finger chain needs all its segments. Each role must be unique and descend from its anatomical parent. The validator cannot infer the correct role from a name or certify motion quality. The optional controls exercise the validator using in-memory changes after a native import. They require authored normals and tangents.

## Measuring floor and body contacts

Run the rig checks first. This optional measurement uses the same native palette and Blender’s triangle BVH. Provide a local Blender executable on PATH or use `--blender`. Allow temporary disk space for one clip of skinned points at 24 bytes per vertex per sampled pose.

```sh
private_run="$(mktemp -d)"
python tools/characters/mutant_motion/contacts.py \
  --roles "$MUTANT_LAB_ROLES" --report "$private_run/contacts.json"
```

The command only writes a report when given an unused path outside Git. Report ranges are inclusive, zero-based 60 Hz sample indices. A completed run means the measurement succeeded. Review contact results separately.

- Each vertex contributes to body regions through its actual weights. Helper chains inherit the nearest mapped ancestor. The region with the most total influence across three corners owns the triangle.
- Shared corners are excluded. Vertices split for UVs or materials qualify as a shared corner when their rest points are within 0.01 mm and the difference in every joint weight is at most 0.00002.
- The report separates same-region pairs from cross-region overlaps. Peaks count intersecting triangle pairs. A resting hand can intersect a hip, and internal facial geometry can overlap. Counts alone measure neither penetration depth nor visual severity. Regions can include clothing attached to the same surface. Separate armor needs its own fit check.
- When triangles move together under a single rigid transform, rounding in a world-space test can change a near-contact result. `new_same_region_ticks` retains the raw count of samples where an internal pair appears that was absent in the first pose. The report also counts samples with new rigid pairs and with new deforming pairs. A sample can contain both. The rigid classification requires all six vertices to have exactly one identical, full-weight bind in the source and the native mesh. At every pose the bind must preserve orientation and a constant uniform scale within a normalized Gram matrix tolerance of 0.00001. Everything else stays in the deforming set. Cross-region overlaps always count.
- The ground plane is Y = 0. The sole sample includes vertices within 20 mm of each foot’s lowest rest vertex. A point within 12 mm of the plane contributes to contact. Horizontal slip uses consecutive samples of the same point and starts a new reference on each landing. Inspect minimum Y independently for floating or penetration.
- Use the original timeline to choose a clear transition window. Test any derived take, including its blends and displacement, against the same measurements before expanding the move set.

## Comparing camera hits to movement collision

The movement capsule can disagree with a posed silhouette. This opt-in test leaves the shared controller, body shape and damage rules alone. Run both modes on the same input when a graphical renderer is available.

```sh
godot --headless --path src -s res://tests/mutant_lab/fit_witness.gd
godot --path src --audio-driver Dummy -s res://tests/mutant_lab/fit_witness.gd
```

The witness samples three moments at two headings per clip and sweeps a central grid of camera rays. It checks the original triangle order against the partition, each posed corner against its bounds and the closest hit against a full triangle scan. It counts capsule misses and extra hits for review. Both modes use the existing session ray method with the world and Jolt active. Near cover and exact ties take priority over the subject. A wall behind the subject, a short segment, a hidden actor and a disabled collision layer exercise the other cases.

Only the graphical path checks against Godot’s baked mesh. The maximum accepted vertex difference is 0.4 mm. Headless rendering has no registered render skeleton for that operation. The full scan uses the original indices and unsnapped positions. Godot’s [TriangleMesh](https://github.com/godotengine/godot/blob/4.6-stable/core/math/triangle_mesh.cpp#L136) snaps positions, which can change a grazing hit.

`skin_query.gd` is a lab helper for a single visible, opaque actor with one skin, four or eight influences per vertex and no active blend shapes. It assumes immutable mesh and bind data after setup. It sorts nearby triangles once, refits groups of nearby triangles as needed and only evaluates smaller bounds for groups reached by a ray. For each camera shot, pass `shot(body, origin, end, world)` the nearest world hit with the movement body excluded. It refreshes the current skeleton and only deforms candidate vertices. Match the armory’s collision mask and exclude the shooter as usual. The result identifies one collider with a position and normal. There is no damage multiplier or body-part routing. Batch checks using `segment()` must first call `refresh()` and keep the pose fixed. Unsupported poses cannot provide a surface hit.

## Preparing a motion library

The [motion manifest](../../tools/characters/mutant_motion/motion_sources.json) identifies two CC0 sources and the optional MIT decoder. It includes the original and prepared digests. Download only the required files to a separate working directory. The helper works offline and refuses to overwrite a file. It never edits a source or searches for a character.

- [Mesh2Motion](https://github.com/Mesh2Motion/mesh2motion-app/blob/342da14956893dab0d2a4687588c2ce09f423e01/LICENSE-CC0.MD) publishes compressed [motion data](https://raw.githubusercontent.com/Mesh2Motion/mesh2motion-app/342da14956893dab0d2a4687588c2ce09f423e01/static/assets/human/animations/hit-chest.glb). Godot 4.6 rejects the required meshopt extension. Supply the original GLB and [meshoptimizer 1.3.0 package](https://registry.npmjs.org/meshoptimizer/-/meshoptimizer-1.3.0.tgz). The script verifies the package, decoder module and license before running the decoder with Node.js in a temporary directory. No package installation or lifecycle scripts. Tested with Node 24.
- [Quaternius](https://quaternius.com/packs/universalanimationlibrary2.html) supplies the Universal Animation Library 2 Standard ZIP. Use the free Standard archive. The helper checks its CC0 license and reads only the specified in-place Unreal/Godot GLB. Keep the library separate from the subject.

Use absolute paths outside Git. Set `MOTION_DIR` to the directory holding your original files. Use a fresh output directory for each run.

```sh
tool=tools/characters/mutant_motion
takes="$(mktemp -d)"
python "$tool/prepare.py" hit-chest \
  --original "$MOTION_DIR/hit-chest.glb" \
  --decoder "$MOTION_DIR/meshoptimizer-1.3.0.tgz" --output "$takes/hit-chest.glb"
python "$tool/donor_audit.py" hit-chest --motion "$takes/hit-chest.glb"

python "$tool/prepare.py" ual2-standard \
  --original "$MOTION_DIR/Quaternius-UAL2-Free-Standard-CC0-43-Animations.zip" \
  --output "$takes/ual2-standard.glb"
python "$tool/donor_audit.py" ual2-standard --motion "$takes/ual2-standard.glb"
```

Add `--rendered` to either audit to require a graphics device. The library stays hidden. Both modes compare the native skeleton with independent glTF sampling at 120 Hz, including 24 and 30 Hz source keys. The audit checks joint positions, basis rotations and relative scales at each sample. Limits are 0.25 mm, 0.05° and 0.0001 respectively. The reader respects STEP keys and uses quaternion spherical interpolation on LINEAR rotation tracks.

Two import details matter. A 60 Hz bake missed some 24 Hz key times, producing up to 6.043 mm of error on the reaction. A 120 Hz bake retained the keys. Godot also inferred looping from clip names and wrapped exact endpoint seeks to zero on several Standard takes. The audit samples nonlooping copies to compare the final authored frames. Original resources keep their playback settings.

An import check establishes only that the donor motion can be read. Direction, stature, limb length, contact, timing and the target's weighted surfaces all need separate checks before an action is suitable for the lab.

For the first stationary motion, see [Adapting a stationary reaction](reaction.md).

See [private wearable fitting](wardrobe.md) for the optional neutral garment, comparison scene and contact witness.

See [heat effects](heat.md) for optional pinned garment sockets, distance controls and graphical verification.

For the equipped lab, start with [the lineup](lineup.md) and [two-hand equipment](equipment.md).
The [firing line](firing_line.md) and [approach range](approach.md) use the same actors.
See the [stride](stride.md) and [impact](impact.md) guides for their offline fitting checks.
