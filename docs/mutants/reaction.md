# Adapting a stationary reaction

Use the [inspection and donor checks](README.md) first. This adapter handles Mesh2Motion’s CC0 `Hit_Chest`. It keeps the original actor and its animation library intact. The result is a new reaction with a lead-in, retimed recovery, arm clearance, fixed feet and optional twist adjustments. It is a private experiment tied to one external input and one choice of neutral posture.

## Choose a reference

Inspect the authored clip, the contact report and the actual surfaces. Select a stable, planted frame with no cross-region intersections. A clear silhouette alone cannot establish clearance inside the torso. The reference must preserve +Z forward, +X anatomical left, positive uniform bone scale and a bent knee on either side. This donor needs three spine controls, including `mid_spine`. Check all directly weighted helpers. This script cannot infer the twist chain from bone names.

Set `MUTANT_LAB_CALIBRATION` to a private, absolute JSON path outside Git. Use these exact fields.

| Field | Meaning |
| --- | --- |
| `expected` | Lowercase SHA-256 of the supplied GLB |
| `map_sha256` | SHA-256 of the exact bytes at `MUTANT_LAB_ROLES` |
| `neutral_clip` | Exact authored animation name preserved by Godot |
| `neutral_tick` | Integer frame at 60 Hz, starting at zero and before the endpoint |
| `arm_clearance` | Number from 0 to 1. Adjusts outward rotation in proportion to the donor’s upper arm gesture. Start at zero and measure shoulder clearance. |
| `twist` | Object keyed by each mapped limb segment with two twist helpers, such as `l_forearm`. Use an empty object if there are none. |

Each twist value is a two-by-two matrix of numbers in [−1, 1]. Rows correspond to the first and second helpers. Columns multiply the segment’s own roll and the distal joint’s roll, measured in the neutral segment frame. A zero row preserves the helper's original orientation relative to the segment. The second row describes total rotation relative to the segment, including the effect of the first helper. Check these weights against the actual authored motion, then inspect the deformed mesh at the joints. The helpers must form a separate branch from the continuing limb.

## Run and reproduce

Use a fresh external output folder. The shell variables below continue from the [motion preparation example](README.md#preparing-a-motion-library). A graphical run requires a display and graphics device. Omit `--rendered` for headless measurements without mesh bakes.

```sh
tool=tools/characters/mutant_motion
out="$takes/private-hurt"
python "$tool/adapt.py" --roles "$MUTANT_LAB_ROLES" \
  --calibration "$MUTANT_LAB_CALIBRATION" --motion "$takes/hit-chest.glb" \
  --output "$out" --rendered
python "$tool/take_controls.py" --roles "$MUTANT_LAB_ROLES" \
  --calibration "$MUTANT_LAB_CALIBRATION" --motion "$takes/hit-chest.glb" \
  --accepted "$out"
pin="$(python -c 'import json,sys; print(json.load(open(sys.argv[1]))["sha256"])' "$out/report.json")"
godot --headless --path src -s res://tests/mutant_lab/take_controls.gd -- "$out/take.json" "$pin"
```

The adapter verifies the prepared donor in Godot before solving. It samples the union of the donor's key times. The motion opens at recoil. A new 14-tick lead-in reaches that first pose. The next eight intervals last six ticks each and the last ten ticks, at 120 Hz. A cubic Hermite interpolant with monotone component slopes eases both ends. The source times and corresponding destination ticks are in `report.json`.

The solver expresses each local rotation change in its donor parent’s neutral axes, then re-expresses that gesture in the target parent’s neutral axes. It follows every intervening carrier. Rest leg lengths scale the hip offset. A two-link solve uses the neutral knee direction and holds each ankle at its authored transform. A straight or unreachable leg needs a new calibration.

The native witness loads only typed position and quaternion tracks, samples the entire clip at 480 Hz and restores the reference. Only accepted results reach the output folder. `take.json` contains pose channels and source pins. `report.json` includes the digest, timing, checks and measured extrema. Keep both files and the logs private. A digest cannot establish trust in a file’s origin.

## Read the results

- The initial and restored reference palettes must match exactly. The first and last take frames must each stay within 0.1 mm of the original weighted reference. The maximum weighted vertex difference from independent glTF sampling must stay under 0.25 mm. A graphical run also checks up to 25 mesh bakes against both reference and native-weight reconstructions within 0.4 mm.
- The contact pass rejects cross-region intersections and new deforming contacts inside a region relative to the first frame. It retains all raw counts and [classifies same-bone geometry](README.md#measuring-floor-and-body-contacts) separately. The test uses sampled triangle surfaces. Enclosed geometry and motion between samples still require inspection. Inspect armor separately where present.
- Both soles must retain contact. Minimum sole height must remain within −1 to +12 mm, with under 1 mm variation and under 1 mm peak stance travel. Equivalent seam pairs must stay within 0.1 mm.
- For edges over 1 mm and triangles over 1 mm², the lab checks edge ratios between 0.5 and 2 and area ratios between 0.4 and 2.5. It also flags reversed normals against a local prediction from the triangle’s mean skin weights. These are screening thresholds. Review outliers, lighting and silhouette in motion before accepting a take visually.

The Python controls re-solve the take byte for byte, check donor gestures, hip displacement and fixed ankles, and reject bad calibrations, poses and reports. The Godot controls exercise malformed channels, unexpected fields, digest mismatch and repeated seeks in different orders. Neither test loads campaign data or writes a save.

## Inspect the reaction interactively

Keep the path and digest from the accepted run in the same private shell.

```sh
godot --path src res://tests/mutant_lab/review.tscn -- "$out/take.json" "$pin"
godot --headless --path src -s res://tests/mutant_lab/review_witness.gd -- "$out/take.json" "$pin"
```

Press **Enter** to play the take from its start. **Space** pauses and switches between the current take pose and the authored reference. You can inspect the original clip, then press Space again to return to exactly the same point in the take. **L** toggles repetition with a short hold. **P** pauses or resumes, **T** switches speed, and **← / →** step one key at 120 Hz on the take or 60 Hz on the source. Use the usual FPS range controls to move, turn the actor, compare materials or hide the display.

For native screenshots, run the review witness with a display, drop `--headless` and append an existing private capture directory after the digest. The three output names must be unused. This route never writes to the checkout.
