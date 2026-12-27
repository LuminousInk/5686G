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
