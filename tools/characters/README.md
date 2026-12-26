# Ashfall / Fallout: Lone Star — character factory (isolated template)

**Not an integrated asset or approved visual replacement.** Exact foundation commit 493f4a87133ff95d286ec2c4a47dfb47f3f9fbf9 is verified. Foundation remains primitive-only; these tools are an offline/private pipeline and must not import models into the current game. Keep existing NPCs intact; custom mutated silhouettes must use custom geometry. No hosted calls, downloads, paid credits, native Blender run or binary assets are part of this delivery.

## Human donor batch

Official MPFB2 2.0.18 installed in Blender 4.2+ (previously used with 4.3.2), NumPy and built-in Mixamo rig. Install/enable separately using the official repo; this tool never downloads anything.

Input example, stored outside existing assets:

    {"schema_version":1,"npcs":[{"id":"crowd_01","kind":"human","macro":{"gender":0.5,"age":0.5,"muscle":0.4,"weight":0.45,"race":{"asian":0.33,"caucasian":0.34,"african":0.33}}}]}

    python tools/characters/mpfb2_batch_npc.py --validate-config /path/to/input.json
    blender --background --factory-startup --python tools/characters/mpfb2_batch_npc.py -- --execute --config /path/to/input.json --output /path/to/fresh-private-output
    python tools/characters/mpfb2_batch_npc.py --validate-glb /path/to/fresh-private-output/crowd_01.glb --root-name crowd_01

Each output is a generic anatomical donor (not a replacement for a finished NPC). The template bakes the identical affine normalization into single-user rest mesh and armature data, then proves original transformed rest surface/joint parity and unit-scale identity object transforms, checks world-space height 1.80m and ground Y=0, verifies forward direction from the original toe/foot joint relationship, skin joints, core hierarchy, indexed geometry, weights, inverse binds, and emits a Godot humanoid mapping sidecar. Blender -Y facing exports glTF +Z with Y-up, uncompressed GLB, deform bones only. In Godot apply a 180° Y rotation to the visual root for runtime -Z, not the skeleton alone. Feet Y=0 absolute tolerance .02m; height 1.80m tolerance .005m. Optional Godot profile Root/eye/jaw entries may be unmapped by the Mixamo rig; verify advanced import BoneMap, animation and actual deformation in the exact project. No native or editor import validation performed for this template.

## Conservative albedo and ORM

    python tools/characters/delight_tripo_albedo.py delight --albedo original.png --illumination linear_shading.png --mask approved_mask.png --output private_albedo.png
    python tools/characters/delight_tripo_albedo.py orm --ao ao.png --roughness roughness.png --metallic metallic.png --output private_orm.png

The source albedo is sRGB. Illumination/mask inputs are scalar linear grayscale. This removes only bounded multiplicative shading under an explicit mask; no inferred paint, new detail, or PBR claims. Optional --estimate-radius 32 --estimate-backend pil is an uncertain low-pass estimate, not true inverse rendering; must pass art review. Optional OpenCV backend fails clearly when absent. Packing requires same-size 8-bit grayscale input, uses R=occlusion, G=roughness, B=metallic; import the resulting texture as linear/non-color. Existing source images and outputs are never overwritten.

## Local checks

    PYTHONDONTWRITEBYTECODE=1 python tools/characters/test_character_tools.py

The tests create tiny synthetic GLB and PNG fixtures temporarily; they are neither native humans nor production assets. Project python tools/validate.py passed the exact foundation zone schema in the delegated read-only environment. Repeat after staging. Exact Godot 4.6 foundation verification passes independently; native NPC asset import and Blender donor export remain unverified. See the source/license manifest for separately cleared sources.

## Updated source/texture contract

Albedo output clamps sRGB RGB to 40–240 globally; alpha remains unchanged. Mask controls delight only. Reject texture dimensions above 2048 by default. Use explicit `resize --input SOURCE.png --kind albedo|normal|scalar --output NEW.png` to stage a lossless, aspect-preserving <=2K copy before delight/ORM/normal conversion; normal resampling renormalizes vectors. Coordinate input map dimensions before packing. ORM rejects uniform quantized 0.5 roughness (127 or 128). Normal maps use separate lossless command: `python tools/characters/delight_tripo_albedo.py normal --normal source.png --source directx --output private_normal.png`; directx green is inverted, OpenGL preserved. Normal/ORM stay linear, never albedo-clamped.

Sketchfab exact supplied collections/models are reference-only while metadata/creator+IP rights unverified. Track B requires rights-verified IP-clean assets. PyNifly 30.4+ Blender4.4+ Windows local only, never Linux CI; no import here. Budget values in manifest are user planned targets, not provider limits. No native export or Godot import claimed.
