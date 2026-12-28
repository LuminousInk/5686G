# Lone Star mutant lab

The lab lives in `src/tests/mutant_lab/`. Run its scene directly in the source checkout. The normal game, release packer and test runner do not start it. The lab reads the shipped Roundhouse layout and uses the existing FPS controller with a 1.65 m eye height. It creates its own yard, light rig, camera and subject. It never opens a save.

## Open the uniform viewer

Use the project's Godot 4.6 stable binary and three private **PBR Uniforms** ZIPs from the owner's *02 · Characters and props* collection. Keep the archives and the staging folder outside the checkout. The public [asset index](https://github.com/LuminousInk/Lone-Star-Asset-Archive) has no model payloads. The [pinned world tool](https://github.com/LuminousInk/5686G/blob/bd8356841aaa51bb6553ab3ecf1599a0553e3310/tools/models/cook_cast.py) records the same archive hashes.

```sh
# From the repository root. Use a new destination or an unchanged prior stage.
export MUTANT_LAB_DIR="$HOME/LoneStarPrivate/verified-cast"
python tools/characters/mutant_motion/prepare.py "$HOME/LoneStarPrivate/uniform-zips" "$MUTANT_LAB_DIR"
godot --headless --path src --import
godot --path src res://tests/mutant_lab/range.tscn
```

The preparer needs only Python's standard library. It verifies all three archive digests, copies 28 specific members byte for byte and checks their hashes, model identities, companion buffers and nine 1024² maps. It never overwrites a partial or changed stage. Use another destination if a prior stage fails. A missing or changed uniform produces a diagnostic in the viewer.

| Input | Action |
| --- | --- |
| 1–8, Tab, Shift+Tab | Select a uniform or step through the roster |
| Space, P | Switch Watch/March or pause the preview |
| Q / E | Turn the subject |
| Mouse, W A S D, Shift | Look, walk, sprint |
| R, H | Reset framing or toggle the overlay |
| Escape, left click | Release or recapture the mouse. Escape again exits. |

## Verify the source and scene

```sh
python tools/validate.py
bash tools/verify.sh
godot --headless --path src -s res://tests/mutant_lab/inspect.gd
python tools/characters/mutant_motion/audit.py "$MUTANT_LAB_DIR" --actor austin-1
```

The last command uses NumPy and SciPy. Omit `--actor` to measure the full roster. Add `--rendered` to require a rendering device. The independent Python pass compares the Godot mesh and real animation transforms to the original glTF at each input key. The native stream dump exists only inside a temporary directory. See [source findings](source-audit.md) for results and limitations.

To capture actual paused Watch and March frames, choose a **fresh external directory** on a machine with a graphical display. On a software Vulkan host, prefix the Godot command with `xvfb-run -a`.

```sh
frames="$(mktemp -d)"
godot --path src --resolution 1280x720 --fixed-fps 30 --audio-driver Dummy \
  -s res://tests/mutant_lab/inspect.gd -- "$frames" austin-1 austin-2
```

Keep private assets, intermediate streams, captures, caches and derivative packages out of Git. Retain the supplied component notices with all local stages. The source manifest records file identities and public provenance, without private Drive links or temporary download addresses.
