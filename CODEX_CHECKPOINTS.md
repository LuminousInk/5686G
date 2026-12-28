# North corridor

Branch `codex/brazos-dallas-north` from `3660599a65dc09183296fa09883c452b69aa5ff5`.
The Roundhouse remains the start. The crossing, Temple grade, actors,
vehicle systems and save code are unchanged.

## Four stops north of the bridge

The five objects from the old optional Waco export now stream as regular
sector records. At 9515.43 m the coach backs two counters, freight moves
past the dolly and the repair cart faces a stripped pickup. Waco has 32
placements. Fort Hood has six at a field-radio bench. Cotton Belt and
Hillsboro each have five, at the picnic shelter and repair island. All
six resource pickups use existing inventory and sector-delta verbs.

Rebuild the art-enabled export using `tools/waco_exchange/README.md`.
The source tree alone shows collision fallbacks. Keep original models,
installed exports, saves, screenshots and converted files out of Git.

* `python tools/validate.py` passed. The public 19-file rebuild passed
  both source and normalized checksums. The resolver checked every model
  in Godot 4.6 before installation.
* `north_route.gd` passed bare and installed with 48 records and six
  persistent pickups. Initial 47-count assertion corrected. One cold
  stream outlasted the 1800-tick wait. The test now records readiness
  and waits up to 6400 ticks without bypassing the stream.
* `check.gd` passed the wheel and support probes, counters and northbound
  buggy. `highway.gd` drove 2.401 km continuously with all four sites
  loaded. The early hull assertion stopped on four points of damage.
  The instrumented run caught a ghoul at 3.17 m with zero contacts on
  that tick. Only a matching encounter cooldown accounts for that loss.
* `SKIP_WORLD_CAPTURE=1 bash tools/render_qa.sh` passed all 12 clean
  gameplay frames. Eleven separate installed Forward+ views peaked at
  927 calls and 1,635,440 submitted primitives on llvmpipe. No target
  hardware claim. The clean renderer report is separate.
* `ISOLATE_VIEWS=1 bash tools/render_qa.sh world` exited 1 at
  `Unsettled sector highway_hero`. Request renderer-owner review of
  advancing the publication frame while settling. No shared capture,
  streaming or renderer change in this branch.

Next review first-person staging and roadside visibility on the installed build.

`bash tools/verify.sh` passed 357/357 and the saved RPG data check.
The first run missed the Tyrant sidestep check (356/357), and a second
run lost its worker. The complete rerun passed on the same source.
A navigation edge-merge warning remains. No AI or navigation code edits.
