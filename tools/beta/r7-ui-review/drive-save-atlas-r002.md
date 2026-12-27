# Private v0.1.6 mobile UI review: driving pause and Atlas touch copy

Source-only proposals for reviewer adaptation, not an owner-branch runtime change or a released APK. Keep the established save restriction while driving, exact existing save resources and gameplay, input routing, desktop atlas wording and travel locks. Do not apply blindly to a different source revision.

## Actual native results

Godot 4.6 stable, isolated exact delivered R7 source, fresh user save profiles. Driving-pause focused check: **31 passed, 0 failed**, log SHA256 `afd7d793a70d1655effd73cef5b826a48f9bb74a295945ec34a7ec82f083bd0b`. Existing and absent checkpoint paths unchanged; disabled taps retain pause/driving; Resume and stationary Exit followed by normal on-foot Save/Load succeed. Existing death Retry priority stays intact.

Atlas landscape focused check: **13 passed, 0 failed**, log SHA256 `b1bc2d231721eaeb04afee7194eaa11dd32aa5237e38a69403b75e2693102a86`. Actual native 960x540 root with 1280x720 logical controls, min measured legend/outline row clearance 6 logical pixels; synthetic 740x390 layout 8 logical pixels. Actual touch-selected discovered beacon, shared mobile action text, blocked travel reason, unchanged desktop wording and Close verified. No actual device, graphical rendering, or successful travel claim. The broader combined regression run using explicit desktop renderer timed out at W5: **163 observed passing checks, zero observed failures; no terminal result**. Full integration remains HOLD. Do not package based on this incomplete result.

Drive candidate SHA256 `4cca9749ac1237e7b96dd84f6e08f9036bcc447dafad6cf0890e276798ac9419`; Atlas exact original `3d8e93b7d2621727a0ad44919882e5e3eb8246cf0a56f61393b84d50fe29a69a`, candidate `fc14ba66b48e0157aafa8ef3bb057015a00c5d5e9a80ca3135759da187df5e7e`.

## Driving pause patch (apply from Godot project source root only after checking exact base)

```diff
--- a/gameplay/touch_controls.gd
+++ b/gameplay/touch_controls.gd
@@ -177,7 +177,9 @@
 	if mode == "atlas":
 		panel_buttons([["zoomin","+"],["zoomout","−"],["travel","Travel"],["close","Close"]])
 	elif mode == "pause":
-		panel_buttons([["resume","Resume"],["save","Save"],["load","Load"],["openatlas","Atlas"],["build","Build"],["heal","Heal"],["overview","Yard"]])
+		var save_caption := "Save (exit first)" if game.car.driving else "Save"
+		var load_caption := "Load (exit first)" if game.car.driving else "Load"
+		panel_buttons([["resume","Resume"],["save",save_caption],["load",load_caption],["openatlas","Atlas"],["build","Build"],["heal","Heal"],["overview","Yard"]])
 	elif mode == "pad":
 		var entries := [["prev","Prev tab"],["next","Next tab"],["close","Close"]]
 		if game.pad.tab in [1,2]:
@@ -348,6 +350,8 @@
 			if id=="load" and game.hp<=0:
 				retry_dead()
 				return
+			if mode=="pause" and game.car.driving and id in ["save","load"]:
+				return
 			if mode=="pause": key(KEY_ESCAPE)
 			key(KEY_F5 if id=="save" else KEY_F9 if id=="load" else KEY_N)
 		"zoomin","zoomout": mouse_event(MOUSE_BUTTON_WHEEL_UP if id=="zoomin" else MOUSE_BUTTON_WHEEL_DOWN,true,map_pointer)
```

## Atlas patch (paths from repository root)

```diff
--- a/src/world/texas_map.gd
+++ b/src/world/texas_map.gd
@@ -147,8 +147,7 @@
 		draw_circle(pt,2,GOLD)
 	var beacon := nearest_beacon(pointer)
 	if beacon!="":
-		var reason: String = world.travel_block_reason(beacon)
-		selected = [world.sectors.catalog[beacon].title,"Right click to travel" if reason.is_empty() else reason]
+		selected = beacon_selection(beacon)
 	var player: Vector3 = world.game.player.position-world.position
 	var here := project(Vector2(player.x,player.z))
 	draw_circle(here,10,INK)
@@ -159,8 +158,36 @@
 		draw_tooltip(selected[0]+"   •   "+selected[1])
 
 
+func mobile_controls() -> bool:
+	return world.game.has_node("TouchControls") and world.game.get_node("TouchControls").enabled
+
+
+func beacon_selection(id: String) -> Array:
+	var reason: String = world.travel_block_reason(id)
+	var action := "Tap Travel" if mobile_controls() else "Right click to travel"
+	return [world.sectors.catalog[id].title,action if reason.is_empty() else reason]
+
+
 # Compact copy keeps the same controls and map keys inside the actual viewport.
 func legend_layout() -> Array:
+	if mobile_controls():
+		var narrow := size.x<=760
+		var face := ThemeDB.fallback_font
+		var x := 16.0 if narrow else 24.0
+		var points := 14 if narrow else 16
+		var rows := []
+		var top := [["TEXAS / I-35",GOLD,20 if narrow else 23],["I-35 · SH-130 in teal",CREAM,points],
+			["Cities / towns",CREAM,points],["Points of interest",MINT,points],["Temple rail lines",Color("ff9fa1"),points],
+			["Your location",Color("ff8069"),points],["Gold rings · tap then Travel",GOLD,points]]
+		var y := 12.0 if narrow else 17.0
+		for row in top:
+			var font_points: int = row[2]
+			rows.append([row[0],Vector2(x,y+face.get_ascent(font_points)),row[1],font_points])
+			y += face.get_height(font_points)+6.0
+		# The existing 44-high touch row starts at size.y-56. Keep glyphs and outlines above it.
+		rows.append(["Drag map · + / − zoom",Vector2(x,size.y-96),CREAM,points])
+		rows.append(["Close · True north ↖",Vector2(x,size.y-72),CREAM,points])
+		return rows
 	if size.x>760:
 		return [
 			["TEXAS   /   I-35",Vector2(24,40),GOLD,23],
```
