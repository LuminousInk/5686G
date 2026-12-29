# Encounter sound

The solo and group scenes can play original synthesized effects. Sound is off by default. It needs no extra files, service or imported recording. The lab plays no music. Launch from a Godot 4.6 source checkout with the [usual private inputs](README.md#run-from-a-source-checkout) and a [verified encounter](clash.md#pair-the-inputs).

```sh
lab=res://tests/mutant_lab
MUTANT_LAB_SOUND=procedural godot --path src "$lab/clash_range.tscn" -- "$encounter" "$encounter_sha"
MUTANT_LAB_SOUND=procedural godot --path src "$lab/terminal_range.tscn" -- "$encounter" "$encounter_sha"
```

Use `MUTANT_LAB_PROFILE=mobile` independently for [garment memory](wardrobe.md#optional-mobile-texture-profile) and [distant idles](guard.md#distant-idle-poses). The audio bank is the same at either quality. The NPCs retain all visual warnings with sound disabled. Omit the sound variable to return to silent operation.

## What to listen for

1. Rush with one shooter. The boot contacts come from the posed ankles. The warning comes from the weapon. Move the camera to check the direction. The first report and flash should coincide.
2. Pause during the warning, wait and resume. Counter before discharge. The warning should stop and the round should stay in the magazine. On the group range select the lineup and request another burst when ready.
3. Let a shooter expend two full bursts. The dial's catches sound at steps 37 and 61 of the 100-step reload, with the final settle at 66. Interrupt before the first catch. The sound stops. A new reload starts its own clock. Only the existing weapon code can grant rounds.
4. In the solo encounter, try both dodging and taking a swing. Compare a hit on metal to a soft contact. On defeat the grip releases, the weapon hits the ground, then the wearer lands. Compare the positions of these three sounds with the visible events.

## Ownership and timing

[Encounter audio](../../src/tests/mutant_lab/encounter_audio.gd) subscribes to the lab's existing signals. It reads the current camera for priority and the source's state for cancellation. It never infers a shot from the animation, consumes inventory, creates a hit or changes the AI clock. The session already applied damage when `shot` arrives. Use only one playback path per event when integrating with another NPC audio owner.

| Signal or cue | Playback |
| --- | --- |
| `footfall` | Spatial boot contact using `footstep.caliche` settings |
| `windup` | Pattern-specific rising sound using `combat.turret_spinup` settings, stopped on state exit |
| `combat.gunshot` | One requested report per spent round at the firing point. Stream, charge, pulse, double and salvo have separate waves. |
| `shot` | Player contact or a recognized surface at the ray endpoint. No second report. |
| `combat.reload` | Follows the equipment until the sound ends or reload stops |
| `contacted` | A spatial impact and a short `combat.hit_confirm` for accepted counters |
| `sweep_warn`, `sweep_hit`, `sweep_miss` | A draw, then a strike or displaced air |
| `release`, `equipment_floor`, `body_floor` | Independent spatial one-shots at the three measured contacts |

The [bank](../../src/tests/mutant_lab/armor_sounds.gd) uses the project's `FeelSounds.strike` synthesis and local oscillators and filtered noise. It copies selected percussion recipes before retiming. Decoded mono 16-bit samples use 22,050 Hz. The optional bank is built once per scene, restricted to the required firing patterns. It has no recording or global cache dependencies.

The [mixer](../../src/tests/mutant_lab/range_mixer.gd) reads the five relevant rows in `content/audio/sfx_manifest.json` for presentation settings only. It never resolves a path or changes asset status. Invalid settings disable this layer with a warning. Bus choice falls back from the named bus to SFX and then Master. Positive global boost is capped at unity. The lab creates no project buses.

- The pool has eight spatial channels and two dedicated feedback channels. A request batch holds up to 48 events. Higher priority wins, then nearer distance, then actor order. The current report limit is four. If six shots land together all six rays still resolve.
- Duplicate requests and cooldowns are per slot and actor, except for the shared feedback channels. A new warning cannot displace a playing warning at the slot limit. Pitch variation for one-shots is deterministic. Warnings and reloads play at native speed.
- `performed` records accepted playback requests. `cut` records early stops and voice replacement. Neither signal proves audibility. Pause holds the stream positions. Reset clears the batch, cooldowns and live voices. Exiting disconnects the listeners.

## Native checks

```sh
godot --headless --fixed-fps 60 --path src -s "$lab/range_mixer_controls.gd"
MUTANT_LAB_SOUND=procedural godot --headless --fixed-fps 60 --path src \
  -s "$lab/encounter_audio_witness.gd" -- "$encounter" "$encounter_sha"
MUTANT_LAB_SOUND=procedural godot --headless --fixed-fps 60 --path src \
  -s "$lab/clash_audio_witness.gd" -- "$encounter" "$encounter_sha"
MUTANT_LAB_SOUND=procedural godot --disable-render-loop --fixed-fps 60 --audio-driver Dummy \
  --path src -s "$lab/encounter_audio_witness.gd" -- "$encounter" "$encounter_sha"
```

The first test requires no art. It checks repeated PCM, budgets, invalid settings, priority, pitch, cooldowns, pause and release. The second uses a six-row guarded encounter. It checks the actual emitter and round events, two reload paths, a cancelled warning, grouped playback limits and exit while paused. The solo test pairs counter sounds with surface contacts, checks the three separate release and landing marks, and compares taking a hit with evading it. Run both encounter tests for each roster. The last command repeats the group check with the graphics driver loaded.

Fast tests explicitly check that the audio thread releases the streams. A headless pass does not measure the sound output. For a listening check record privately in Godot Movie Maker, inspect the waveform against the 60 Hz events and check the mix on the intended device.
