# Capitol authored Bounty Board title: exact owner source review

Base `83362f4fa230506856f134257d9965100212a708`. The current Capitol entry `capitol_bounty_board_13` explicitly has `sign:true` and `fallback_greybox.label: Bounty Board`. Its current optional archive source is absent. The Civic kit supplies a board and blank notices but no semantic title, while the streamer's generic Civic exclusion suppresses the authored Label3D.

This small proposed exception is restricted to actual pending fallback `prop.bounty_board` and zero existing labels in VisualRoot. It still respects the original sign flag. Actual imported art and any existing semantic label are left unchanged. The existing authored text, billboard, position, pixel size and visibility range are reused; no geometry, material, collision, position, gameplay, or new asset changes.

Actual isolated exact-owner closure Godot 4.6 native A/B:
- All 19 exact source/data files plus exact archive manifest verified, 7 pinned source textures and 43 exact Sky3D addon files; actual import clean.
- Baseline **33/0**, zero authored labels; candidate **34/0**, exactly one original "Bounty Board" label.
- Exact physical/visual signature parity between A and B, including native 10-instance MultiMesh/160-float buffer SHA same, material, transforms, visibility parameters, existing 4 × 2 × .5 BoxShape3D and metadata. Sign false, already-labelled fallback, and resolved structural control checked (structural fixture is not actual board art).
- Logs SHA256 A `69dd343ad21e6f6bfe3611c14a2c560d61da9df216f2da49b5c9cf704ddbfa40`, B `cd15ee5d52d4a6447178aeed84e3d0c600ca4499421bf05c9124922ea286ca15`, import `dccbcbcc2238433e5b22fe9d3fa8aaf762816eedebb729d721b83da01a1c714b`.
- Exact source before SHA256 `5f1a79675e3a45d26745ee3bc15005a9a4a768120cd0418c1e90630cdf2feac0`; candidate `0e618fe5d58217882f95c4c38d4758d994b9da02bf2adbf6695beadc5b023221`.

Scope: actual isolated resolver/Civic/streamer placement path, not full-world terrain placement, real graphical rendering, visual art approval, full gameplay CI or physical phone. Current owner runtime unchanged; reviewer can adapt only after checking the exact base.

```diff
--- a/src/world/corridor_streamer.gd
+++ b/src/world/corridor_streamer.gd
@@ -141,7 +141,9 @@
 		part.position = entry.position_in_sector
 	pending = part
 	sector = id
-	if entry.asset_tag.begins_with("npc.") or (entry.get("sign",false) and not Civic.supports(entry.asset_tag.get_slice(".",1))):
+	# The Capitol board's civic fallback has blank notices, not its authored title.
+	var board_needs_label: bool = entry.asset_tag=="prop.bounty_board" and part.get_meta("placeholder_pending",false) and part.get_node("VisualRoot").find_children("*","Label3D",true,false).is_empty()
+	if entry.asset_tag.begins_with("npc.") or (entry.get("sign",false) and (not Civic.supports(entry.asset_tag.get_slice(".",1)) or board_needs_label)):
 		var label := Label3D.new()
 		label.text = entry.fallback_greybox.label
 		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
```
