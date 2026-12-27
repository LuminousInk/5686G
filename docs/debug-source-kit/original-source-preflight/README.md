# Original Fallout asset intake preflight — private, local only

No original game files are included. This is a strict **integrity and format preflight**, not an acquisition or extraction tool, and not evidence of intellectual property rights. No user model is copied, changed, uploaded, or loaded by this command. The tool accepts only already-supplied original NIF + already-authorized, already-converted local static GLB + the exact operator-reviewed provenance and permission receipt. Keep the original and converted files, materials, textures, and receipt outside Git. Nothing here grants permission to use original game content in Godot.

**First candidate if authorized**: Fallout 4 rusted freight crate, retained historical clue `DLCRobot.esm / SetDressing/Crates/CrateLarge01Rust.nif`; not a verified source file or extraction instruction. Existing Boneyard placement uses `LS-DF5CBBC069`, proxy 0.85×0.7×0.65 m; actual original dimensions unknown. Shared tag also appears in Paluxy. Do not overwrite its shared asset or silently change collision/placement.

Operator checklist: exact game release/build, actual record EditorID/FormID and master, actual archive/member identity, original NIF SHA256, converted GLB SHA256 and conversion tool/version, exact dependency path/hash/byte list reviewed for closure, documented applicable permission for local private Godot diagnostics. The sample receipt is deliberately incomplete with permission flags false. Game ownership and Creation Kit use alone are not a standalone Godot reuse authorization.

Use Python 3 with Pillow, a single private input folder, and user-authorized files only:

```sh
python3 preflight_authorized_original.py --input-root /path/to/private-intake --receipt /path/to/private-intake/reviewed-receipt.json --original /path/to/private-intake/authorized-original.nif --converted /path/to/private-intake/authorized-converted.glb
```

Static subset: embedded GLB2, JPEG/PNG ≤2K, bounded file/image/accessor/node counts, explicit finite value checks and valid graph/index bounds, no external URIs, animations, skin, morph targets, camera or unsupported extension. The tool fails closed even when Python optimization removes assertions because it uses explicit validation. Human review of provenance, original-source materials and rights is still required. Local source proof does not automatically promote an asset to Grade A. No native import is made by preflight. After an authorized sample passes and its origin/permissions are independently reviewed, isolate only that exact model in a private Godot 4.6 diagnostic viewer with native bounds and render evidence; don't add private model binaries to the public kit.

Tests use existing CC0 source files as static-format fixtures only, not claimed original Fallout models; known incompatible or over-budget files are intentionally held. No positive original receipt is possible without actual authorized originals.
