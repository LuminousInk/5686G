# Gak source-only export gate R001

**HOLD: no real Gak candidate generated.** This exporter is staged against exact authorized IQM SHA e01b3d810ce88a0b30d1b35b463e3c9bdd5cb074b3e2a79f58b71ec2eb78f279 and previously independently decoded source NPZ SHA 81e3d451bafb4569f6e69fab94bd8118a1faa374054da5e99ed0e57bc7062ebe. Original mesh and source archive retained. No asset acquisition or production import occurred.

## Required evidence before invocation

- Original upstream framegroups file pinned by SHA256, and exact name/start/count/fps/loop crosswalk for each of the 26 IQM clip ranges. The source IQM has zero timing/flags; no default rate permitted. Parse the authoritative numeric rows exactly; inline // or # comments may hold labels. If source file's ranges differ, HOLD and inspect rather than reinterpret.
- Original license/credit file pin. Preserve source creator attribution/distribution requirements.
- Confirmed original model facing axis, world-up convention, physical game scale and exact source evidence file pin. The exporter accepts only **proper signed axis permutation** C (det +1) and explicit positive metres-per-source-unit u. Coordinates are transformed by p' = u C p; local TRS translation by u C t, rotation by C R C^T, axis scales permuted by abs(C); inverse binds by X IBM X^-1 with X=diag spatial u C, homogeneous 1. Exact source-space rest and all614 posed global transforms compared against this change of basis. C/u are not guessed. +Y up / +Z forward desired only after actual source orientation and scale measured; example basis [[0,1,0],[0,0,1],[1,0,0]] would map verified +X forward, +Z up into +Z forward,+Y up. Do not use without proof.
- Both original materials gakarmor/gak: original source map paths and SHA, exact material mapping evidence from upstream shader/source, lossless original pixel data (decoded RGBA equality) in embeddable PNG/JPEG. Mandatory base color sRGB and verified OpenGL +Y normal, supported optional exact metallic-roughness (G rough/B metal), occlusion (R), emissive sRGB. No arbitrary texture substitution, channel flipping, guessed factors, omitted legacy map, or unsupported shader approximation. If original maps need channel repack/convention conversion, material/shader mapping cannot be verified, or any map >2K, stop; stage separate approved source-preserving conversion or explicit material policy before revising this guard. Source material visual parity still needs actual render.
- All file pins are flat relative to manifest folder and must not traverse/symlink.

## Manifest format

Top keys: source_iqm_sha256, source_npz_sha256, source_license, framegroups_file, clips, coordinates, materials. Each file pin is {"path":"exact-relative-file","sha256":"actual SHA256"}; no placeholders are accepted. Each clip row is {"name":"exact source clip name","first_frame":integer,"frame_count":integer,"fps":positive number,"loop":boolean}, matching the original numeric framegroup rows and decoded names/ranges in exact order. Coordinates object keys: basis, metres_per_source_unit, evidence (file pin). Materials keyed by exact source names; each material requires mapping_evidence (file pin), source_maps (role -> original file pin), maps (glTF slot -> object with source_role, png_or_jpeg file pin, channel_contract), alpha_mode, alpha_cutoff, metallic, roughness, emissive_factor, double_sided. See synthetic fixture for schema example; synthetic values must never be used in production.

## Conversion contract

Original 2 material mesh vertex/triangle ranges preserved, only triangle corners reversed to correct verified IQM opposite winding. Vertex normals, tangents, UVs, skin indices and normalized original uint8 weights preserved, mapped spatial axes only. Original 48-node hierarchy and all 614 TRS samples retained; only normalized quaternion representation/sign continuity changes, equivalent rotations. For looped source clips repeat exact original first pose at count/fps to retain the final-to-first sample interval; this is a repeated source pose, not a new authored frame. Nonloops stop at last original sample. Source loop flag and authoritative fps/count/period recorded in animation extras; Godot loop import must explicitly use that evidence. No promise of exact DarkPlaces subframe interpolation; glTF TRS interpolation and source integer pose parity are separate. No donor meshes/props.

Official source: https://github.com/lsalzman/iqm/blob/master/iqm.txt ; original DarkPlaces frame interpolation modulo source framecount for loop, clamped nonloop https://xonotic.org/doxygen/darkplaces/prvm__cmds_8c_source.html (VM_FrameBlendFromFrameGroupBlend lines177–193). Original Xonotic framegroups numeric format from project documentation.

## Commands

`python synthetic_test.py` actual synthetic-only fixture PASS: 4 malformed timing controls, 1 wrong texture control, reversed winding/UV/weights/loop closure/clip times exact. No real Gak conversion invoked.

Only after all above evidence available:
`python export_gak.py /path/to/exact/gak-untimed-source.npz /path/to/authoritative-manifest.json /new/private/candidate.glb`

Separate actual Godot native import/pose checks and multi-angle art approval required. Check source frame poses and skinned bounds after float32 serialization, winding/culling, two material appearances and texture normals, clip durations and loop flags, real game unit scale, mobile texture and skeletal budget. Native renderer/phone/production game not tested in this stage.
