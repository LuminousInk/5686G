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
