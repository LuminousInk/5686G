# Portable playtest

Open src/project.godot to run the desktop game. Staging copies its scripts and
scenes unchanged. Development and release share the LoneStarPlaytest save folder. Use Godot 4.6.3 stable on Linux with
the matching Linux and Windows x86-64 release templates, Python 3 with
NumPy and Pillow, and a fresh external output folder.

1. Put the Windows x86-64 Terrain3D 1.1.0 and LimboAI 1.7.1 DLLs under
   `../beta/deps/addons/{terrain_3d,limboai}/bin` using their release names.
   The base project supplies the matching descriptors and Linux libraries.
2. Provide godot-LICENSE.txt and godot-COPYRIGHT.txt from godotengine/godot
   tag 4.6.3-stable and Nunito-OFL.txt from google/fonts ofl/nunito in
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

District dressing, sidearm, compass, travel and dispatches live in src. The
default scene uses beta_demo_mode. Disable that exported setting to begin at
Temple without the desk. ContentPath resolves sibling content on the editor
build and embedded resources in a release. Local QA images and generated WAV
files are optional. Without them, the desk uses the Texas map and the game
supplies short synthesized sounds.

```sh
godot --headless --path src --import
godot --path src -- --perf-log /tmp/lone-star.json
```

F10 displays a rolling 600-frame active-play window. The optional log replaces
one JSON snapshot every half second. Publisher peaks and counts accumulate
through the session and exclude blocking travel. Renderer counters require a
real display. Esc during transfer restores the previous anchor. The watchdog
acts after 15 seconds without any queue progress.

The courier cases use the existing prop.military_crate slot. Each recording of
a delivery is a sector delta keyed by the sector ID and night_mail. Each of
the first four pays 10 caps and 10 XP, and the fifth pays 60 of each. The
last one can be found at any station. Existing saves can start the route
without migration. Saving on foot is manual.

- N opens the atlas. P switches between the illustrated guide and relief.
- F8 opens Claude’s weapon feel controls.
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

## Exact public source handoff

Before staging a current owner or desktop build, run the read-only source
preflight in a clean checkout of the exact reviewed commit:

```sh
python tools/release_source_receipt.py --expect FULL_COMMIT_SHA
```

The receipt verifies the current Git commit and tree, tracked source/content/
tool bytes, and the original render-input digest against both committed
numerical reports. It refuses dirty or hidden tracked changes and stale reports.
It deliberately does not enumerate or read untracked optional owner assets.
The JSON result is a **public source-only** receipt, not proof of private pack
identity, actual model activation, hardware performance, native play, or
redistribution rights. Keep the original required QA and owner-profile checks.
Run this before applying any reviewed private overlay, and use an exact
byte-preserving checkout (including line endings). A different approved commit
requires its own receipt; never use an earlier receipt to relabel a new build.

## Packaging integrity

The stage command verifies scripts, scenes and project settings byte for byte
against the source tree after copying the platform libraries and generating
audio. It fails if staging adds, removes or changes any runtime source. Pass
a folder with yard_overview.png and the five city captures to `--photos`
when using existing QA images on a separate checkout.

The A0 route requires successful publications from both queues. It logs
elapsed times for diagnosis. An elapsed-time spike alone does not fail the
functional test.
