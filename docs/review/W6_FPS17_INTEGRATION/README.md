# W6 + Claude PR17 integrated review candidate

**Review transport only.** Pinned base W6 `d925eb85976056b99fc70094672e9a4437d3874f`; Claude FPS `a509af899f9584fc3a31919c30a7d6250af67f6c` (PR #17, includes #14), proven common ancestor `30c99e0a0e585363a24f3c81d90780157f6286e4`. Exact final source patch SHA256 `d460d4ccd8c18f1edde7365aca89f03c6e4d3c5225dd539dd7a4f4be8f80b149`, 55 text files/3,282 insertions/223 deletions, no binaries or artifact hash replacement. Native integration staged and tested only in disposable local checkout. This PR does not apply or merge runtime files.

**Use this combined patch OR perform the component merges yourself, not both.** It adopts #14/#17, the verified runtime fixes in #18, direct dialogue #19, W6 world-data review #20 (supersedes #15/#16 at W6), and the additional scoped integration fixes below. Applying the older individual patches afterward duplicates work.

## Merge recipe
The actual `git merge --no-commit --no-ff` found the expected four text conflicts:
- Keep Claude Field Pad implementation (old title string removed), preserve current W6 game data.
- Keep Claude HUD, with W6 San Antone spelling and correct on-foot vs car mileage.
- Keep W6 render QA script with seven world views, isolated view support, and world gameplay-loop skip.
- Keep the historical W6 Phase 3 budget file **stale on purpose**; do not relabel images. It must be replaced by freshly captured evidence once source is applied.
The shared session/resource changes auto-merged disjointly; verified W6 salvage, encounter, streaming and persistence behavior retained.

## New actual integration fixes and native checks

- **Recoil/FOV hitch:** initial combined run was 166 passed / one clean-runtime failure, native FOV setter errors during heavy frames. Existing explicit Euler spring becomes unstable at .3/.5s; exact real Viewmodel diagnostic reproduced projected negative FOV and the same engine error. Replace only the spring integration with analytic solution to the original damping30/stiffness430 oscillator, preserving impulse and gameplay aim. All six real Viewmodel timestep cases 0.0167–0.5s pass, no invalid FOV. Refined and final full native runs both **167/0**, strict RPG data/save validation, schema, UV and budget checks passed.
- **Merged actual input:** atlas gets its raw mouse/keyboard route before terminal UI translation, does not appear as pause screen. Actual routed N, left press/release, blocked and allowed right-click native pass. Field Pad visible Close on all four pages; mouse, keyboard and gamepad actual paths pass.
- **Compact UI:** actual native window 320×568 and 390×844 exposed adjacent click target intersections. Gap on action row plus clipped tab hotspots fixes all actual pairwise overlaps: eight Close clicks and eight tab clicks passed, no mutation of inventory/quest state. This proves hit geometry, not screenshot/art quality.
- **Field Pad objective:** report now says return to Ticket and report No. 6's status, reflecting the actual read-only maintenance tag; no fake inventory item. Native actual quest→Field Pad→original choice/reward canary **23/23**.
- Previous verified W6 fixes (parked car streaming freeze, checkpoint preservation, canonical salvage IDs, Boneyard static spawn clearance, three optional CC0 source models/four salvage slots) and PR17 queued trigger and mileage fixes are included. Component receipts under PRs #18/#20 and issue follow-up remain the source of their exact independent native tests.

## Actual optional rifle and hands (private local proof)
Used the exact Diego-supplied SHA01cc0134… model, no external transfer of the file or derived asset. Claude's exact packer generated 33,027 triangles, 19 images at 2048×2048. Verified all original mesh instances and accessor values matched; source evaluated art placement parity worst error 4.86e−17m (original wrapper transforms cancel). Source base-color images are RGB, alpha factors all 1 and no vertex color alpha; conversion to opaque does not drop source transparency. RGB/JPEG conversions are not lossless; the final appearance still requires a real render. Existing MIT Handcraft source exact hash locally repacked with its notices.

Actual asset-enabled Godot 4.6 import and native canary succeeded: six real rifle meshes, 33,027 triangles, 19 native 2K texture resources, both sides in the imported 34-bone rig, cell and muzzle nodes available, accepted virtual shot and actual reload with moving/restored cell. These are **native functional and geometry receipts, not footage or a physical GPU/visual-quality result**. No original Fallout sound is claimed. Optional assets remain ignored/unshared, separate from fallback verification.

## Owner acceptance
On exact current base in a disposable checkout:
```sh
git apply --check W6_FPS17_INTEGRATION.patch
git apply W6_FPS17_INTEGRATION.patch
git diff --check
```
Copy temporary relevant witnesses into `src/tests/` and run Godot 4.6 official 89cea1439 with matching resource import. The source hash changed: actual fresh 12 gameplay + 7 world Forward+ captures and normal `bash tools/verify.sh` are mandatory before adopting. Do not copy previous hashes or skip evidence checks. No active branch writes, no automatic merge. The local display/socket gate remains unavailable; no actual screenshot or video generated from this candidate. Owner renderer is the remaining hard gate.

The direct component reviews are not merged by this bundle. If W6 or Claude changes, compare/rebase against current exact HEAD before applying. Keep review-only source diffs and permitted optional asset installation separate.
