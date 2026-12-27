# East corridor grounded save boundary witness (review only)

Owner exact commit: `6ea819b7fe0e7c0cfcb3e39a3355df9a354267c0`. No production source modified. Native Godot 4.6.stable.official.89cea1439; clean git archive plus one test-only file, cold import using disposable XDG directories. Native witness exit 0 proves the current defect, not that it is corrected.

Command: `godot --headless --path src --script res://tests/east_boundary_save_probe.gd` after copying the neighboring fixture into an isolated checkout's src/tests. The test uses only a disposable save slot, actual Terrain3D ray support, native east wall collision and normal FPS controller walking across the boundary.

```
Godot Engine v4.6.stable.official.89cea1439 - https://godotengine.org

EAST_BOUNDARY_NATIVE wall_x=2539.5 supported_z=-3500.0
EAST_BOUNDARY_INSIDE pose=[2490.0, -0.06313437223434, -3500.0, 0.0, 0.0] save=true
EAST_BOUNDARY_OUTSIDE pose=[2510.01391601562, -0.0008440168458, -3500.0, 0.0, 0.0] floor=true decode=false x_only_control=true save=false prior_bytes_intact=true
EAST_BOUNDARY_SAVE_GAP_CONFIRMED legal grounded walk crosses x2500, actual checkout rejects F5-equivalent save atomically until returning inside
```

Native log SHA256: `f095376a81e1cbfb2a7f8fc11f61e857f75f948d2deca91fb22419210e61389c`. Probe SHA256 `df6f00eac571c8d466b4b900a9e29c25dd21f83e6c146da557cb244f513e0daf`.

## Recommendation
Corridor physical wall at x2540 (inner face 2539.5), while `src/core/save_manager.gd:77` rejects |x|>2500 and `src/vehicles/vehicle_bay.gd:122` applies a parallel bound. Establish one intentional coordinate domain for the map, collision and persistence (including vehicle), rather than silently widening either bound. Keep existing saves compatible and preserve atomic refusal until corrected. No change to physics or map extents proposed unilaterally. Then run the same physical witness expecting successful save/load across every legally grounded point. Vehicle edge test remains separate; not reproduced in this receipt.