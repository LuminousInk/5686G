# Private rig inspection in Godot 4.6

The isolated scene in `src/tests/mutant_lab` reads **one explicitly supplied local GLB**. It has no default character. The previous roster and travel calibration have been retired. The game, release packer, save system and central test runner do not load this scene.

Keep the model, source receipt, checksums, measurements, captures, clips and logs outside Git. The owner must supply the exact authorized file and expected digest through a private channel. A hash verifies identity. It cannot establish rights to distribute the artwork.

## Run from a source checkout

Use Godot 4.6 stable and the project renderer. In a private shell set `MUTANT_LAB_SOURCE` to the absolute path of an external, self-contained GLB and `MUTANT_LAB_SHA256` to its expected digest. Do not place values in project settings or versioned scripts.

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
| Space | Select the next clip or restart the only one |
| R, H | Restore the FPS view or hide the overlay |
| Escape, left click | Release or recapture the mouse. Escape again exits. |

The subject has the standard evaluation capsule. It is independent of the visual rig. Check fit before any gameplay handoff. The viewer seeks the original clips manually and wraps the preview clock without changing imported loop settings.

## Checks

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
python tools/characters/mutant_motion/audit.py --rendered
```

The fixed simulation rate makes captures repeatable. Use real elapsed time on the intended hardware to measure performance.
