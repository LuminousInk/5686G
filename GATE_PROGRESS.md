# Gameplay and world gates

Masterplan copied from dot/gameplay-world-masterplan at 2613fb22dde4e3cf8f8f707cbb5d6995502ef652. Started from c4432cb (three-approach yard including Phase 3). Initial upstream push succeeded.

| Gate | Scope | Status |
| --- | --- | --- |
| 0 | Baseline and archive | Verified |
| 1 | Resources and Field Pad | Verified |
| 2 | Progression and dialogue | Verified |
| 3 | Gunplay and workbench | Verified |
| 4 | Enemy AI and character imports | Verified |
| 5 | Vehicle and mounts | Verified |
| 6 | Power and gameplay lock | Verified |
| 7 | I-35 | Verified |

### Gate 0 — Synchronize Phase 3 and connect optional archive slots

Merged 37989b6 with c4432cb. No addons installed. Archive ee10e1e contains 357 records and zero ready binaries. Wired five weapon, five building and ten SFX slots with local fallbacks. Reserved junk, buggy and metal paths. All ten Forward+ captures passed bash tools/render_qa.sh.

bash tools/verify.sh exited 0 with clean logs. RESULT passed=149 failed=0
Implementation commit fc1cf715fa3890f51e1b8e865a02e995f5912cc4

### Gate 1 — Unify six resources, world pickups and Field Pad

No addons installed. The archive junk mesh slot falls back to two field kits. Existing v1 saves translate stim and salvage. Updated HUD, recipes and trading. All ten captures passed bash tools/render_qa.sh.

bash tools/verify.sh exited 0 with clean logs. RESULT passed=150 failed=0
Implementation commit b3be515deaa8dab93bde52f2253cc537bb23ee66

### Gate 2 — Persist flat perks and focus conversations on Ticket and the Dealer

Installed Dialogue Manager v3.10.4 and Phantom Camera v0.12.1.1. Added Ticket and Dealer local character slots with fallback capsules. Twelve perks, including vehicle bonuses reserved for Gate 5. All ten renders passed against the previous baseline before refreshing it for the new autoloads.

bash tools/verify.sh exited 0 with clean logs. RESULT passed=151 failed=0
Implementation commit 0c81952d5dbc00b6a6ee5716477fd0dca0d36b1d

### Gate 3 — Add workbench, weapon handling and spatial audio

Installed SpatialAudio3D 2709774 and Limbo Console 40c6d35. Wired five mesh slots and two spatial emitters. No approved audio or meshes present. Registered spawn_car for Gate 5. All ten captures passed bash tools/render_qa.sh.

bash tools/verify.sh exited 0 with clean logs. RESULT passed=152 failed=0
Implementation commit 15e087a1838ac6c4e6d547f5397ae19eccb5fa2c

### Gate 4 — Drive three enemy profiles with LimboAI and Jolt ragdolls

Installed LimboAI v1.7.1 Linux x86-64 and Active Ragdoll v0.5.0. Native HSM loaded under headless Linux. Character and enemy slots use VisualRoot with physical mannequin fallbacks for humanoid hostiles. Tripo files pending. All ten renderer checks passed.

bash tools/verify.sh exited 0 with clean logs. RESULT passed=153 failed=0
Implementation commit 4bfcf2e95494cd8a8508292decbca43bfe69e293

### Gate 5 — Drive and customize the Jolt yard buggy

No new addons. Connected the optional buggy mesh path, four wheel nodes, Phantom Camera chase and hood views, four hardpoints, trunk and repair. Articulated fallback active. All ten renderer captures passed.

bash tools/verify.sh exited 0 with clean logs. RESULT passed=154 failed=0
Implementation commit 12dc4d4747939314b30104f8926de9b8ef3413fd

### Gate 6 — Power settlement defenses and lock Roundhouse rendering

Installed godot4-catenary a4ec700 with off-tree ownership fix. Wired optional light, generator and material slots. Validated all recipes, assault and powered save restoration. bash tools/render_qa.sh exited 0 across 11 views including power_bay. Upper bounds 552 draws, 917541 triangles, 1.90 GB estimated.

bash tools/verify.sh exited 0 with clean logs. RESULT passed=155 failed=0
Implementation commit da0b6fd8f4896730125d2b864f42374648fb0ce8

### Gate 7 — Stream the I-35 greybox from San Antonio to Dallas

Installed Terrain3D v1.1.0-stable Linux x86-64, Road Generator 0.9.5 7cbefde, ProtonScatter 4.2.0 7198cc0 and Sky3D v2.1.0. Reused soil PBR maps and instanced greybox foliage. Continuous Jolt drives reached Dallas and rejoined I-35 from SH-130. bash tools/render_qa.sh passed all twelve views including i35_drive. Mesa llvmpipe peak estimates were 2,175,034,790 VRAM bytes, 552 draw calls and 917,541 visible triangles.

bash tools/verify.sh exited 0 with clean logs. RESULT passed=156 failed=0
Implementation commit 98fb8f6fcfe63c4a94a669ef64e83470b5540408

### Post-Gate 7 cleanup — Mutant assaults, release console gate and QA audit

No new addons. Waves one to eight use hounds, skirmishers, brutes, technicals and rammers with Gate 5 mounts. Limbo Console is inert outside debug builds. tools/audit_overnight.py skips vendored addons and lists placeholder assets as pending. All twelve captures passed bash tools/render_qa.sh.

bash tools/verify.sh exited 0 with clean logs. RESULT passed=156 failed=0
