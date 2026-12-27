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
3. The project includes fallback travel photos.
   Optionally pass `--photos DIR` for higher-resolution versions of capitol,
   mission, walk, stockyards and dealey.
4. From the repository root run

   ```sh
   python tools/beta/stage.py ../beta/project --windows ../beta/deps/addons
   bash tools/beta/export.sh ../beta
   ```

The staged project copies the runtime, materials and content files. The export
script imports it, exports Linux, boots that binary headlessly for three frames,
then exports Windows and verifies both ZIP archives. It does not run Windows.
The full optional playtest is available with `-- --beta-smoke`. Press F10 to
show frame time, draw calls and reported video memory on the target GPU.
Review third-party rights before distributing any build, especially the
supplied locomotive.

## Night Mail

The main project includes the courier route. F3 opens recovered dispatches.
F1 opens the travel desk when beta demo mode is enabled. For an isolated
development copy without Windows DLLs or export templates, run

```sh
python tools/beta/stage.py ../mail-dev
godot --path ../mail-dev --editor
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
