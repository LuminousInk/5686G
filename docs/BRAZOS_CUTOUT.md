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
| East approach (119, 35) | The mast rises just beyond the bluff | Cross north to (119, 18), then angle toward the east end of the windbreak. Keep the driveway open. |
| Last Tow (122.5, −54) | The abandoned patrol car noses out toward the road | Slip past the spare on the driver’s side, take the tools from the desk, then follow the tow log to the mast. |
| Cutout (99, −94) | A 17 m mast above an angled windbreak | Come around its east end and pass behind the mast, or approach from the west via the severed leads. Both ends stay open. |
| Dispatch set (96, −92) | The screen hides the board from the yard | Salvage one circuitry. The crew message points west. Glare reduces its contrast. |
| Leads (86, −96) | Follow the open west shoulder | Recover one metal scrap and round the screen at (86, −90), then turn southeast outside the rock wall. There is no direct west exit. |
| Rail end (88, 20) | Stay west of the first sleeper at x 90 | Walk south to (88, 35), then east to the buggy. |

## Last Tow

The impound crew walked off the job. An abandoned courier bike still faces the
release desk. Seven notices hang behind it, and the patrol car blocks the easy
view of the tool case. The loose spare on the near side is the first reward.
The desk is reachable through the gap behind the car or from the open road
side. Coming back from the mast, the notices mark the far end of the stop.

| Instance suffix after `boneyard_tow_` | Role | Keep clear |
| --- | --- | --- |
| `unit` | Angled patrol car makes the stop visible from the south | West shoulder and the lane behind the trunk |
| `spare` | One rubber | Approach from (118.7, −53) |
| `notices`, `courier` | Unclaimed bike and the paper trail | Gap between the bike and the car |
| `desk`, `tools` | Tow log points up the spur. One metal scrap | Reach from (124.5, −58). Keep the case on the visible desk top. |

On the eastern dirt shoulder, turn the buggy back before reaching the rock
shelf. In a local low-speed test, heading north from (117, −16) and starting
a right U-turn at z −21 kept all 160 hull points. Waiting until z −34 led to
contact with the existing escarpment at (127, −40). The regular buggy route
remains on the service lane at z 35.

The loose tire and the case supply one rubber and one metal scrap. The cut
leads at the spur supply the second metal scrap needed for a buggy repair.
Players can skip the stop entirely. There is no new quest, vehicle or vendor.
Retain the current individual fallback slots until an exact replacement passes
review. A pack-level visual swap could replace unrelated instances elsewhere.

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
to record every sixth physics tick. Set BRAZOS_BLUFF=1 to walk the original
approach at x 106 and compare it with the default crossing at x 119.
Set BRAZOS_TOW=1 to include Last Tow on the east walk. This checks the
corners of all six envelopes against the road margin and their supports,
uses both new salvage prompts and verifies all four loot deltas after restore.

```sh
godot --headless --fixed-fps 60 --path src -s res://tests/brazos_cutout.gd
```

The buggy enters the east lane at (51, 35), brakes at x 93 and stops at x 127.
The driver dismounts, walks to the spur, takes both parts through the normal
interaction prompt and returns to the rail throat at (107, 20).
The direct southbound walk stalled against the raised track at (106.02, 22.47).
Turn west to (88, 20), round the rail end and walk along the service lane
to the original dismount point. The test aims at the parked buggy, re-enters
through the normal interaction, exits and restores the save snapshot.
The old turn at (106, 18) brushed the bluff for 15 movement ticks.
Moving the turn south by two metres cleared the wall. On the westbound leg,
the nearest sampled rock face was 1.79 m north of the player centre.
Downward probes at 0.1 m intervals first hit the raised track at least 2.9 m
south of the centre. Turning another metre south reduced that to 1.9 m.
The regression fails on steep contacts during the westward turn.
The east approach took 4,899 movement ticks (81.65 s) and the bluff took
5,100 (85 s) at 60 Hz. The final leg from the throat took 16.25 s on both.
Last Tow took 5,062 walking ticks (84.37 s), including the original Cutout.
The detour added 2.72 s of motion. Reading and searching add time in play.

The bluff blocked the original route's view of the mast crown for 6.7 seconds.
On the east approach, all 299 rays from eye height to the upper mast were
clear through z −90. The crew message first had a clear line within its 55 m
display range after 17.9 seconds, compared with 22.3 seconds on the original
walk. Samples were taken every six movement ticks. These checks measure
obstruction only. Glare and the player's viewing direction still matter.

At the spur the live terrain tile is 0.27 m below the sector grade. Check the
four corners against Terrain3D when moving any of these placements.

The first camera at (110, 1.7, 22) sees only the crown above the rock. A closer
view at (111, 1.7, −81) reveals the screen, with low text contrast looking into
the light. The third view looks down from (100, 190, 30). These diagnostic
Forward+ views peaked at 517 draws and 1,540,182 primitives on llvmpipe.
Both I-35 turns passed at the tested speed. A separate stationary dismount
check recorded hull loss before walking. The route test checks interaction
and persistence only. Keep dismount safety, contrast, AI passage and target
hardware performance open before extending the cluster.

## Initial Cutout verification record

- `godot --headless --path src --import` and `python tools/validate.py` passed.
- The first walk found the terrain offset and a blocked return at the rock wall.
  The standalone test above passed after rerouting and checking the live tile.
- The first `bash tools/verify.sh` rejected stale evidence. `bash tools/render_qa.sh`
  regenerated all 12 gameplay views. Peak draws 806, peak primitives 1,350,966,
  modeled working set including reserve 2,340,331,499 bytes. The separate
  corridor-wide capture is a distinct gate.
- `bash tools/verify.sh` then passed 171/171 with strict references and save.
