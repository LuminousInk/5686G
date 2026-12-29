# Outdoor equipment rehearsal

This optional lab host places an equipped watch in an already loaded, disposable world. The existing player, lighting, streamed terrain, collision bodies, save logic and camera remain under owner control. Guards use their armed breathing loop and distance schedule. They hold fire and stay out of the session target list. The host creates no persistent NPCs.

## Inputs

Keep the plan, equipment, references, images and measurements outside Git. Use the same private source variables as [the lab](README.md) and the [encounter](clash.md). Pass the absolute plan path and a separately trusted SHA-256. The plan has six fields.

| Field | Meaning |
| --- | --- |
| `format` | `mutant-lab-outposts-1` |
| `sector` | Exact loaded sector ID and zone file stem |
| `zone_sha256` | Digest of that revision of the sector JSON |
| `encounter` | Existing private encounter reference with `path` and `sha256`, including armed idle and fall evidence |
| `posts` | One ordered row per existing loadout |
| `routes` | Approved protected paths as polylines of world XZ points, matched in order against the current host data before deployment |

A post has exactly `anchor`, `role`, `loadout`, `offset`, `facing` and `range`. Use the existing permanent object's `instance_id`, the case-sensitive wearer label and its loadout digest. Two guards may use the same permanent landmark. Each wearer and equipment record occurs once. Pickups, salvage and editable building pieces cannot serve as anchors.

`offset` is a horizontal displacement from the anchor on world X and Z in metres. `facing` is a nonzero world XZ vector. `range` places a test sightline point along that direction, 4 to 15 metres away. It never moves the player or changes weapon reach. Supply only the approved additional layer parents. They must share the session's World3D. Direct children of those parents and of the streamed sector form the anchor index. Ambiguous identities invalidate it.

## Run from an isolated host

Use 1–32 protected routes, each with 2–128 points. Integer host coordinates and their JSON equivalents match exactly. Compare before reducing precision to engine vectors. A moved point, reversed segment, repeated adjacent point or missing route rejects deployment.

Stage any optional owner layers using their own validation and source pins first. Use a fresh user directory, the real game scene and a physics boundary after sector construction. The caller owns the following variables. `game` is the existing session, `parents` is an array of approved layer roots and `routes` is the live protected route list. The source-only lab has no dependency on an unmerged layer or a production autoload.

```gdscript
const Witness = preload("res://tests/mutant_lab/post_witness.gd")
const Watch = preload("res://tests/mutant_lab/outdoor_watch.gd")

var watch := Watch.new()

func exercise(game, path, pin, parents, routes) -> bool:
    var proof := Witness.new()
    if not await proof.run(game, path, pin, parents, routes):
        return false
    return watch.deploy(game, path, pin, parents, routes)
```

While deployed, call `watch.step()` once per physics tick at 60 Hz. A pause or modal freezes the watch. A missing sector, changed anchor or invalid pose closes the group. Log `watch.issue` on failure and stop stepping. Call `watch.close()` before freeing the session, unloading the owner layers or changing sectors. The host should never reuse the loaded scene as a player's actual save.

## Placement acceptance

- Check the first physical surface from 48 metres overhead at the actor, the sightline mark and a 7 by 15 grid over each full landing reservation. Accept only the session terrain or its original depot floor. A short local ray alone can accept a position inside a one-sided rock mesh.
- Require one common surface per landing area, height agreement within 2 mm, level normals and clear headroom. Reject roads, collisions, overlapping reservations and protected route segments crossing the expanded oriented box. Keep the glTF visual front on +Z.
- Trace the sightline in both directions before deployment and from the player's test eye to the actual capsule afterward. Inspect real rendered views as well. Physics does not see every decorative mesh.
- The native witness checks the equipped pose, quiet timing, two-way placement proof, negative controls and teardown. Its stale-anchor control changes only a private expected transform. It never moves an owner object or consumes a pickup.
- For a composed route, repeat the owner's walking, salvage, buggy reentry and restore checks. Compare access surface rays and persistent landmarks. Allow the owner's normal removal of the collected salvage. Record whether actors were present during driving separately.

This is outdoor-only sampling. A roof or overhang is intentionally outside the supported case. Revalidate after changing any anchor, route, equipment geometry or action envelope. A passing probe cannot grant distribution rights or authorize owner integration.

## Braced fire at the same posts

Use `post_fire.gd` in a separate disposable session for one ordered burst at a time. It inherits placement, route exclusion, dismount staging and teardown from the watch. It uses a planted stance between bursts. The mobile schedule holds distant samples. This exercise has no patrol, melee, death or target registration. Keep the quiet route witness on its own encounter pin.

The outer layout remains the same. Change each `loadout` pin and supply a separate `encounter` reference for the firing pass. That file has four fields.

| Field | Value |
| --- | --- |
| `format` | `mutant-lab-post-fire-1` |
| `arsenal` | Private path and SHA-256 reference to the complete arsenal |
| `bounds` | Positive metres in order of half-width, height, rear and forward extent |
| `brace_sha256` | Pin of the approved hold take shared by the rotating weapons |

Measure the entire equipped sweep, including the boots, armour, grips, muzzle, recoil and any reload. Pad the envelope outward. Use the union of the measured bounds when mixing weapons. The runtime checks the supplied reservation and muzzle. The private author still needs the full posed mesh checks before approving a new combination.

The heavy hold keeps the rear right hand higher than the forward left support in +Z visual space. Both hands stay above the muzzle. The pin, actual rotor, stream firing profile and grip order must agree. Other guns keep their distinct holds. Do not reuse the walking or falling clips from a different grip. The tested heavy plan uses a timed ammo reset with an audio cue. It has no magazine handling animation.

1. Add the private host layers, settle the stock player and wait for the sector to finish loading. Pass the current protected paths and the same extra roots used by the quiet watch. Set `MUTANT_LAB_SOUND=procedural` to enable the local effect bank.
2. Call `deploy` on a fresh instance and wait for the next physics boundary. From the player's clear observation point, request `order(i)` with a zero-based row. A return of `true` accepts one burst request. Check the Boolean result of `step()` every physics tick. The host owns player input.
3. Use the warning to sidestep. The shooter stays planted, so leaving the line can avoid every shot. Recovery and an empty magazine delay a new order. Entering a vehicle or obstructing the actor reservation stops further trigger demand. The existing session decides actual damage. Keep save writes disabled.
4. The isolated test below spends HP and repositions the player at each test mark. Use a fresh unmodified session with 100 HP and no resistance. Disable manual input for this test. Supply a braced row whose observation point has space for a right strafe.

```gdscript
const Check = preload("res://tests/mutant_lab/post_fire_witness.gd")

func prove_fire(game, path, pin, parents, routes, braced_row) -> bool:
    var test := Check.new()
    return await test.run(game, path, pin, parents, routes, braced_row)
```

The witness compares the barrel direction, emitter and hit on every round. It checks a pause, real player movement, an off-axis order, a second burst, reload, optional sound timing and a displaced lab actor. It also checks that the host target list and XP survive cleanup. The shot test is independent of the public game build.

## Breathing and reaction on a firing post

Use [post_motion.gd](../../src/tests/mutant_lab/post_motion.gd) for guards with different grips. It keeps the placement and order API above. It provides a visual response hook for the host and leaves target registration, health and rewards to the caller.

### Prepare each stance

1. Fit a two-hand hold. Pin the entire take and use it in each style that belongs to the grip.
2. Prepare one [guard](guard.md) and two [reactions](impact.md), one flinch and one longer stagger. Use `impact.py --guard` for the idle. Add `--braced` to **all three** preparations only for a rotating weapon with offset feet. Include `--rendered --detail "$detail" --detail-pin "$detail_sha"` in every run. Use a separate output directory for each action.
3. The brace must close at the pelvis and every keyed rotation. The solver uses the first loaded pose as the leg reference, reconstructs each knee plane and preserves the ankle and toe transforms. It rejects unreachable limbs. The two control paths have distinct motion digests. Walking and running retain their calibrated starts. Sweeps cannot use this option.
4. Validate garments, props and spin clearance against the native samples for every wearer. Recalculate the entire swept volume before using the firing plan. A muzzle inside the box does not certify that the drum or shoulder spikes fit. Include footwear height, spinning parts and recoil in the reservation.

### Mount and exercise

Use the same sector plan with its `encounter` reference pointing to a new document. The document has exactly three fields.

| Field | Value |
| --- | --- |
| `format` | `mutant-lab-post-motion-1` |
| `fire` | Reference to the firing plan with the updated bounds |
| `sets` | One set per distinct hold digest present in the arsenal |

A set contains `stance`, the hold SHA-256, and `idle`, `flinch` and `stagger`. Each action has a `take` reference and a `report` reference from the same preparation run. References use the external path and SHA-256 convention above. The loader rejects unused and duplicate sets. It checks the display, source, calibration, brace mode, native sample counts, contact and hand measurements. It compares both endpoints with the full equipped skeleton.

Call `order(index)` on the physics clock. The guard returns along the breathing path, then checks the firing lane again before spin-up. A blocked lane cancels the order. Call `respond(index, strong)` on confirmed contact to interrupt the order. A stronger hit can escalate an existing reaction. Another guard can react independently. Distant idle sampling never skips a shot, reaction or return to the firing stance.

For a disposable rehearsal use the same `run` call as the firing witness above with `post_motion_witness.gd`. It injects incoming cues and exercises outgoing player damage, interruptions during breath, spin-up and recoil, simultaneous hits, pause, phase recovery, ammo, sound and teardown. It expects a fresh player with 100 HP. It does not fire the player's weapon.

## Return fire with the session weapon

[PostDuel](../../src/tests/mutant_lab/post_duel.gd) adds damageable actors to the same outdoor watch. Use a **new, disposable session** without an active save, automatic saves or manual save controls. This test spends real session rounds, AP and HP, and can earn XP. No reward or resource is rolled back on close. Only the lab bodies and temporary enemy records are removed.

Use the same post layout. Point its `encounter` reference to a document with exactly these fields.

| Field | Value |
| --- | --- |
| `format` | `mutant-lab-post-duel-1` |
| `motion` | Reference to the guarded post plan above |
| `plates` | Reference to the [impact surface](impact.md) table for the armor in this roster |

1. Deploy after sector loading and wait for physics registration. The lab body uses the stock capsule radius and a standing height measured once per hold on the displayed body, plus the footwear lift. The horns, flame and weapon grant no extra hit area. The shape stays fixed through breath and hits. Each row uses a temporary copy of the firing controller's existing opponent profile, with the row's name for the HUD. No actor receives a persistent sector identity.
2. Keep normal player commands on `GameSession`. Call `order(i)` on a clear firing lane and call `step()` every physics tick. The player can dodge, fire back with `game.shoot()` and reload with `game.reload_weapon()`. Check `step()` and stop driving the post on failure. Close before changing sectors.
3. The host ray and receiver decide damage. On a confirmed hit, the lab optionally places a surface cue at the first visible triangle along that ray. Only tagged plate gets a spark. A capsule hit in empty space still counts for the host. A miss creates no lab hit. Existing head marks do not change damage.
4. Listen for `received(index, hp, terminal, tick)` after the host has applied HP, target membership and XP. Multiple hits before one active step coalesce to the strongest reaction with the latest HP. The lower half of the health bar uses stagger. A lethal hit stops further orders and spins down the rotor. This adapter locks the final pose. It does not animate a fall. Do not also call `respond` for the same shot.
5. Call `close()` even after early exit. Callbacks disconnect, foreign target order and replacement records survive. No lab entry belongs in a saved sector.

For the positive test use the same witness call with [post_duel_witness.gd](../../src/tests/mutant_lab/post_duel_witness.gd). Use the standard starting sidearm, a full reserve, no upgrades and six cleared marks. The witness takes one round from each post and fires five back, including high and body marks. It checks rewards, reloading, visible impacts, cessation of fire and cleanup. In another fresh session run [post_exit_witness.gd](../../src/tests/mutant_lab/post_exit_witness.gd) with a valid row. It checks a stale plan, a miss, pause, immediate actor removal, record replacement, listener counts and in-memory snapshots. Neither witness writes a save.

## Play the landing after a terminal hit

Use [post_falls.gd](../../src/tests/mutant_lab/post_falls.gd) for the complete stationary exchange. Point the outer layout's `encounter` at the [post landing index](fall.md#intact-release-at-an-outdoor-post). That index refers back to the duel above. Keep all the same host restrictions. Never feed the duel and the landing adapter the same hit.

1. Run the 480 Hz [fall witness](fall.md#native-acceptance) on the inner index. Check the exported geometry as well. At mount the [proof reader](../../src/tests/mutant_lab/landing_proof.gd) matches source, rig calibration, display and sample count. It checks the measured skin errors, graphics samples, support, contact and clothing evidence. Rigid contacts within a body region still need visual review.
2. Reserve the larger of the firing and landing extents on each axis. Recheck all protected paths, the overhead space and the whole floor. A mark that passes while standing can fail as soon as a shoulder or barrel reaches beyond it. Move only a private test mark if it fails.
3. Call `deploy`, `order`, `step` and `close` as for the duel. Target removal and reward happen on the session tick. Leave the visual alive. It returns from the exact breathing, recoil, reload or reaction phase and releases the equipped item. The rotor coasts. Both hands open on the intact release.
4. Listen for `landed(index, event, at)` for the three [physical cues](fall.md#events). Each position is in world metres. Effects and optional sound already use those points. Never spawn another weapon, award resources or apply damage in this callback.
5. A blocked reservation holds the landing until it clears. A pause freezes the lab clock. Wait for `entries[i].settled` if a review camera needs the last frame. An entry exists only after the terminal response. An unloaded anchor, missing mesh or invalid target ends the exercise. Always close on exit.

Run [post_falls_witness.gd](../../src/tests/mutant_lab/post_falls_witness.gd) on the **outer** layout in a fresh host. It repeats the six-post return-fire test, steps the player into each landing, pauses and resumes, checks cue order, floor location and optional spatial audio, then checks the final pose, XP and teardown. Keep normal input disabled during the witness. Run a second time on a new session with `MUTANT_LAB_SOUND=procedural` to exercise the original synthesized effects.

## One advance before spin-up

Use [post_advance.gd](../../src/tests/mutant_lab/post_advance.gd) in a disposable outdoor session on Godot 4.6 at 60 physics ticks per second. Set `MUTANT_LAB_PROFILE=mobile` before deployment. Optional `MUTANT_LAB_SOUND=procedural` uses the existing dry effects and boot slots. Follow the deployment and teardown steps above. Keep the approved paths and the original post coordinates. No new save fields or host callbacks are required.

1. In the outer layout, set `encounter` to a path and digest for a `mutant-lab-post-advance-1` object. Its other fields are `terminal`, a reference to the post-falls plan above, and `moves`, an ordered array with one entry for each braced post. Other weapons keep their existing actions. Pair each row with the exact `role` and `loadout` digest in the layout.
2. Give the row two further fields, `stride` and `brake`. Each contains four path and SHA-256 references called `track`, `report`, `surfaces` and `extent`. For the first two use the outputs from the [stride](../../tools/characters/mutant_motion/stride.py) and [stop](stops.md) runs with the same hold and donor. Pick one approved speed per post. The assembled pair must cover all four footfalls, every playable stop and the return to the original hold.
3. Use independently measured contact and extent results. In both receipts retain the original audit hash as `source_sha256`, and the checked track hash as `track` for a stride or `stops` for a brake. The contact receipt supplies `hz` (480), `poses` and `samples`. Index each sample by the measured loadout digest in `name`. Require `ok`, zero intersections in `skin`, `between` and `prop`, and measured boot `floor` error and planted `drift` under 0.5 mm. Count only playable brake poses. The extent receipt supplies `bounds` with min/max XYZ pairs in metres for `display`, `assembled` and each measured loadout digest. Include the actual gun, clothing and boots. Missing evidence blocks deployment. Hashes bind the supplied evidence and cannot establish that the measurement was performed.
4. Call `order(i)` from the physics clock. An accepted order finishes the idle return, takes one straight step sequence in the visual +Z direction, then rechecks the actual muzzle ray before the tell. A clear sidestep during movement cancels the attack. A dodge after commitment may leave the player clear of a firing burst. The gun cannot track sideways. A subsequent order uses the planted endpoint. `footfall(index, side, at)` supplies the evaluated world-space foot joint on the first physics tick after each contact.
5. Keep calling `step()` once each physics frame. The session applies damage. A hit cancels fire immediately, carries the supporting foot through the chosen brake window and starts the reaction at the measured hold. A lethal follow-up inherits the same window before release and landing. An occupied reservation stops visual progress. The roster, cooldowns, occlusion checks and XP still use the duel adapter.

The host checks the complete swept reservation against roads, anchor floors, protected routes and neighboring reservations. The supported case is a level static floor, a fixed facing and one short advance. It does not provide navigation, general pursuit or live-sector persistence.

Run [post_advance_witness.gd](../../src/tests/mutant_lab/post_advance_witness.gd) and [post_interrupt_witness.gd](../../src/tests/mutant_lab/post_interrupt_witness.gd) with the outer plan in separate fresh sessions. The first checks timing, a blocked lane, pause and grip throughout, then repeats all duel and landing assertions. The second expects the six-post test order with braced posts at indices 2 and 3. It uses real rounds to test an interrupted stop, an early dodge and a lethal hit during braking. The all-braced run adds reactions, a zero-tick hit and a late stop. Both exercise corrupt and mismatched evidence. Use the retirement witness with `duel` set to a fresh advance adapter.
