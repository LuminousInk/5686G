extends "res://tests/convoy_registration.gd"

# Same fresh-save, --fixed-fps 60 entry test, starting on the actual handset
# layout. Append -- --landscape or -- --narrow for the two short layouts.
func _initialize() -> void:
	entry_size = Vector2i(320,568)
	if "--landscape" in OS.get_cmdline_user_args():
		entry_size = Vector2i(480,320)
	elif "--narrow" in OS.get_cmdline_user_args():
		entry_size = Vector2i(432,320)
	super()


func tap_value(id: String, canceled := false) -> void:
	var left: Rect2 = panel.targets["-"+id]
	var right: Rect2 = panel.targets["+"+id]
	var at: Vector2 = panel.get_global_transform_with_canvas()*left.get_center().lerp(right.get_center(),.5)
	touch(at,true)
	touch(at,false,canceled)
	await frames()


func exercise() -> void:
	await tap("next")
	await tap("next")
	check(panel.compact_layout and panel.page==2 and panel.size==Vector2(entry_size),"Entered Convoy at "+str(entry_size))
	await pad(JOY_BUTTON_DPAD_DOWN)
	await pad(JOY_BUTTON_A)
	check(panel.draft.aim==0,"Choose Conquest from the focused row")
	await pad(JOY_BUTTON_DPAD_DOWN)
	await pad(JOY_BUTTON_DPAD_DOWN)
	await pad(JOY_BUTTON_A)
	check(panel.draft.aim==2 and panel.targets.has("aim2"),"Select Abundance and preview the repaired truck bonus")
	await pad(JOY_BUTTON_DPAD_UP)
	await pad(JOY_BUTTON_A)
	check(panel.draft.aim==1,"Return to Strength in numbers")
	for i in 3:
		await pad(JOY_BUTTON_DPAD_DOWN)
	for id in ["mark","flag","pattern"]:
		if not check(panel.cursor==id and panel.targets.has("+"+id),"D-pad reveals "+id):
			return
		var left: Rect2 = panel.targets["-"+id]
		var right: Rect2 = panel.targets["+"+id]
		var center: Rect2 = panel.targets[id]
		var needed: float = panel.type_size(panel.LABEL,"Switch rails",16).x+8.
		check(center.size.x>=needed and center.position.x>=left.end.x and center.end.x<=right.position.x,
			"Room between "+id+" arrows for a readable value")
		if id=="mark":
			for i in 3:
				await pad(JOY_BUTTON_DPAD_RIGHT)
			check(panel.draft.mark==3 and panel.cursor=="mark","Show Switch rails without losing dial focus")
			for i in 2:
				await pad(JOY_BUTTON_DPAD_LEFT)
		elif id=="flag":
			await pad(JOY_BUTTON_DPAD_LEFT)
		if id!="pattern":
			await pad(JOY_BUTTON_DPAD_DOWN)
	await pad(JOY_BUTTON_DPAD_DOWN)
	check(panel.cursor=="back","Down from Pattern reaches Back without stepping through the arrows")
	await pad(JOY_BUTTON_DPAD_UP)
	check(panel.cursor=="pattern","Up from Back returns to the Pattern row")
	await tap("-pattern",true)
	await pad(JOY_BUTTON_DPAD_DOWN)
	check(panel.cursor=="back" and panel.draft.pattern==0,"Canceled arrow leaves the pattern unchanged and can exit the list")
	await pad(JOY_BUTTON_DPAD_UP)
	await tap_value("pattern",true)
	check(panel.draft.pattern==0,"Canceling on the value preserves the cut")
	await tap_value("pattern")
	check(panel.draft.mark==1 and panel.draft.flag==5 and panel.draft.pattern==1,"Tap the displayed cut to choose River bicolor and Longhorn")
	await tap("next")
	for i in 4:
		await pad(JOY_BUTTON_DPAD_DOWN)
	check(panel.cursor=="lyle" and panel.targets.has("lyle") and panel.draft.deputy=="ticket","Browse to Lyle while Mara remains appointed")
	await pad(JOY_BUTTON_A)
	check(panel.draft.deputy=="lyle" and panel.face.record==Cast.LOOKS.lyle,"Appoint Lyle with the visible portrait")
