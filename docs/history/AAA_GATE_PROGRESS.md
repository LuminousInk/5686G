# Gate A0 • desktop and streaming

## Read-only audit at 83362f4fa230506856f134257d9965100212a708

The portable instructions describe a second project. Replace that guidance with a single tracked entry point and a packaging copy.

- Staging copies src without .godot, tests and temporary files, overlays Windows add-ons, copies content and UI, renames dialogue to text and swaps the yard filename. It rewrites content paths and globalization in runtime_loader, session, conversation, relief and corridor_streamer.
- It changes the main scene, user directory, splash, viewport, stretch and feature ordering. It writes Linux and Windows export presets, converts six previews to JPEG and synthesizes WAV files.
- It changes SpatialAudio3D playback and reverb to native audio, substitutes the sidearm and two offsets, inserts facade detail, appends the blast finish shader and deepens Reunion Tower footings.
- The injected start scene owns the desk, compass, dispatches and ledger, plus street dressing. The durable receipt is sector ID plus night_mail in the existing save delta store.

## Three main-thread bottlenecks

Historical 103.453 and 129.872 ms peaks are whole updates, without per-call traces. The following are code-path findings. Individual attribution of the historic samples is unavailable.

1. Sector placement runs resolver.create and constructs full physics and civic assemblies before the next timer check. Sector start also invokes dispatch.build synchronously including street fabrication and WAV loading.
2. City publication calls blocks.advance through an entire parcel and final batch upload, then adds a physics subtree. A deadline before a parcel cannot interrupt this work.
3. Sector attachment instantiates a complete interior or attaches the pending subtree and synchronously calls instantiated listeners including garden lighting. Separate sector and city timers allow both publishers to spend their budget on the same frame.

The resolver already scans archive directories at startup but can still check ResourceLoader.exists for each external lookup. City fallback rendering already batches boxes. Preserve its parcel IDs and collision shapes.

## Baseline replay

An isolated instrumented copy of the pre-A0 desktop ran Temple → Mission → Dallas → Temple headlessly in Godot 4.6. Maximum elapsed microseconds by measured peak were 31,167 for sector place (99 calls), 6,223 for start_sector including the street and dispatch signal (7 calls) and 4,144 for kit.advance (541 calls). City attachment peaked at 2,718, kit.begin at 2,672 and room instantiation at 1,627. Wall-clock measurements include scheduler delays. A duplicate local timer variable in the first instrumented copy was corrected before collecting the sample. The same pre-change desktop wrote the version 1 regression fixture.

## STOP — warm sector publication exceeded 2 ms twice

Tracked src now owns the desktop bootstrap, HUD, compass, Night Mail, street and weapon details and F1 travel. Packaging copies source without rewriting it. Local map and synthesized audio fallbacks cover missing QA photography and sound assets. Archive lookup is indexed at boot. Workers prepare streets and district packets for bulk MultiMesh upload. Both publishers charge one shared 1,500 µs budget and report actual wall time. F10 and --perf-log expose results. The historical yard evidence uses the original project settings snapshot and checks shared settings against the new desktop configuration. No core or economy changes.

Godot 4.6 headless import first caught a stale root variable in street generation. After correction, import passed. The dedicated SceneTree harness invoked the same desktop_trip.gd as run_all.gd directly from src, with --perf-log enabled. Both trials opened the real desktop, restored the pinned version 1 save and tested one payment across save restoration, Esc recovery and the full F1 route. The final active-play assertion required both publisher peaks at or below 2,000 µs. Exact first run output follows.

```text
Godot Engine v4.6.stable.official.89cea1439 - https://godotengine.org

Desktop travel 2 cancel=false arrived=2 loading=false
Desktop legacy and receipt OK
Desktop travel 5 cancel=true arrived=2 loading=false
Desktop travel 5 cancel=false arrived=5 loading=false
Desktop travel 0 cancel=false arrived=0 loading=false
Desktop warm sector 2785 city 201 combined 2785 us updates 34 over 4
Trip result false
```

Split civic buffers, labels, collision creation, mail and sound installation into smaller work items. Lowered the active sector scheduling slice and waited for the sector reload before re-reading the receipt. Reimport passed. Exact second run output follows.

```text
Godot Engine v4.6.stable.official.89cea1439 - https://godotengine.org

Desktop travel 2 cancel=false arrived=2 loading=false
Desktop legacy and receipt OK
Desktop travel 5 cancel=true arrived=2 loading=false
Desktop travel 5 cancel=false arrived=5 loading=false
Desktop travel 0 cancel=false arrived=0 loading=false
Desktop warm sector 2527 city 1632 combined 2527 us updates 191 over 3
Trip result false
```

The second peak was 527 µs over the acceptance limit. City publication passed 2 ms but also exceeded the 1.5 ms scheduling target. The final telemetry snapshot included the next update and recorded 192 updates, 3 over budget and p99 25.422 ms. Renderer counters were zero on headless. The timer cannot interrupt a Godot operation already in progress. The exact remaining subcall was not isolated.

The two-failure stop rule takes precedence. Local diagnostic checkpoint only. No third run, full verify.sh, new renderer evidence, export.sh, push or A1 work. The historical yard budget check passed. The current gameplay evidence must be regenerated before full verification. Desktop and packaged equivalence, timeout behavior and hardware performance remain unverified.

Staged diff whitespace and text-only checks passed. Longest touched GDScript was run_all.gd at 298 lines.

## A0 resumed • functional acceptance

The user removed timing as a release condition after a1ffa133. Both publishers must still do real work and report positive timings. Missing landmarks, failed sector loads, incorrect receipts, failed cancellation or watchdog recovery and absent telemetry fields still fail the route. The earlier performance target remains unproven. Under concurrent software rendering the standalone suite logged 9,259 µs sector and 14,604 µs city peaks.

- Godot 4.6 imported src. The direct SceneTree suite passed 167 checks with no engine errors. F1 visited Temple, Mission San José, Dallas and Temple. The scenario also cancelled a transfer and forced the watchdog to expire. Both returned to Mission. F10 showed all required counters and the optional JSON file was written.
- Packaging compared all 427 runtime scripts, scenes and project settings byte for byte. Both x64 exports and ZIP CRCs passed. The Linux release passed 73 smoke checks twice, including once from the extracted ZIP with a clean data directory. Windows EXE and DLL headers were checked for x86-64. No Windows runtime test.
- The release used existing city and depot preview images. The development fallback remains the relief map and synthesized local sound when those media are absent. Vulkan llvmpipe captures of the staged build showed the desk, destination queue progress, Mission arrival, compass, courier tracker, sidearm and debug overlay. No hardware benchmark.
- All modifications are confined to A0. No core scripts changed. Staging, logs, captures and packages remain external. The longest changed GDScript is 298 lines.

Commands from the A0 worktree with the Godot 4.6 and Python dependencies on PATH

```sh
godot --headless --path src --import
ROUNDHOUSE_TEST_SAVE=$(mktemp) godot --headless --path src --script res://tests/run_all.gd -- --perf-log /workspace/a0-release/perf.json
python tools/beta/stage.py ../a0-release/project --windows ../beta/deps/addons --photos ../a0-release/photos
bash tools/beta/export.sh ../a0-release
SKIP_WORLD_CAPTURE=1 bash tools/render_qa.sh
bash tools/verify.sh
```

## Final verification and known issue

A separate Vulkan quit check exposed retained engine.wav and wind.wav playback. Routed menu and window-close requests through an audio shutdown handler, then rebuilt both packages and refreshed all 12 standard captures. Launch-menu Quit and window close both passed with clean shutdown in the staged project. The final staging and export commands used ../a0-final/project and ../a0-final with the same Windows libraries and ../a0-release/photos.

- godot --headless --path src --import passed. SKIP_WORLD_CAPTURE=1 bash tools/render_qa.sh passed the 12 gameplay views including HUD and lighting comparisons. The extended world gallery was outside A0.
- bash tools/verify.sh exited 0 with 167 passes, zero failures and no SCRIPT ERROR, ERROR: or Parse Error lines. Warm sector peak 2.930 ms and city peak 1.625 ms. Three frames over the shared slice. Timing is informational.
- 427 runtime files matched byte for byte. Both final ZIPs passed CRC. Linux x64 passed 73 checks before packaging and 73 again from a fresh extraction. Windows x64 was exported and inspected only.
- Separate display check under Xvfb and Mesa llvmpipe saved Desk, Travel and Arrival images. After travel into Mission San José, the scripted Vulkan process did not exit before timeout (124). At 640×360 the script logged Shutdown completed but the process stayed alive. A separate F1 desk attempt after that arrival also timed out. The cause is unresolved. Neither the standard renderer run nor the headless Linux game smoke route showed this behavior. Native GPU exit after travel remains unverified.

Final package SHA-256

```
6e1751ada031135b6da3311929ae25bd593b6c1d7269a344fbfb8998d146fe71  Lone-Star-Linux.zip
a15352b10749350bda442a115062c5dea0edf8a7c2faf5224d119dd8c1269e3d  Lone-Star-Windows.zip
```
