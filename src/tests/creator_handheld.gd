extends "res://tests/first_watch_creator.gd"

# Run as first_watch_creator with no suffix for portrait, or append
# -- --landscape or -- --narrow. The title and walk use normal keys.
# From Register through Sign all input is touch at the original size.
var device := Vector2i(320,568)


func enter() -> bool:
	var args := OS.get_cmdline_user_args()
	if "--landscape" in args:
		device = Vector2i(480,320)
	elif "--narrow" in args:
		device = Vector2i(432,320)
	await resize_window(device)
	return await super()


func controls(page: int) -> void:
	var frame := ["tab0","tab1","tab2","tab3","tab4","back","next"]
	if creator.compact_max_scroll>0.:
		frame.append_array(["scroll_up","scroll_down"])
	check(creator.page==page and creator.compact_layout and creator.size==Vector2(device)
		and targets_fit(creator,frame),"tabs and footer on page %d at %s" % [page,device])


func reveal(id: String) -> bool:
	for i in 16:
		if creator.targets.has(id):
			return true
		if creator.compact_scroll>=creator.compact_max_scroll:
			break
		await gesture(creator,creator.compact_area.get_center(),Vector2(0,-42))
	return check(false,"reveal "+id)


func sign_caption() -> void:
	# At 320 px SIGN used to render as SIG. Check the rightmost five
	# pixels of the text area, left of the indicator lamp, for the N.
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	if not check(image.get_size()==device,"Review rendered at handset size"):
		return
	var button: Rect2 = creator.targets.next.grow(-3.)
	var right := floori(button.end.x-6.-(button.size.y-1.)*.72*1.25)
	var mid := roundi(button.get_center().y)
	var strokes := 0
	for y in range(mid-12,mid+12):
		for x in range(right-5,right):
			var pixel := image.get_pixel(x,y)
			if pixel.r>.78 and pixel.g>.72:
				strokes += 1
	check(strokes>=8,"Sign label includes the final letter")


func identity() -> void:
	controls(0)
	await tap(creator,"tab2",true)
	check(creator.page==0,"canceling a tab stays on Identity")
	await tap(creator,"name")
	var entry = creator.entry
	if not check(entry.visible and entry.targets.size()==45 and targets_fit(entry,entry.targets.keys()),
			"45 separate name keys at least 44 px"):
		return
	for id in ["N","O","V","A","ok"]:
		await tap(entry,id)
	check(creator.draft.name=="Nova" and not entry.visible,"touch name")
	await tap(creator,"+body")
	check(creator.face.actor.form==0 and creator.draft.body==0,"switch rig")
	if await reveal("hair"):
		await tap(creator,"+hair")
		await tap(creator,"+hair")
		check(creator.draft.hair==2 and creator.face.actor.skel.get_node("HairBuns").visible,"live twin knots")
		var left: Rect2 = creator.targets["-hair"]
		var right: Rect2 = creator.targets["+hair"]
		var available := right.position.x-left.end.x
		var needed: float = creator.type_size(creator.BODY,"Twin knots",12).x
		check(needed<=available,"room for the longest hairstyle")
		if device.x==432:
			await gesture(creator,left.get_center().lerp(right.get_center(),.5),Vector2.ZERO)
			check(creator.draft.hair==3,"narrow value target steps the style")
	await tap(creator,"zoom")
	check(not creator.face.portrait and creator.face.stage.visible,"show outfit")


func classes() -> void:
	await tap(creator,"next")
	controls(1)
	var ids := ["job0","job1","job2","job3","job4"]
	if not check(targets_fit(creator,ids),"all five class keys"):
		return
	for i in ids.size():
		await tap(creator,ids[i])
		var job: Dictionary = ConvoyState.JOBS[i]
		var width: float = creator.targets[ids[i]].size.x
		var label_room := width-(8. if width<76. else 14.)
		var room: float = creator.compact_area.size.x-14.
		var kit: String = creator.Identity.kit_line(creator)
		var effect: String = creator.Identity.kit_effect(creator)
		check(creator.draft.job==i and creator.type_size(creator.BODY,job.title,12).x<=label_room
			and creator.type_size(creator.BODY,kit,12).x<=room and creator.type_size(creator.BODY,effect,12).x<=room,
			"complete kit and bonuses for "+job.title)
	await tap(creator,"next")
	controls(2)
	if await reveal("origin0"):
		await tap(creator,"origin0")
	if await reveal("aim0"):
		await tap(creator,"aim0")
	check(creator.draft.origin==0 and creator.draft.aim==0,"select origin and aspiration")
	await tap(creator,"next")
	controls(3)
	if await reveal("vance"):
		await tap(creator,"vance")
	check(creator.draft.deputy=="vance","select deputy")
	var expected: Dictionary = creator.draft.duplicate()
	await tap(creator,"tab1")
	check(creator.page==1 and creator.draft==expected,"revisit class with all choices")
	await tap(creator,"tab4")
	controls(4)
	if device.x==320 and DisplayServer.get_name()!="headless":
		await sign_caption()
	await tap(creator,"next",true)
	check(not watch.game.convoy.active() and creator.visible,"canceled Sign stays unsigned")
	await tap(creator,"next")
	check(watch.opening.phase=="debrief" and watch.game.convoy.profile==expected,"Sign preserves every choice")
	check(watch.game.weapon.name=="Zenith" and watch.game.progress.convoy==ConvoyState.bonuses(expected),
		"issued weapon and combined bonuses")
