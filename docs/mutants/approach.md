# Approach range

This opt-in Godot 4.6 scene rehearses walking and rushing into the [firing drill](firing_line.md). Use a private lineup with an approved source, both grips and checked equipment. Keep captures, artwork, measurements, private paths and generated plans outside Git.

```sh
lab=res://tests/mutant_lab
godot --path src "$lab/approach_range.tscn" -- "$course" "$course_sha"
godot --headless --path src -s "$lab/approach_witness.gd" -- "$course" "$course_sha"
```

## Play

Choose the group or a single shooter with the arrows. Press **W** to walk or **Space** to rush. On touch screens tap **Walk** or **Rush**. The selected shooters advance, settle into their grip, face the player and automatically begin a warned burst. Wait for **Dodge now**, then move left or right with **A**, **D** or the side buttons. **Tab** changes camera, **H** hides the panel and **P** pauses. After arrival, the ordinary **Fire** or **Volley** action works. Press **R** to return to the start and choose another approach.

A blocked start leaves the shooters in place. If cover appears during travel, the exercise holds its clock and current poses until the path is clear. A reset also releases the hold. There is no damage or ammunition change during that pause.

## Course file

Provide one pinned JSON object with the following fields.

| Field | Meaning |
| --- | --- |
| `format` | `mutant-lab-approach-1` |
| `arsenal` | Path and SHA-256 reference to the tested equipment manifest |
| `patrol`, `rush` | Each contains a `track` reference and the matching `footfalls` array from the [weighted movement report](stride.md). Each landing has a `tick` at 480 Hz and a `foot` of `l` or `r`. |
| `envelope` | Four positive metre values. Half-width, height, rear extent and forward extent relative to the actor's floor position. Include clearance for the widest, tallest and longest fitted surfaces and the equipped prop across both motions on every row. |
| `radius` | Start distance in metres to the centre of the player's lane |
| `spacing` | Angle between neighbouring paths in radians |

References contain exactly `path` and `sha256`. Use the digest of the approved document, and check that its report binds that same digest before copying the measured landing array. The runtime trusts the approved course to supply those events and dimensions. A new loadout, changed trajectory or different fit requires another geometry review.

## Ownership and evidence

`Approach` extends the isolated `Volley` drill. `start(action, index)` accepts one movement per reset. Use index -1 for the whole group. The ring faces the initial player position. Each swept envelope must stay inside its sector even at the nearest forward corner. The centre pair starts first. The outer pairs follow at three-tick intervals. Until arrival, the mover owns displacement along the horizontal glTF +Z axis and holds the ordinary burst request. Each `footfall(index, side, position)` is emitted once at the first 60 Hz tick covering the measured contact. The position is the posed ankle. The ordinary weapon owns all rays, damage and ammunition.

The test uses the real first-person controller, an isolated flat floor and a review copy of the yard. At launch it checks static support at nine places per path and queries Jolt for the entire above-floor swept box. A moving row rechecks its box each tick. These checks assume stationary flat support. Steps, ramps, falling, changes to the floor and navigation around objects are out of scope. A blocked path stops everyone in this exercise.

The witness checks the course, invalid timings, intersecting lanes, high cover blocking the last row, new cover mid-step, pause and resume, planted arrival, event order, warning, group fire, solo dodge, reset and equipment loss. Review the separate wardrobe and prop contact reports before accepting a new combination. No shared player, world, enemy AI, save or resource code changes are required to run this scene.
