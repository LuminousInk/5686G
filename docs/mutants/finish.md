# Showing a shot before it happens

The [equipment controller](equipment.md) owns the warning. Every fitted meter shows a sweep along its outer rim. The centre still reads the number of rounds in the magazine. For a rigid prop with an approved UV layout, an optional surface response can light a route from the housing to the emitter. It stays on the equipped instance when the item falls. The warning stops immediately on a hit.

The 60 Hz fire clock drives both displays. Windup reaches full scale on the last step **before** discharge. A short pulse follows a shot and the rim fills partway between successive rounds. There is no second clock, ammunition update, aiming correction or damage callback in these materials. Pausing holds the current reading. A cancelled attack may leave a faint unpowered enamel glow.

## Prepare the optional surface plan

Add `finishes` to the external [landing index](fall.md#bind-the-equipment) only for reviewed items. Supply a nonempty array of external references, each with an absolute `path` and lowercase file `sha256`. Use at most one plan per loadout. The total budget across all plans is **1,048,576 pixels** before mipmaps. Count repeated maps for each surface. Refresh the digest of the landing index and every parent that references it.

Each plan is a JSON object with exactly these fields.

| Field | Value |
| --- | --- |
| `format` | `mutant-lab-finish-1` |
| `loadout` | SHA-256 of the equipped loadout file. Changes to its grip or motion require fresh approval. |
| `tint` | Three finite RGB values in the range 0 to 1 |
| `diameter` | Emitter halo diameter in metres from 0 to 1. Zero disables the extra draw. |
| `travel` | How far the halo may start behind the muzzle in metres from 0 to 0.5 |
| `rows` | One to 32 distinct mesh entries. At least one must light up. |

A mesh entry has exactly seven fields.

| Field | Value |
| --- | --- |
| `index` | Zero-based position in the prop's recursive Godot `MeshInstance3D` child list, below 1,024 |
| `name` | Exact imported material resource name |
| `edge` | Square map size of 64, 128, 256 or 512 pixels |
| `mask` | External file reference with `path` and `sha256` |
| `metallic` | Base metal fraction from 0 to 1 |
| `roughness` | Base roughness from 0.15 to 1 |
| `delay` | Fraction of windup before emission ramps up, from 0 to 0.8. Use −1 for wear only. |

Use a headerless RGBA8 file in native image row order, top left first. Store four linear bytes per pixel and no mip levels. The loader checks length and digest, then generates mipmaps. Use the original UVs without flipping. Red below midpoint darkens stained areas and above midpoint exposes cut edges. Green below midpoint adds paint and above midpoint adds rust. Blue is cavity visibility, with white fully exposed. Alpha controls emission. An active surface needs some nonzero alpha. A wear-only surface needs zero alpha throughout.

Select visible single-surface parts with the original double-sided opaque `StandardMaterial3D`, an albedo texture, unmodified UV scale and offset, no normal map enabled and no material override. Check the result under lighting before approving any substitution. Leave glass and other unsupported parts out. Keep rotating assemblies on their original materials. The shader reads the existing albedo texture and base colour. Detaching removes the owned overrides and halo. The mesh and its material resources remain unchanged.

## Verify with the private encounter

```sh
godot --headless --fixed-fps 60 --path src -s res://tests/mutant_lab/clash_charge_witness.gd -- \
  "$PRIVATE_ENCOUNTER" "$ENCOUNTER_SHA256"
```

Use a complete encounter with a meter on each item. Repeat with a roster that omits `finishes`. The test checks the meter, surface power, shot count, damage, pause, stagger and defeat for each shooter. It rejects invalid plan fields, mismatched loadout, changed material name and damaged mask. Verify the return code and look for engine errors alongside `PASS equipped charge`. Check the material in a graphical run at rest, during buildup, on discharge, between shots and after a drop. Headless assertions alone cannot assess visibility, sorting or texture quality.

Keep the plans, UV maps, source files, receipts and captures outside Git and the project. The code grants no distribution rights.
