# Ashfall: Lone Star

The Roundhouse is a single playable greybox for testing first-person movement. The props are static. Save, inventory and quest scripts are reserved for future work.

Use Godot 4.6 on PATH and Python 3 with jsonschema 4.26.0. Run from the repository root.

```sh
python -m pip install jsonschema==4.26.0
bash tools/verify.sh
godot --path src
```

Keep content/ alongside src/ when running from source. The loader reads the zone at startup. Standalone exports would need to package that directory separately.

Use WASD to walk, Shift to sprint, Space to jump and the mouse to look. Escape pauses and releases the cursor. Press Escape again to resume. The east gate opens into the yard. The 35 cm test step is just south of the gate outside.
