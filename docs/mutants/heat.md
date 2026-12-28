# Private heat effects for fitted equipment

This optional scene compares the same [fitted pose](wardrobe.md) with different amounts of fire and sparks. Only the review actor's layer receives the small unshadowed lights. The effect has no collision, health, fuel, ammunition or notification hooks. It makes no changes to the main scene, render settings, animation tracks or original materials.

## Author a socket

Use the approved garment in its neutral reference pose. Pick the center of a rigid aperture on the **garment**, in metres in the calibrated model frame with +Z forward. Give it the same anatomical role as the rigid panel. A weighted seam needs a separate fit assessment since a single socket follows only one joint. Leave enough room for the plume as seen from the sides and back.

Store one private JSON object outside the repository. Pin its exact bytes with SHA-256. Keep it beside the private fitting settings. The heat file contains three fields.

| Key | Accepted value |
| --- | --- |
| `format` | `mutant-lab-heat-1` |
| `kit` | SHA-256 of the exact fitting **settings** file, including its pose and garment pins |
| `sockets` | One to three distinct socket objects |

Each socket has all six fields below. Extra fields are rejected.

| Key | Accepted value |
| --- | --- |
| `role` | Role from the garment's verified bindings |
| `point` | Three finite coordinates within 6 m of the model origin |
| `radius` | Aperture radius in metres, 0.01 through 0.32 |
| `height` | Nominal volume height in metres, 0.025 through 1.6 and at least the radius |
| `phase` | Time offset in seconds from 0 through 60 |
| `kind` | `flame` for amber fire and sparks, `pilot` for a cool flame, or `cinders` for sparks alone |

The importer looks up the role in the actor skin, finds the same joint in the garment skin and projects the neutral point through that garment inverse bind. Each frame, sample the garment first. Then call `HeatRig.sample(seconds, distance_metres)` with the current pose and the camera's distance to the wearer. The local field rises along the model's +Y axis. It assumes an upright visual root. A new pose or gear change requires a new sample. Dispose of effects with `detach()` before releasing the garment.

## Inspect in Godot 4.6

Use the [private source variables](README.md) and the same `kit` and `kit_pin` as the wardrobe witness. Set `heat` and `heat_pin` to the private socket file and its expected digest.

```sh
godot --path src res://tests/mutant_lab/heat_review.tscn -- "$kit" "$kit_pin" "$heat" "$heat_pin"
godot --headless --path src -s res://tests/mutant_lab/heat_witness.gd -- "$kit" "$kit_pin" "$heat" "$heat_pin"
godot --path src --audio-driver Dummy --resolution 640x360 --fixed-fps 30 \
  -s res://tests/mutant_lab/heat_witness.gd -- "$kit" "$kit_pin" "$heat" "$heat_pin"
```

For a [high-detail display](detail.md), append `"$DETAIL/detail.json" "$DETAIL_PIN"` after the heat pin on each command. The title starts with **Detail** only after all surfaces have matched the verified actor. A missing, mismatched or incomplete requested display hides the wearer and disables heat. With the two extra inputs the witness checks the display pin and repeats the material comparison on the displayed body.

The [wardrobe controls](wardrobe.md#review-and-verify) still apply. **F** cycles through full, economy and off. **G** hides the garment and all its effects. Pause, stepping and quarter speed apply to the effect clock as well as the pose. Reset with **Enter**.

| Detail | Ray samples per fragment | Spark instances per emitting socket | Light per socket |
| --- | --- | --- | --- |
| Full | 17 below 6 m, 9 through 11 m, then 5 | 24 | One, fading over 5–7 m |
| Economy | 8 through 11 m, then 5 | 8 | None |
| Off | 0 | 0 | None |

Sparks fade between 6 and 8 m. Volumes fade between 14 and 18 m. At 18 m the entire effect is hidden. All sparks on a wearer share one MultiMesh. Reuse a single `heat_assets.gd` instance across wearers to share the box, fleck mesh and 32³ RGBA8 noise field. The field uses a dedicated deterministic generator. The shader does not sample screen color or depth. Inspect close occlusion around the mouth of a vent and avoid placing the camera inside the volume. These are work limits. Profile target devices before choosing any production quality.

The witness checks malformed settings, linked pins, reaction playback, repeated clocks, toggles, rotated anchors, distance changes, detachment and loss of the garment. With a graphical renderer it also aims at the first socket and compares the pixels of a fixed pose. Only the witness disables temporal history and defocus on its own viewport. Still and replayed samples must match at the comparison threshold. Economy must change over time without the aid of a light. Use an externally visible first socket. A covered aperture can legitimately fail this test. No image or file is written.
