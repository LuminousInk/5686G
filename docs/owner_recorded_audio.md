# Owner recorded sound recovery

This optional source bridge gives the already-existing SoundBank calls access to installed, verified, nonmusic recordings. It does not create a new soundtrack, alter the footfall/land cadence, add duplicate emitters, or replace existing audio.

The owner installation can provide a local `owner_preview/audio/recorded-library.pck` and `owner_preview/audio/recorded-library.json` alongside the project. The installer supplies a trusted manifest with the pack SHA-256 and per-cue paths/credit. It is not committed here; the digest must match the installed pack before the package is mounted without replacing project resources. Native owner-preview or editor installations auto-activate if both files are present and valid. Optionally set `LONESTAR_PRIVATE_RECORDED_AUDIO=0` to disable it, or pin the expected digest with `LONESTAR_PRIVATE_RECORDED_AUDIO_SHA256`. Missing or invalid files remain harmless. Public exports do not mount this owner-only resource pack.

The source bridge only allows existing recorded footwear, landing, wind, night ambience, pickups, cap and hammer feedback, paper and small interface cue slots. It excludes dialogue, combat, music and Afterstorm service. Original library recordings always win when present; if no original or recovered valid recording is installed, the existing behavior is unchanged.

Run the focused owner witness on a Godot 4.6.3 editor installation with the matching private source package:

```
godot --headless --path src --script res://tests/owner_recorded_audio_checks.gd
```

The witness checks actual load/selection, variant rotation, player stream assignment, original-file precedence and wind/night looping. It is an owner recording witness rather than a whole-world visual or hardware-audio test. Without the private pack it appropriately reports a hold rather than inventing recordings.
