# Brazos Boneyard · Night Cutout

The night crew pulled its dispatch set during a blackout. A rust-red power mast
marks the dead spur. The generator is still there. The radio is down to its board,
and the cut leads trace the crew's retreat toward the yard.

## Route key

Coordinates below are simulation metres (east, south). Add (960, −7360) for
atlas coordinates. Northing increases toward Waco. The new work stays in cell 14.

| Leg | Read from the ground | Decision or payoff |
| --- | --- | --- |
| Roundhouse (0, 0) | Existing start, Randy and workshop | Prepare here. Leave the vehicle on the established service route. |
| East throat (106, 18) | The road at z 35 and double track at z 26 converge toward I-35 | The driveway stays open. On foot, turn north on the yard side of the tracks. |
| Cutout (99, −94) | A 17 m mast above an angled windbreak | Come around its east end and pass behind the mast, or approach from the west via the severed leads. Both ends stay open. |
| Dispatch set (96, −92) | The screen hides the board from the yard | Salvage one circuitry. The crew message points west. Glare reduces its contrast. |
| Leads (86, −96) | Follow the open west shoulder | Recover one metal scrap and round the screen at (86, −90), then turn southeast outside the rock wall. There is no direct west exit. |
| Rail end (88, 18) | Stay west of the first sleeper at x 90 | Walk south to (88, 35), then east to the buggy. |

## Expansion survey

Keep three anchors in the first survey area. The yard handles repairs, the
Cutout offers salvage, and existing Belton Bait (190, 163) marks the highway
return. The market counters alone do not establish a working trader. The Rangers'
route ends at 7200 north. Outriders begin at 7700. Keep the intervening gap quiet.

Twelve small beats to evaluate across adjacent cells, in travel order

- Yard and spur — existing supply locker, workshop, vehicle bay, new crew message,
  stripped radio and cut leads. Count both salvage points as one discovery when
  timing the loop.
- Southern shoulder — survey a Ranger pull-off, bait delivery slip and a washout
  bypass. Check the current market apron first.
- Northern shoulder — survey a rail inspection walk, an outrider lookout and the
  existing Temple Mail Relay at (26, −576). Preserve open prairie between signals.

Only the Cutout is new. Hold the outer survey until both driving directions,
foot access, encounter coverage and budgets pass review. Then follow the
rail and I-35 separately toward the crossing at 9300 north. Keep Waco freight
off the bridge deck. No new spawn, faction, save key format or road geometry.

## Review contract

Use the sector instance ID as the placement ID. Preserve the existing box,
ground pivot and unit scale through replacement. The archive slot path in sector
JSON is a schema requirement and does not indicate an installed model. Keep
source matching and rights records private. Request separate review for a crew
actor with a work point, a conversation point and an unobstructed return route
before adding a staffed shift. Keep the existing salvage verb and sector deltas.

## Native route check

Run with Godot 4.6 after importing. Set BRAZOS_TRACE to a writable CSV path
to record every sixth physics tick.

```sh
godot --headless --fixed-fps 60 --path src -s res://tests/brazos_cutout.gd
```

The buggy enters the east lane at (51, 35), brakes at x 93 and stops at x 127.
The driver dismounts, walks to the spur, takes both parts through the normal
interaction prompt and reaches (106, 18) after 4,117 movement ticks.
The direct southbound walk stalled against the raised track at (106.02, 22.47).
Turn west to (88, 18), round the rail end and walk along the service lane
to the original dismount point. The test aims at the parked buggy, re-enters
through the normal interaction, exits and restores the save snapshot.
The complete walk took 5,112 movement ticks (85.2 seconds at 60 Hz).
The last 16.6 seconds close the gap between the throat and vehicle entry.

At the spur the live terrain tile is 0.27 m below the sector grade. Check the
four corners against Terrain3D when moving any of these placements.

The first camera at (110, 1.7, 22) sees only the crown above the rock. A closer
view at (111, 1.7, −81) reveals the screen, with low text contrast looking into
the light. The third view looks down from (100, 190, 30). These diagnostic
Forward+ views peaked at 517 draws and 1,540,182 primitives on llvmpipe.
Confirm contrast, AI passage, turning off the access road and target hardware
performance before extending the cluster.

## Verification record

- `godot --headless --path src --import` and `python tools/validate.py` passed.
- The first walk found the terrain offset and a blocked return at the rock wall.
  The standalone test above passed after rerouting and checking the live tile.
- The first `bash tools/verify.sh` rejected stale evidence. `bash tools/render_qa.sh`
  regenerated all 12 gameplay views. Peak draws 806, peak primitives 1,350,966,
  modeled working set including reserve 2,340,331,499 bytes. The separate
  corridor-wide capture is a distinct gate.
- `bash tools/verify.sh` then passed 171/171 with strict references and save.
