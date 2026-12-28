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

## Free roam

Launch with `godot --path src -- --range-debug`, or pass `-- --range-debug`
to a packaged desktop executable. This starts at Sunset Service without
loading the campaign. WASD or the arrow keys drive. Drag to look around.
Space brakes, C changes cameras, F toggles flight and R recovers on a
road. In flight E rises, Q descends, Shift speeds up and Space slows down.
P parks the vehicle. M toggles sound. Home returns to the start. Page Up and Page Down cycle
through locations. The browser also has a location picker, touch controls,
resolution and weather settings.

### Private browser export

Use Godot 4.6 and its `web_dlink_nothreads_release.zip` template. Provide
the Terrain3D 1.1.0 and LimboAI 1.7.1 Web extension archives. The three
optional asset inputs point to directories prepared by the model cookers.
Keep their output and the game export in private storage.

```sh
python tools/beta/web_stage.py "$OUT/project" \
  --limbo "$LIB/limbo.zip" --terrain "$LIB/terrain.zip" \
  --stock "$MODELS/lone_kit" --city "$MODELS/texas_ruins" --people "$MODELS/texas_people"
godot --headless --path "$OUT/project" --import
mkdir -p "$OUT/web"
godot --headless --path "$OUT/project" --export-release Web "$OUT/web/lone.html"
python tools/beta/web_bundle.py "$OUT/web" "$PRIVATE_SITE/dist/play"
```

The last command updates the existing private play page. Its launcher
consumes `bundle.json`, verifies decompressed chunks, and starts the game
with `--main-pack lone.pck -- --range-debug`. The browser profile uses
WebGL 2, the main scene directly, the desktop terrain data, a smaller
selection of vehicles and props, reduced texture sizes and distance fog.
The production desktop export retains Forward+ and the full local pack.


The private launcher calls `game.init('lone')`, hands the exact unpacked
ArrayBuffer to `game.copyToFS('lone.pck', buffer)` once, releases its reference
and calls `game.start()`. Passing the typed array to `preloadFile` in this
engine version tries to look up a filename made from every byte of the game.
Only the matching single-thread template may take ownership of that buffer.
Other templates use the engine's normal file copy.
