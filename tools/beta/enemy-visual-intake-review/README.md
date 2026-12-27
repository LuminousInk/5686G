# R7 enemy visual intake review

**Scope:** read-only audit of the validated private R7 release-profile candidate. This is an asset inventory and future intake handoff, not a gameplay or release change. No model files are included.

## Exact current source and native evidence

- Enemy definitions SHA-256: `c3c1f097ba3eba9f8ba5721bf73d9eb1de3b2d657b9b59a01dd85797e2158fd0`.
- Visual setup source SHA-256: `0f23523f92fb5b340bc3230ecf8dff9b4a939164fb349dce1a096bea5a0b3b79`.
- Godot 4.6 stable native full-profile regression: **168 passed, 0 failed**, log SHA-256 `9568d0c29f9320cc65806716cc3519adacc7dc4dbe35e493722d011470d18275`.
- The native suite verifies existing fallback behavior; it is not an artistic approval, fresh per-character animation source parity audit, or physical Android device performance test.

## Configured enemy visuals (3/7 authored paths available)

| ID | Configured visual path | Observed status and source |
|---|---|---|
| raider | `res://assets/characters/raider.glb` | Missing; existing humanoid mannequin fallback. |
| raider_veteran | `res://assets/characters/raider_veteran.glb` | Missing; existing humanoid mannequin fallback. |
| ghoul | `res://assets/characters/ghoul.tscn` | Present; wrapper references original-source Quaternius Zombie Basic GLB. 7,822 triangles, 50 bones, 15 listed animation clips, one 512×512 image. |
| ghoul_hardened | `res://assets/characters/ghoul_hardened.tscn` | Present; wrapper references original-source Quaternius Zombie Arm GLB. 5,670 triangles, 45 bones, 14 listed animation clips, one 512×512 image. |
| security_bot | `res://assets/characters/security_bot.glb` | Missing; existing box visual fallback. |
| deathclaw | `res://archive/npc/deathclaw.glb` | Missing; existing humanoid mannequin fallback, not a creature visual. |
| mutant_grunt | `res://assets/characters/mutant_grunt.tscn` | Present; wrapper references a local derived Zombie Chubby variant. 6,174 triangles, 50 bones, 16 listed animation clips, one 512×512 image. Not an unchanged author package. |

Raw source-derived geometry counts, joint counts, embedded image sizes and listed clips were verified from current GLB headers/accessors. They are not new runtime performance measurements. These independently authored assets are **not original Fallout game assets**.

### Exact present asset identity

| Visual asset | SHA-256 | Scope |
|---|---|---|
| Zombie Basic | `866a178edf09d7b0e3eb36ee8401f999839e241449184db7842ad2ec0e514739` | Original-source local Quaternius GLB. |
| Zombie Arm | `a88b78f0c5578937e81552d5526ee08fbebeebc1f0d2bc3ed8bd382c595fe6cd` | Original-source local Quaternius GLB. |
| Zombie Chubby base | `2ee77d1d1a87bbc0b1812ad05df0934c73049679de98911ca8309c0d737c4720` | Original-source local GLB, present but not the configured grunt wrapper dependency. 15 listed clips. |
| Zombie Chubby local derivative | `67a69b4f14777960d199fea115471a5e56da363fa96b8ad74b6ac21219eb5387` | Derived local variant referenced by grunt wrapper. 16 listed clips. |

## Priority: the unique apex visual

**HOLD.** The current apex enemy, `deathclaw`, has no authored model at its configured visual path and consequently displays a humanoid fallback. An authorized authentic original creature model is not available in the audited candidate. The previously verified independent Tyrant visual is not an acceptable direct substitution: a prior owner footprint/identity gate explicitly held actor attachment and limited it to a separate non-colliding debug visual. Its independent native source diagnostic does not approve gameplay use or authentic Fallout provenance.

Next intake should be one authorized, source-verified original creature or a separately approved independent design with identity and footprint evidence, not a cosmetic mannequin revision, speculative donor swap, or automated retarget. Preserve current visual fallback and all gameplay behavior. Do not download, bundle or distribute assets until their source and rights are resolved; no new geometry, package, gameplay/wrapper changes or new native job were made in this review.
