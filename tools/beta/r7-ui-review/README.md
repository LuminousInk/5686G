# R7 private bay and trade touch copy — source review

Base: exact delivered R6 v0.1.5-friends-beta (code6), signed package SHA256 ed1a8fafc3f526f7b550374d8aeb726d433d0ecd6fcae0ffd8a05efae38c8307. Candidate is private combined R7 source, not a released package and not necessarily the current owner checkout.

`R7-bay-trade-runtime-review.patch` SHA256 6c69110f170fa4a023e43df9c72852e4abec70f4d43477ab18f27867064bf696, `git apply --check` PASS against exact delivered R6 source. `source-pins.json` SHA256 c7f74c08f4813230c9755d8ab4a70b709fb79b32e218dfa8d191ce3c9a82c436 contains exact before/after file SHA256. Full source tree byte comparison excluding local .godot cache found only two runtime files and existing separate test-only Mobile-policy patch.

- `src/vehicles/vehicle_bay.gd`: mobile trunk instructions read Up/Down, Store/Take, Repair/Close and mount instructions Fit/Clear. Existing keyboard copy remains byte-identical for desktop; actual transfer, mount, repair, distance/selection and input unchanged. R6 01b088b044d524fa9ab8053d1241c7bc5109a232eb5f5b5b45891757f95b99a6 → R7 b76fc115bbfd3640cdba490778341f8b2f6aeb0f4efb6b8527a4714a899be766.
- `src/gameplay/touch_controls.gd`: shop choice buttons show current existing Buy/Sell goods names rather than bare numbers and show Confirm on the pending selection; conversations, choice IDs, actual commerce, Close and pending cancellation remain unchanged. R6 fe6c1ad7cbc561498818ed7d89bb959628b8503c5c63dd6368c220b552e3c184 → R7 4fe3f3770bfb9db55ab1295ea166b9d1524fb0af647f2588b0f5325289b7d6d7.
- Source patch does not include test-only `src/tests/render_checks.gd` explicit Mobile policy patch a5b0b907445e5db509b64cf8d52e398a11032bf1d7e928cc461f9457c2d392c4; default desktop asserts unchanged. No version, package, source assets, save schema or unrelated runtime changes.

## Actual native checks

Godot 4.6.stable.official.89cea1439, isolated HOME/XDG and disposable save, no actual physical-device claim.

| Scope | Result | SHA256 actual log |
|---|---|---|
| Focused mobile bay copy | 24/0 | a0997ed066274abe1f51eb72374cf61d7faab0310413671026afcd4fc3b04c42 |
| Focused trade caption | 21/0 | fe84509d1a4ee2d0519abca86a2a58b7935e4f970530b5bbb8f0e3edfe224aeb |
| Combined R7 touch/death/Back | 53/0 | d1f1277539af05ed6c2f2151dec1959bd31feecf6f25471d3c78ac5ae47c8e09 |
| Combined explicit Mobile policy | 168/0 | 390e5b534464d405f5f773f45238bbb27b01c65e6d66db5025ef0f7b1446c524 |
| Strict generated save | PASS | c4a305762fd3b8d4b1c4565277af0d6e08d9e2bdd9d3acfe1326155c62c1f026 |

Combined touch and full log have no warnings/errors, labels exactly match prior verified R6/R7 bay full native runs. Strict actual generated save SHA256 99412ccc15cf5578225b09b1d0f6857ee8362a266cd91fb29d23e72407784819. Test options: original touch witness `-- --touch-controls`; existing native run_all `-- --mobile-render-policy`. All earlier renderer baseline 160/5, combined163/5 desktop-policy failures preserved; explicit Mobile test is not reclassification. Native source/config/gameplay only, actual Android phone, framebuffer appearance and performance HOLD.

No APK export, signing, distribution, owner change or merge performed for R7. Review only.
