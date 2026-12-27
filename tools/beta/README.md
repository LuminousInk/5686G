# Portable playtest

This creates a separate release project. Main development saves and the
renderer evidence remain independent. Use Godot 4.6 stable on Linux with
the matching Linux and Windows x86-64 release templates, Python 3 with
NumPy and Pillow, and a fresh external output folder.

1. Put the Windows x86-64 Terrain3D 1.1.0 and LimboAI 1.7.1 DLLs under
   `../beta/deps/addons/{terrain_3d,limboai}/bin` using their release names.
   The base project supplies the matching descriptors and Linux libraries.
2. Provide godot-LICENSE.txt and godot-COPYRIGHT.txt from godotengine/godot
   tag 4.6-stable and Nunito-OFL.txt from google/fonts ofl/nunito in
   `../beta/notices/`. The packer collects the other notices from the repo.
3. Run the gameplay and world render QA first to produce the preview photos.
   Optionally pass `--photos DIR` for higher-resolution versions of capitol,
   mission, walk, stockyards and dealey. The yard overview comes from phase3.
4. From the repository root run

   ```sh
   python tools/beta/stage.py ../beta/project --windows ../beta/deps/addons
   bash tools/beta/export.sh ../beta
   ```

The isolated project packs the data as resources, converts raw dialogue to
text, links generated audio and uses native positional audio playback. The
editor-only scatter presets reference absent demos and are excluded. Release
smoke tests use a separate test-flight.json. With a real Vulkan renderer,
launch the Linux executable with `-- --beta-capture` to write menu.png and
game.png beside it. Keep all generated project files and archives outside
the repository. Review third-party rights before distributing any build,
especially the supplied locomotive.

## Night Mail

The portable project adds district dressing, alternate building silhouettes
and a playable courier route to the base campaign. Use the staged project to
edit or run these scenes. Opening the original src project directly still
runs the foundation sandbox. For a Linux development build with the gameplay
and city QA photos present, no Windows DLLs or export templates are required.

```sh
python tools/beta/stage.py ../mail-dev
godot --headless --path ../mail-dev --import
godot --headless --path ../mail-dev -- --beta-smoke
godot --path ../mail-dev
```

The courier cases use the existing prop.military_crate slot. Each recording of
a delivery is a sector delta keyed by the sector ID and night_mail. Each of
the first four pays 10 caps and 10 XP, and the fifth pays 60 of each. The
last one can be found at any station. Existing saves can start the route
without migration. Saving on foot is manual.

- F1 opens the travel desk. A star marks each recovered dispatch.
- F2 cycles tracking. Use the job setting to locate a nearby unread dispatch.
- E reads a case. F3 opens the journal on foot. Use the arrow keys to browse
  the five letters and Esc to leave.
- The five soundscapes are synthesized locally. No online assets are needed.

The export smoke route walks from each landing to its case, uses the normal
interaction key, checks journal navigation, reads twice, then reloads the
saved state and checks the payment and receipt. To capture the five approach
views and journal, use the exported executable with
`-- --beta-capture --cities` on a real Vulkan display. Images are saved next
to the executable, so run from a writable directory.
