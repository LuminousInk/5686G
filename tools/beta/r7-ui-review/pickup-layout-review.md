# R7 pickup notice + static touch-layout cache

Incremental review against exact previously verified private R7 bay+trade source:
`R7-pickup-layout-incremental-review.patch` SHA256 3c92c2e6479a1597d874ca2b67f5f2960f3db3192f1dc6534b4a14e938d06a56. Exactly two runtime files. Clean `git apply --check` on that source passed.

Optional consolidated review/future packaging source against exact previously delivered R6 source:
`R7-consolidated-runtime-review.patch` SHA256 d5c78fc6b7caeaf63166c693c430b0524a8a0b9b6c2c79ef659aca8d06084a83. Three runtime files only: field_pad, touch_controls and vehicle_bay. Clean `git apply --check` on R6 passed. Full source-file hash comparison excluding local .godot import cache confirmed the only additional file in native test candidate is the separate previously verified explicit Mobile policy test. Exact before/after SHA256 in `source-pins.json` (SHA256 9798fa580ef5aba7299e4294933bac9a6434fc3f8d0efd30bb1aad6870f186b2). Do not apply the incremental and consolidated patches cumulatively; these are alternatives with different bases. Neither includes APK, version metadata, test-only patch, deployment, new asset or owner changes.

## New scope

- `field_pad.gd`: actual collected junk message says Pad > Scrap when existing touch controls are enabled. Keyboard notices retain Tab to scrap. Existing collection, pending item and manual scrap transactions unchanged; no auto-scrap or new item.
- `touch_controls.gd`: exact prior mode and logical overlay-size cache for the static walk/drive/build button rows only. Cache invalidates when dynamic mode or overlay validity changes or size changes; existing geometry, per-button hit routes, existing trade/Retry dynamic layouts remain. No cached modal/dynamic layout, no control or action changes. Earlier bay and trade copy improvements retained.

## Actual evidence (Godot 4.6 native headless)

- Pickup focused13/0, actual log SHA256 9c0de8ba24e2fa95f18c1338f6bedaa51c5a50b0dfd3b09fb83f456ce8ae748d. Actual pickup and desktop old copy, pending item state and no auto-scrap verified.
- Minimal isolated static-layout native A/B: actual generated button records **5536 →52**, 99.06% fewer in the sampled static sequence (not FPS or full-game allocation telemetry). Exact geometry in all eight static rows and 24 dynamic cases, 4 actual hit-route cases, invalid overlay rebuilt; actual log SHA256 6b9ca2343b983c7572672fdaace5f8ccecc694be6b81c4eeef91d9747934fdf3. Candidate clean touch SHA256 1d324ed68e9f407976e150179dfbe83cea83ce82c188e832e25a22b71cf4bd31. No physical device or GPU timing claim.
- Prior bay focus24/0 (log a0997ed066274abe1f51eb72374cf61d7faab0310413671026afcd4fc3b04c42) and trade focus21/0 (log fe84509d1a4ee2d0519abca86a2a58b7935e4f970530b5bbb8f0e3edfe224aeb) already verified separately, not recounted as new focus checks.
- Actual combined final R7 original touch/death/Back 53/0, exact log SHA256 d1f1277539af05ed6c2f2151dec1959bd31feecf6f25471d3c78ac5ae47c8e09.
- Actual combined final R7 full explicit Mobile policy168/0, exact log SHA256 bad925301dc5f0ec00100e80b9a4ac76ab75c7b7b33e9324196ad6e3e5fbabea. All 168 labels exactly same prior verified R7 and R6, no runtime warning/error. Strict actual generated save PASS log c4a305762fd3b8d4b1c4565277af0d6e08d9e2bdd9d3acfe1326155c62c1f026; save SHA256 a4774ac26eb1109f2ac1c225139247e4c5c3f9e273fa08385c59f1b8cff48460. Isolated HOME/XDG, disposable save; explicit `-- --touch-controls` and `-- --mobile-render-policy` respective modes.

Separate test-only explicit Mobile patch SHA256 a5b0b907445e5db509b64cf8d52e398a11032bf1d7e928cc461f9457c2d392c4. Default desktop tests untouched; original Mobile-running-desktop baseline 160/5 and combined reliability163/5 historical failures retained. No desktop test waiver. R6 remains the actual delivered APK; final R7 has not been exported, signed or released. Physical Android play, visual appearance and actual performance remain HOLD. Review only; reconcile against current owner independently if its source differs.
