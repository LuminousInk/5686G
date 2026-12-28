# Stopping an equipped stride

The [terminal drill](fall.md#playable-session-rehearsal) can play a short, measured stop before a fall. The active NPC cancels orders and firing on the terminal session callback. A living target finishes the approach and plays one queued response. The first response cancels its pending burst. The actors on the other lanes retain their orders.

## Prepare one gait

Start with the verified [stride](stride.md#prepare-a-movement-track) and the exact fitted stance, decoded motion, clothing and display used for that stride. Supply the same environment as the movement check. Use a new private output directory outside the project. A graphics context is required.

```sh
python tools/characters/mutant_motion/brake.py \
  --roles "$MUTANT_LAB_ROLES" --calibration "$MUTANT_LAB_CALIBRATION" \
  --hold "$hold" --motion "$decoded_donor" --gait "$gait" --track "$track" \
  --style "$stop_style" --style-pin "$stop_style_sha" \
  --detail "$detail" --detail-pin "$detail_sha" --output "$out"
```

For a [staggered approach](stride.md#advance-in-a-firing-stance) add `--braced` to this command and use the same staggered gait recipe. Both the entry pose and the resting hold use the actual offset hip and ankle anchors. Each stop keeps its initial knee adjustment while the boot clears the ground and eases back to the exact closed hold. Never pair a neutral stop bank with this gait.

The [solver](../../tools/characters/mutant_motion/brake_plan.py) rebuilds the original gait first. Its take hash and every distance must match the submitted track. For each exit it fixes the support foot in world space, lifts a grounded swing foot before moving it, checks hip reach and brings both hands and soles back to the equipped stance. These are authored exits from an adapted motion. No extra donor clip is required.

Each control below belongs in the external style object. Use metres and 120 Hz pose ticks except where stated. Each digest is the lowercase SHA-256 of the exact file bytes.

| Field | Values in order |
| --- | --- |
| `format` | `mutant-lab-brake-1` |
| `gait`, `track` | Original gait settings digest and stride index digest |
| `interval` | Even spacing from 2 to 30 ticks |
| `duration` | Base physics ticks, extra ticks per stride of foot separation and extra ticks per metre of hip offset |
| `lag`, `clearance` | Velocity decay in pose ticks and target swing height |
| `lift` | Fractions of duration reserved for lifting and lowering |
| `delay` | Grounded delay fraction, low shoe threshold, delay release height range and momentum height range |
| `stride` | Ramp fraction, distance scale, speed scale in metres per tick and minimum fraction of current height |
| `pulse` | Momentum fade start fraction and fade duration fraction |
| `reach` | Extension margin, hip lowering gain and smoothing width in pose ticks |

Inspect `report.json` for source-weighted error, display bake error, deformation, contact flags and support by exit. The pose comparison covers the complete packed data. Feet and contact checks omit interpolation between unrelated exits. Review the same-region rigid flags separately. The planner checks the source body. Independently sweep each dressed surface, wrist, prop and boot through the playable poses before accepting the index. Compare against the approved **hold**. The first packed key is already moving.

## Mount both sets

Use `mutant-lab-braced-falls-1` for an indoor drill whose actors all carry complete rotating assemblies. This version requires both stop sets, the per-actor release reports and bounds for the dressed fall. Each row must resolve to the same equipped hold as its approach. Keep the legacy and outdoor plan formats on their own loaders.

Add a `stops` object to the private `mutant-lab-falls-1` index. It has exactly two references named `patrol` and `rush`. Each contains an external absolute `path` to the corresponding `stops.json` and its `sha256`. Recompute the outer digest. The lab rejects an incomplete pair.

Each `mutant-lab-stops-1` index binds the action, stride digest, stance digest and a take reference. In each row, `entry` is the original stride key, `frame` is the first packed take key, `support` names the planted side and `forward` contains distances from the original starting station. Both endpoints are included. Each row is independent. Never play across its last key or treat the root distance as cumulative increments.

At 60 Hz the actor continues to the next available exit and follows that row in steps of two keys. The original gait tail takes priority when it can finish at least as quickly. The lane reservation includes the original rear limit while a stop can rock back. A blocked branch pauses locally. The range assumes stationary level ground and a supported prop landing.

```sh
godot --headless --path src -s res://tests/mutant_lab/brake_witness.gd -- \
  "$PRIVATE_SET" "$SET_SHA256"
```

The witness checks every physics tick of each route for each wearer, including both endpoints. It checks entry and return, grip error, marker travel, time to hold and the first falling sample. It also probes a moving pointer hit, cadence, pause, an obstruction behind the advancing actor, survivor orders, a queued nonterminal hit and a lost animation player. Run the [terminal session and join witnesses](fall.md#playable-session-rehearsal) too. None of these checks certifies a new art source, a device frame rate or arbitrary terrain.
