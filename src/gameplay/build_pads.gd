extends RefCounted

# Touch buttons for build mode.
# One big button acts; the rest of the cluster depends on the tool in hand.
static func lay(t) -> void:
	var hand = t.game.yard.hand
	if hand.tool=="place":
		t.pad("act","SET" if hand.carried() else "PLACE",165,345,62)
		t.pad("Q","TURN L",305,300,40)
		t.pad("E","TURN R",312,400,40)
		t.pad("5","CANCEL" if hand.carried() else "EDIT",215,475,42)
		t.pad("T","SNAP" if hand.free else "FREE",315,-62,38)
		t.pad("PageDown","NEAR",410,-62,38)
		t.pad("PageUp","FAR",505,-62,38)
	elif hand.tool=="edit":
		var there: bool = hand.target!=Vector3.INF
		if there:
			t.pad("act","MOVE",165,320,62)
			t.pad("C","STORE",300,255,40)
			t.pad("X","SCRAP",312,355,40)
			t.pad("F","REPAIR",220,445,42)
		t.pad("5","BUILD",70,430,42)
		if not there and BuildFacts.worn(t.game.yard):
			t.pad("G","FIX ALL",165,320,62)
	else:
		t.pad("act","LINK",165,320,62)
		t.pad("Escape","BACK",312,355,42)
	if hand.tool=="place" and not hand.carried():
		t.pad("Y","WIRE",70,460,40)
	t.pad("B","DONE",70,-62,40)
	if t.game.yard.edit.history:
		t.pad("Z","UNDO",220,-62,38)
