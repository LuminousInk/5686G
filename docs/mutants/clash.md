# Close quarters

This scene runs one opponent from the [equipped lineup](equipment.md) in a disposable session. It uses the existing FPS controller, session damage and hurt verbs, a single physics clock and one set of clips and equipment for the entire bout. The group [terminal range](fall.md#playable-session-rehearsal) is a separate entry point.

Set `MUTANT_LAB_SOUND=procedural` to hear the [spatial effects](audio.md) during either rehearsal. The default is silent.

## Play

Use a Godot 4.6 source checkout with the [private loader environment](README.md#run-from-a-source-checkout) and the owner's approved encounter index and digest. Keep all source and generated files outside the project. No source assets are included.

```sh
godot --headless --path src --import
godot --path src res://tests/mutant_lab/clash_range.tscn -- "$encounter" "$encounter_sha"
```

For the [mobile profile](wardrobe.md#optional-mobile-texture-profile) prefix the launch command with `MUTANT_LAB_PROFILE=mobile`. Every row keeps the same high-detail actor.

| Action | Keyboard or pointer |
| --- | --- |
| Choose one opponent before the start or after a finished round | Left and right arrows or selector chevrons |
| Start the approach | W for walk, Space for rush or the labelled control |
| Avoid the swing | Hold D or Dodge during the warning. A returns to the contact line |
| Avoid gunfire after the automatic retreat | A or D, or hold the corresponding direction during the gun warning |
| Apply one test hit | Tap the visible mutant or click with the left mouse button. A double tap or secondary click requests the heavier reaction at the same damage |
| Inspect the action | Tab for the wide view, H to hide controls. A tap while hidden restores the controls |
| Pause or resume | P, or Space or the pause button during a bout |
| Reset | R or Reset. Space after a finished bout tries again |

The warning bar counts up to the contact or discharge tick. After retreat the gun turns, commits to its aim, fires a burst and recovers. It repeats while both participants are alive and recharges when empty. It spends one round for each discharge, including a miss. Tap the actor during the windup to interrupt. Taps use the same session damage and cadence as the [terminal drill](fall.md#playable-session-rehearsal). The capsule, surface and cover checks still apply. Other actors are excluded from counter-hits. Defeat removes only the selected target. Resetting the bout discards its rewards. The scene never equips a player weapon, loads a save or writes progress.

## Pair the inputs

Prepare the [short stops](stops.md), [landing set](fall.md) with both stops and surface tags, and [equipped close attack](sweep.md) from the same pinned arsenal, stance and wardrobe. The native loader verifies these references. The encounter file is an external JSON object with three required fields and one optional field.

| Field | Value |
| --- | --- |
| `format` | `mutant-lab-encounter-1` |
| `landing` | A `path` and `sha256` reference to the landing index |
| `sweeps` | A `path` and `sha256` reference to the sweep index |
| `guard` (optional) | The approved [equipped idle](guard.md#use-in-the-encounter) with `take` and `report` references |

Use absolute external paths and approved lowercase SHA-256 digests. Confirm the finished index digest privately before launch. A digest ties the files together. It does not establish clearance for another loadout or another world.

### Space and timing

The player begins beside the active approach. Close movement is limited to the verified side of the strike. When the attacker recovers the controller walks back along its original axis. Both directions then open up for the gunfight. Repositioning the player directly is reserved for opponent selection and reset.

Use a static level floor and the original 60 Hz clock. The lane query excludes the player only while the controller stays inside the side strip. Other obstacles are still checked. Before approving a new pair, inspect the full dressed body, stance, hands, wrist supports, moving assemblies, dropped item, every walk and rush exit, response and landing in the strip. Check the swing against the actual weapon surface at the selected depth. Verify that both the swing and its interruption remain inside the reserved volume. Recheck adjacent actors and floor coverage while turning. This is a bounded encounter test. General navigation and arbitrary approaches require separate checks.

## Native witness

```sh
godot --headless --fixed-fps 60 --path src \
  -s res://tests/mutant_lab/clash_witness.gd -- "$encounter" "$encounter_sha"
```

The witness advances collision state on every physics frame. It covers both routes with and without evasion for each opponent, then an uninterrupted reload, four interruption points, pause, blocked travel and a missing motion. It checks shot origins, one health change per accepted contact, session rewards, travel limits and reacquisition after withdrawal. Use the graphical scene for camera framing and touch checks. Fixed-step captures cannot establish hardware performance.
