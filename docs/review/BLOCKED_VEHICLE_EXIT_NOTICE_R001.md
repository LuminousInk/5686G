# Blocked vehicle exit feedback — isolated review

Base: [gameplay reconciliation R011](https://github.com/LuminousInk/5686G/blob/75a9edb8417260114190c840446b3070447549b6/docs/review/GAMEPLAY_RECONCILIATION_R011.patch). Optional follow-on, not a replacement for R011 and not merged.

Two temporary test-only obstructions independently intercepted the existing left/right egress rays of the actual parked buggy. Native keyboard E safely denied exit but left an unrelated previous notice visible. Removing one obstruction restored existing terrain support and ordinary exit. The proposed single feedback line changes no collision, speed, controls or player/vehicle state.

```diff
--- a/src/vehicles/wasteland_vehicle.gd
+++ b/src/vehicles/wasteland_vehicle.gd
@@ -126,6 +126,7 @@
 			if get_world_3d().direct_space_state.intersect_shape(query,1).is_empty():
 				leave(hit.position+Vector3.UP*.03)
 				return true
+	game.notify("No room to get out")
 	return false
 
 
```

Actual Godot 4.6.0 isolated A/B: before 8/9, after 9/9. Both safely preserve seat, pose, collision, hull and health; normal supported exit succeeds. New check verifies visible feedback; held-key echo does not repeat the message. Schema, UV checks, headless import, full native 174/174 and strict RPG/save validation passed. One ObjectDB cleanup warning after full native result; no SCRIPT ERROR or ERROR line. Render/device not tested. Temporary obstacles are not production assets.

No owner source or branches changed. Keep existing clearance gate.
