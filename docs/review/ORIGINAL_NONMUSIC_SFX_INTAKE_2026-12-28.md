# Original non-music SFX intake — Godot 4.6

Two independently authored sample packs acquired via the creators' normal anonymous $0 download. Both archives passed ZIP CRC and full FFmpeg decoding; **65/65** source WAVs loaded by Godot 4.6's native AudioStreamWAV loader in memory with exact sample counts and durations, 48 kHz, stereo/mono as authored, nonzero PCM16 runtime data (6,872,034 bytes combined). No sound pack bytes or game recordings are committed. No listening or game integration is claimed.

| Source | WAV count | Authentic source/license |
|---|---:|---|
| [Synthetic Frontier FREE](https://blackwaveform.itch.io/synthetic-frontier-free) | 15 stereo | Black Waveform; included license permits game use and edits with no attribution required, prohibits standalone redistribution and machine-learning use. Archive SHA-256 `91b913c2591606020737c2678e134e59c8efe692d0d7af35f1875145d8e02ae2`. |
| [Cozy Robots SFX](https://hiimspaceyyy.itch.io/cozy-robots-sfx) | 50 mono | Spaceyyy; included license permits game use and edits, prohibits standalone redistribution. Required project credit: **Cozy Robots SFX by Spaceyyy**. Archive SHA-256 `f71956a023d4288d6742ecbc091691dafadf07d0ffef8043d9d4bf8410d80f5b`. |

These are original independent game cues, not the Fallout game recordings. Keep developer copies private; acquire directly from creator as required. Candidate presentation slots for local auditory/game review only:

| Candidate source name | Sec | Intended presentation |
|---|---:|---|
| laser_shot_small_01.wav | 0.498 | Fictional energy shot |
| plasma_shot_01.wav | 0.910 | Alternate energy cue |
| shield_hit_01.wav | 1.481 | Energy impact |
| servo_short_01.wav | 0.724 | Mechanical movement |
| capacitor-charge-1.wav | 1.549 | Visible charge cue |
| joint-click-1.wav | 0.172 | Mechanical joint movement |
| relay-clunk-1.wav | 0.234 | Robot relay transition |
| short-circuit-zap-1.wav | 0.590 | Damaged robot feedback |
| robot-boot-up-1.wav | 1.328 | Robot activation |

Native log SHA-256 `ed4d74ed07a071510bd87b5c2d58438621ad6f87f0895b55c87a226f51dfce86`. No music, raw assets, licensing change, or owner branch edit. Use existing game's audio presentation slots only after actual auditory balance and bounded concurrent voices are verified.

## MGW recorded footsteps (02:33 Pacific)

[MGW Sound Design — Footsteps Mini Sound Pack](https://mgw-sound-design.itch.io/footsteps-mini-sound-pack): normal creator $0 acquisition of 8,674,097-byte ZIP (SHA-256 `06cd65263cfc2ff3d7a1b5e8c3dad44108e56668b2c4cc5d26d0c6db86b5014c`) and separate original 83,340-byte license PDF (SHA-256 `76cbf647daa94ca0ea2cfdc9dbdea14d262b7da630bf31c38d08eb95458b9d2d`). License permits personal/commercial game incorporation, edits and royalty-free project use; no standalone redistribution or sublicensing. Author says recorded effects, no generative AI. Source archive CRC, full FFmpeg, and Godot 4.6 native decode **90/90**; actual 70 16-bit/44.1 kHz and 20 24-bit/96 kHz, all stereo even files named Mono. No playback or subjective quality claim.

Five original variants each: `DirtRoad_Mono_01..05.wav` (dry dirt approximation, not authenticated caliche), `PavementTiles_Mono_01..05.wav` (pavement, not authenticated concrete), `LowMetal_Mono_01..05.wav`, `MetalSteps_01..05.wav`, `Flats_Metal_Grate_001..005.wav`. Footstep durations ~0.5–0.69 s. Evaluate actual texture/surface mapping and convert to mono/48 kHz only on private project-use derivative after auditory verification. No binaries, no production integration or music.
Native log SHA-256 `55e5038d307f4ae8f920eb3ae362fd51e2ab60dd24ec6015bb5e0728312e75ad`.

## Existing locomotive quest sound — private verified source pilot

[Cozy Robots SFX](https://hiimspaceyyy.itch.io/cozy-robots-sfx) original generic steam-vent-1.wav, 182,562 bytes SHA `f5b1f8beeff724b7a78adff2639aadcf1c7d55affe468e7574ccb7af0d79d868`, 1.26748 sec, original mono 24-bit/48k. Not a recording of Locomotive No. 6. Creator's required credit: **Cozy Robots SFX by Spaceyyy**.

In an isolated R011 source copy, installed only the licensed cue into existing res://archive/sfx/locomotive.no6.steam_hiss.wav. Godot default importer sets compression mode 2, so for exact PCM parity pilot explicitly set compress/mode=0 in disposable WAV import settings. Native decoder matches exact source-derived PCM16; actual AudioHooks uses the imported resource rather than a generated fallback. Actual normal Ticket offer→accept→tag→report→share advances once, existing flat cue plays once with unchanged gain, +30 caps/+80 XP only once, aftermath/rejected repeat cannot replay or duplicate history. Test drains natural cue to release: **23/23**, no runtime errors. Native log SHA `427163d7fb7c6fd2e6716f3fe65f38b01af789eab85a13a3906c84884de7e5a0`. Dummy audio device: no listening or audible mix-quality claim. Original existing flat behavior retained despite manifest spatial intent. No game code, slot, asset binary, public redistribution or owning branch changes.
