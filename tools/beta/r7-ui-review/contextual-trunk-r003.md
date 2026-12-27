# Contextual vehicle trunk access for touch players

Private cumulative R7 source-only review. Prior Save/Load and Atlas proposals remain prerequisites for exact base. Existing T-key route and distance guard preserved, no new inventory or transfer mechanics. Not merged into owner branch.

Actual Godot 4.6 focused native result: 29/0, exit0, log SHA256 `3e4537d1be1097251938218028b6144e13446c0939ba184c028723ca880c92c0`. Actual native 844×390 window, 1558×720 logical. Far and driving contexts exclude Trunk; near alive on foot adds one existing empty menu cell with all seven original IDs/rectangles unchanged. Real car collider ray shows mobile hint, desktop T hint unchanged. Real Menu→existing Escape+T opens Trunk; Store/Take one wood restores exact inventory; Close/Use/Resume/Exit unchanged.

New combined private actual full native terminal **168/0**, clean runtime, exit0, explicit Forward+ with normal 300s ceiling. Log SHA256 `05d00ce0ef145194c5d71a5c77ea854cc98001d36e0d222e0c58c65c02226000`. Timing-only diagnostics in tests; W6 completed 36.23s after W5, Garden 8.36s. Test logic/count and runtime logger unchanged. This supersedes prior combined private partial timeout. No physical Android or graphical claim.

Candidate exact private runtime source SHA256: touch_controls.gd `69803b5f03f2dba924d9fd88ad39e61efb5064cc053ab374e6aa1adba0afc093`, session.gd `d320453288b4ace26f212e0d7831724b3e91e70217a3e544d5fc133784168fb5`. Apply from exact Godot source root only and review differences against active owner branch separately.

```diff
--- a/gameplay/touch_controls.gd
+++ b/gameplay/touch_controls.gd
@@ -149,6 +149,10 @@
 	for i in range(entries.size()):
 		add_button(str(entries[i][0]),str(entries[i][1]),Rect2(8.0+(i%cols)*(bw+6.0),s.y-8.0-(rows-int(i/cols))*48.0,bw,44.0))
 
+# Match the existing on-foot KEY_T entry condition; no new trunk mechanics.
+func trunk_available() -> bool:
+	return game.hp>0 and not game.car.driving and game.player.position.distance_to(game.car.position)<4
+
 func layout() -> void:
 	if not is_instance_valid(overlay):
 		_static_layout_mode = ""
@@ -179,7 +183,10 @@
 	elif mode == "pause":
 		var save_caption := "Save (exit first)" if game.car.driving else "Save"
 		var load_caption := "Load (exit first)" if game.car.driving else "Load"
-		panel_buttons([["resume","Resume"],["save",save_caption],["load",load_caption],["openatlas","Atlas"],["build","Build"],["heal","Heal"],["overview","Yard"]])
+		var entries := [["resume","Resume"],["save",save_caption],["load",load_caption],["openatlas","Atlas"],["build","Build"],["heal","Heal"],["overview","Yard"]]
+		if trunk_available():
+			entries.append(["trunk","Trunk"])
+		panel_buttons(entries)
 	elif mode == "pad":
 		var entries := [["prev","Prev tab"],["next","Next tab"],["close","Close"]]
 		if game.pad.tab in [1,2]:
@@ -346,6 +353,10 @@
 		"hood": hood_held = true
 		"nextpiece": key(KEY_1+posmod(game.yard.selected+1,6))
 		"pause","resume","close": key(KEY_ESCAPE)
+		"trunk":
+			if mode=="pause" and trunk_available():
+				key(KEY_ESCAPE)
+				key(KEY_T)
 		"save","load","openatlas":
 			if id=="load" and game.hp<=0:
 				retry_dead()
--- a/gameplay/session.gd
+++ b/gameplay/session.gd
@@ -214,6 +214,9 @@
 	if body and body.has_meta("pickup"):
 		return "Collect "+pad.items[body.get_meta("pickup")].name
 	if body == car:
+		var touch = get_node_or_null("TouchControls")
+		if is_instance_valid(touch) and touch.enabled:
+			return "Drive   ·   Menu > Trunk" if touch.trunk_available() else "Move closer"
 		return "Drive     T   Trunk"
 	if body == car.bay.terminal:
 		return "Vehicle Bay"
```
