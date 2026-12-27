# R6 Android source-only review handoff

Base: exact delivered R5 private source, v0.1.4-friends-beta (code 5). Candidate: exact delivered R6 private source, v0.1.5-friends-beta (code 6). Do not infer that either is the current owner checkout. Apply only to a matching base; reconcile independently if the owner branch differs.

- `R6-runtime-review.patch`: five scoped runtime files, SHA256 d0aaf3ebcba801bc06d397f62797ac1a14eaabbf89b1d66e3a6235d1cdaa1a4a. `git apply --check` passed against exact R5 source. Per-file before/after SHA256 in `source-pins.json`. A full source-file byte comparison excluding the local Godot import cache verified exactly five runtime files plus one export preset differ; no asset/model/add-on/content changes.
- Optional `R6-private-version-metadata.patch`: only code5→6, name0.1.4→0.1.5-friends-beta, SHA256 f8d83fc45bc60107bf3c56c361251163edbe747637fd7040cc3d56a4dc7dae61. Clean check passed; this is private package identity metadata, not a deployment/publish instruction.
- Separate review-only test support: existing explicit Mobile policy patch SHA256 a5b0b907445e5db509b64cf8d52e398a11032bf1d7e928cc461f9457c2d392c4, changes only `src/tests/render_checks.gd`. Default desktop assertions untouched; not in exported runtime.

## Scope

`session.gd`: after existing resistance/HP calculation, notify the HUD only for genuine player HP loss. No new damage, health, cooldown, AI or economy mechanics.
`hud.gd`, `hud_art.gd`: 450ms alarm tint of existing HP label/bar on actual loss, clear on state change, expiry, driving or obscuring UI. Existing persistent low-HP label remains; normal amber bar returns; no added panel or overlay.
`persistence.gd`: clear transient damage feedback on successful restore, not serialized.
`touch_controls.gd`: only dead-mode existing Load/Retry target expands upward using actual Android DPI and viewport screen transform, with 48dp target, visible-panel/layout clearance, explicit capped/HOLD reporting and original target preserved if scale/layout invalid. Original F9 retry action and Back behavior unchanged. Test density exists only for debug forced headless touch; desktop normal mode unchanged.

## Actual tests (Godot 4.6.stable.official.89cea1439, headless native)

| Check | Result | SHA256 of actual log |
|---|---|---|
| Incoming HP feedback focus | 25/0 | 47f8672c6a80871d7e0b615f1794028055d977b28c7ed6302b4a0a7785acc3f7 |
| Retry target focus, five profiles | 62/0 | efd61ebb64cbe12d2fbc73920e3bce0e37a8641d4fc399fec51373e53838be81 |
| Combined R6 touch/death/Back | 53/0 | d1f1277539af05ed6c2f2151dec1959bd31feecf6f25471d3c78ac5ae47c8e09 |
| Combined full explicit Mobile policy | 168/0 | 54a99ac23ab7bd03f31ee532f5d6fd8a9b42d69a57365ef070a3a46f21f9ff0c |
| Strict actual generated save | PASS | c4a305762fd3b8d4b1c4565277af0d6e08d9e2bdd9d3acfe1326155c62c1f026 |

Retry: synthetic 2400×1080@420dpi, 2340×1080@440dpi (visible panel), 2560×1600@320dpi reached actual native logical-to-screen 48dp; extreme 2400×1080@1200dpi explicitly capped at27.6dp rather than overlap; dpi0 desktop unchanged. Exact disposable save bytes and real existing retry input preserved. These are synthetic density profiles, not a physical Android device. Combined touch and Mobile logs clean, 168 labels exactly match prior R6 HP-only and R5 Mobile-policy result. Initial touch harness invocation used wrong option, stopped before scenarios, retained failed log 8c408f366a772a65d8d9c7b1698cad827dba2efdf9131a2ab6b36d91289ea49c; correction only proper existing source flag `-- --touch-controls`. Full mode `-- --mobile-render-policy`. Isolated HOME/XDG and disposable save used.

Historical original R4 Mobile configuration with default desktop tests: 160 PASS/5 FAIL; three gameplay fixes combined: 163 PASS/5 FAIL, exact same five desktop renderer requirements fail. The dedicated explicit Mobile-policy 168/0 does not relabel those historic results. Native config/gameplay evidence only; not renderer framebuffer, performance budget or device certification.

## Delivered package structural identity (no binary included)

R5 exact SHA256 baf619cc22919c90f6b22ca9f582a569583dbe67af82f53ae5b34e8ef0add544. R6 exact signed SHA256 ed1a8fafc3f526f7b550374d8aeb726d433d0ecd6fcae0ffd8a05efae38c8307. Same package com.luminousink.lonestar.beta / arm64-v8a / SDK min24 target35, one signer, v2/v3 verified, public cert SHA256 414524a32861ae7f8fbd3ebdedf50ee7521fb9ce757ca365b5be61971b5eef22. Correct typed Vulkan feature fields, distinct provider authorities; final binary manifest gate PASS becab9a49339eb294da20e93081e92b5b59df82ff4c290d3519294213230173a. Both AAPT badging and AAPT2 resource dump error streams empty. All1548 unsigned→signed ZIP member payload/size/method exact, CRC PASS receipt39b22b89bd4849bf5cb48118cf5f54718277d8d844643847fde288de83d5bbd1; 16KB alignment PASS. R5→R6 1538 exact members; 10 changes: manifest, class cache, sparse pack, five gameplay compiled scripts, two Terrain3D compiled variation on identical source. No asset changes, exact original notices/theme and resource table preserved. Structural upgrade identity is verified; install, physical play, actual DPI and frame performance HOLD.

Review only; no owner changes, merge, signing materials, raw APK or deployment instructions in this handoff.
