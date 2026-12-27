# R5 Android friends beta: source-only reproducibility and owner port map

**Scope:** private Android release 0.1.4-friends-beta (versionCode 5), arm64-v8a. This note is source-only; no binary assets, package links, signing keys, credentials, or production branch write. Actual Android device install/gameplay/render approval is not claimed. Public owner world reference remains `83362f4fa230506856f134257d9965100212a708`; Claude FPS WIP is a distinct branch and not merged wholesale.

## Exact integration order

Use source-only review branch `dot/mobile-death-retry-fix` at `642e8ff1aa21c9bcf88494c9938730dabf433bbb` as the R4 logical public source, then incorporate the following three reviewed patches (not asset/model imports):
1. [Empty optional enemy visual](https://github.com/LuminousInk/5686G/tree/877eb48a5e08ca275e6f3197d7880e4cfb6bcf76) — reject empty valid visual scene, retain original mannequin/ragdoll/ordinary collider. Rebase its tiny guard at the single R4 `Humanoid.setup` anchor, preserving R4 event animation code.
2. [Defense stagger consistency](https://github.com/LuminousInk/5686G/tree/73401cf859ac536238a25d0ffceb63c7292f6390) — consume existing virtual 11-tick stagger before structure damage, resume existing event/cooldown, no changed gameplay stats.
3. [Vehicle encounter occlusion](https://github.com/LuminousInk/5686G/tree/dbcf2397f20e274725bca4bab96fa17c5a2940f2) — existing virtual proximity/rate/damage only if current native collision ray reaches actual vehicle hull center; solid wall otherwise preserves ordinary pursuit. R4 hull first-child contract verified; do not blindly port to Claude's different truck.

The combined R4 seven-file review patch is SHA256 `762df63343f1a4f2a338e8cdc333567d451cc4077e4ed4bdb13c0888b1f39a70`; clean `git apply --check` and actual private R4 validation passed these three new checks. Exact final R5 Git blob IDs for the seven files:

| Path | Git blob |
|---|---|
| src/actors/humanoid.gd | 87b2005d24da669dfb43d9d22c5d9fe84fc34fb1 |
| src/gameplay/defense.gd | 6527d9792a7ec838c004d1987a26c1fca02307de |
| src/world/encounter_director.gd | 2efd1b838212528830402f8ee07ed7b4e8e29296 |
| src/tests/defense_checks.gd | 0761c52fd3d5919e9e57c4e885dcd45ecd89070b |
| src/tests/garden_checks.gd | 814f9cb3afcc15467cd1a79db01c9a1a7f6b9fa1 |
| src/tests/run_all.gd | b959688d2f09d4583edf61d13efdb238ff67c684 |
| src/tests/fixtures/empty_enemy_visual.tscn | 7fd1d2b943fcc1caeb478475b2084d52b7d95dbd |

No changes to Brain, player/weapon data, ammo or touch routing from these three guards. Full owner integration and fresh renderer evidence remain separate.

## Two source lines outside the combined patch

**Existing local R4 reload lifecycle guard** (not yet present in Git642e8ff): in `src/addons/active_ragdoll/active_ragdoll.gd` function `_on_skeleton_updated()`, replace only `if _running:` with:
```gdscript
if _running or not is_instance_valid(skeleton) or not is_inside_tree() or not skeleton.is_inside_tree():
```
Final Git blob `34b1f9c522036e6a3aff3e3e1803c604c25f7134`; SHA256 `7c69364a9a542f0c19de4dd0ab16e6090cd2f3c9f1d9be9cc5ec866b0f87ec98`. This preserves actual no-checkpoint scene reload without the old callback warning. Keep all existing death/touch retry behavior.

**R5 visible third-party credit** in `src/gameplay/hud.gd` paused block after existing mobile pause copy:
```gdscript
modal += "\n\nThe Milky Way panorama — ESO/S. Brunier\nCC BY 4.0 · used in original and modified forms"
```
Indent under `if paused:` (applies once to pause only). Final Git blob `0b68fb7c27684bb6be847207b09bab842e484a70`; SHA256 `41cf5d0aca70ea529f807ee709b413ecf8bfd1b5c73f045475b8fdd5c3724cce`. Official [ESO original image](https://www.eso.org/public/images/eso0932a/), [CC BY 4.0 license](https://creativecommons.org/licenses/by/4.0/), [Nunito OFL](https://github.com/googlefonts/nunito/blob/main/OFL.txt). R5 separate complete third-party notices retained, including original and modified sky attribution and Nunito OFL. No new GPL-held mutant imports.

## Existing R4 export-copy differences (not new R5 gameplay)

Public exact branch tree compared to final tracked source text: 14 changed tracked source files, zero missing. Seven tracked R5 edits are six files of the combined patch plus HUD; the new empty scene is an eighth new text path. Seven other tracked differences predate this R5 port:
- Rag callback guard specified above.
- `src/gameplay/session.gd` reads packaged `res://content/<path>.json`, not sibling desktop filesystem.
- `src/gameplay/conversation.gd` reads `res://content/dialogue/yard.dialogue.txt` (exact byte-alias of original dialogue; SHA256 665bb21828ffc669aa7e815600ea5bf1926a4c8c83dc22ba3cddbd92669acaca). Only other diff is removed comment, not NPC orientation code.
- `src/runtime_loader.gd`: packaged Roundhouse JSON path; existing conditional `--beta-package-smoke` startup check (release + addons + scene nodes).
- `src/world/corridor_streamer.gd` and `src/world/sector_delta_validation.gd`: packaged zone JSON paths.
- `src/project.godot`: existing PNG icon/splash in place of SVG / splash hidden. Mobile settings remain original local R4 settings.

These are export-copy packaging adaptations, not instructions to replace the desktop content layout. Canonical content was copied for packaged `res://content/` access. Final R5 source text compared directly to the exact tested combined R4 copy differs only in HUD credit and export preset version/export-mode metadata. VersionCode 4→5; version name 0.1.3-friends-beta→0.1.4-friends-beta; unsigned export then separately verified packaging. No signing material in this handoff.

## Actual receipts (not inferred)

- Native pre-credit exact combined R4: **163 PASS, 5 FAIL** (all three added gameplay checks, existing Gate1–7/W0–W6, Garden/Boneyard, clean runtime log PASS). SHA256 `8d76b0990b0c7ec545db6ca657dfad460d70bd06458270773c524cf51f1ecc67`.
- Five FAIL labels are unchanged Mobile-vs-desktop render assertions: four-cascade sun, half-size SSR/ambient occlusion, localized volumetric fog, SDFGI bounce isolation, SDFGI hybrid restored. Actual mobile source intentionally uses two cascades and disables these desktop effects; baseline/candidate lighting, project settings and render checks byte-identical. Exact original current R4 baseline full native is staged but not executed; do not claim actual baseline160/5 or relabel old renderer outputs.
- 42 content schema checks and strict RPG references PASS; strict actual save receipt SHA256 `c4a305762fd3b8d4b1c4565277af0d6e08d9e2bdd9d3acfe1326155c62c1f026`.
- Existing touch/death/reload native **53/53**, zero error/warning; SHA256 `d1f1277539af05ed6c2f2151dec1959bd31feecf6f25471d3c78ac5ae47c8e09`.
- Final one-line HUD credit independently validated actual native geometry **19/19** at 960×540 requested window/logical1280×720, seven visible lines, no overlap with seven 44-high action buttons, original resume/controls unchanged; SHA256 `0c0e720b9f4f064c2771329f833fde71b1dda0cb915c5d7075de070862064125`. Not a phone framebuffer/device proof.
- Final signed package structural manifest gate PASS; package ID com.luminousink.lonestar.beta, versionCode5, minSDK24/targetSDK35, arm64-v8a, launcher/Vulkan/addon libraries verified; both AAPT tools and alignment/signing checks passed per actual release receipt. Manifest gate SHA256 `28742711db11990fcb59e3ed973a4a3bc83a41089e29212612f5b1604690f0b5`. Package itself not included here.

**Owner action:** port source hunks only into the correct owned integration branch; retain touch/death/ragdoll lifecycle and original source assets. Do not merge older Claude WIP wholesale or regenerate renderer evidence text alone. Re-run actual native/schema and mobile-specific acceptance on exact resulting source; no new real device claim until tested.
