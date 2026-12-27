# R7 final five improvements — source review, no release

Baseline for incremental review: exact previously verified private R7 final4 (bay/trade/pickup/static layout). Candidate: exact private final5 with held-touch button paint feedback added. `R7-held-feedback-incremental-review.patch` SHA256 2726539ba18cfcf7686312ff4825efc67c4e4ffbb66211179467dab1fe14cd7c, exact one runtime file. Clean `git apply --check` passed on final4 source.

Alternative baseline for consolidated review/future packaging: exact delivered R6 v0.1.5-friends-beta code6. `R7-all5-consolidated-runtime-review.patch` SHA256 c9758f6ff37596f434bc448821f4a7f59a6719b862f494c26136f46e04bf2790, exactly three runtime files (field_pad, touch_controls, vehicle_bay). Clean `git apply --check` passed on delivered R6 source. These patches have different bases; do not apply cumulatively. Exact before/after source SHA256 in `source-pins.json` SHA256 5cd717ddfdc111911015d10a0d6e86bfc089e0885bdd08685c679546f275d4e1. Complete source-file hash comparison excluding local .godot import cache verified only one runtime file differs from final4; only three runtime files plus separate known Mobile-policy test differ from R6.

## New scope

`touch_controls.gd` now derives held-button style from existing captured finger dictionary. One cached ordinary StyleBoxFlat and one duplicated cached held style; only held background fill changes. Existing geometry, hit routes, caption, action, release/cancel, modal transitions, dynamic Retry, and static layout cache remain. No gameplay mechanics, action mapping, model/asset, save format, owner or export settings changed. Exact previous touch source 1d324ed68e9f407976e150179dfbe83cea83ce82c188e832e25a22b71cf4bd31, final touch source 6b62a6f467e9f121946b39d0cbff91fb355f24c0847a88a3c8eca137250df365.

## Actual evidence

Godot 4.6.stable.official.89cea1439, isolated native headless validation. No physical phone, actual graphical framebuffer or FPS claim.

| Scope | Result | Actual log SHA256 |
|---|---|---|
| Held-touch focus: actual touch capture/release/cancel, style identity, original geometry/modal | 23/0 | 3f26fa3c08706054f9dd66efa89e23e3853d211ed5ab890a4037e155a9e5a60f |
| Combined final5 original touch/death/Back | 53/0 | d1f1277539af05ed6c2f2151dec1959bd31feecf6f25471d3c78ac5ae47c8e09 |
| Combined final5 full explicit Mobile policy | 168/0 | b7a5eb1ccfc1effcf7bad8bb704e0bb547a7284a4461c80fd3235350f8952a63 |
| Strict actual generated save | PASS | c4a305762fd3b8d4b1c4565277af0d6e08d9e2bdd9d3acfe1326155c62c1f026 |

Both final integrated logs have no warnings/errors. All168 labels exactly same previous R7 and R6. Actual disposable save SHA256 1e5319bbb14fb54c033091e449286fb09987749957c1da45176bb5a96cda3d3c. Existing touch test option `-- --touch-controls`, full run_all option `-- --mobile-render-policy`. Separate existing Mobile-only test patch SHA256 a5b0b907445e5db509b64cf8d52e398a11032bf1d7e928cc461f9457c2d392c4, not included in source runtime patch. Default desktop assertions untouched; historical 160/5 and 163/5 desktop-policy failure counts retained.

Prior independent focused evidence (not new checks): bay24/0, trade21/0, pickup13/0, minimal static layout A/B5536→52 built button records over sampled sequence, 8 exact static and24 dynamic cases,4 existing hit-route checks. Source-only previous handoffs retain exact receipts. 99.06% fewer generated records only within the isolated static sequence, not measured FPS or full-game allocations.

R6 remains current delivered APK; private final5 has not been exported/signed/released. Actual Android install, device-specific behavior, visual appearance and frame/audio performance remain HOLD. No package/version/signing data or owner changes in this review.
