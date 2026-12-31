extends SceneTree

# Exercise the actual draw list with project stretch, the shipped fonts and
# live Thumbs coordinates. The separate entry test gets to Mara via inputs.
const Way = preload("res://first_watch/ui/wayfinding.gd")
const Prefs = preload("res://first_watch/ui/preferences.gd")
const Posts = preload("res://first_watch/story/posts.gd")
const Walk = preload("res://gameplay/thumbs_portrait_layout.gd")
const RECEIPT := "+3 circuitry   /   +3 metal   /   Randy's parts ready"
var hud := Way.new()
var front := Front.new()
var thumbs := Thumbs.new()
var record := ConvoyState.new()
var bag := InventoryState.new()
var passed := 0
var failed := 0


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, label: String) -> void:
	if ok:
		passed += 1
	else:
		print("FIRST_WATCH_GEOMETRY_FAIL ",label," screen=",root.size," text=",Prefs.options.text,
			" fault=",not hud.fault.is_empty()," cards=",hud.layout.cards.keys())
		failed += 1


func walk_buttons() -> void:
	thumbs.size = hud.size
	thumbs.pads.clear()
	thumbs.mode = "walk"
	thumbs.pad("fire","FIRE",165,265,66)
	thumbs.pad("aim","AIM",315,215,46)
	thumbs.pad("R","LOAD",325,325,40)
	thumbs.pad("Space","JUMP",70,390,40)
	thumbs.pad("E","USE",230,405,46)
	thumbs.pad("Escape","MENU",70,-62,38)
	thumbs.pad("Tab","TX77",165,-62,38)
	thumbs.pad("I","PAD",450,-62,38)
	thumbs.pad("B","BUILD",260,-62,38)
	thumbs.pad("H","EAT",355,-62,38)
	Walk.apply(thumbs.pads,thumbs.size,"walk")


func clear_layout() -> bool:
	var frame := Rect2(Vector2.ZERO,hud.size)
	var hits: Array[Rect2] = []
	if Front.touch:
		hits = Way.Layout.controls(hud,thumbs)
	var regions := hud.layout.blocked
	# The reticle and warning are separate. The bearing reserves its arrow.
	var separate_warning := not hud.fault.is_empty() and not hud.layout.cards.has("warning")
	if regions.size()!=hits.size()+hud.layout.cards.size()+1+int(separate_warning):
		return false
	for i in range(hits.size(),regions.size()):
		var rect: Rect2 = regions[i]
		if not frame.encloses(rect):
			return false
		for j in i:
			if rect.intersects(regions[j]):
				return false
	for card in hud.layout.cards.values():
		var measured := Way.BODY.get_multiline_string_size(card.words,HORIZONTAL_ALIGNMENT_CENTER,
			card.label.size.x,card.px,-1,Way.Layout.BREAKS)
		if measured.x>card.label.size.x+.5 or measured.y>card.label.size.y+.5:
			return false
		if not card.rect.encloses(card.label) or card.px*root.size.y/hud.size.y<13.:
			return false
		if card.cap and (not card.rect.encloses(card.key) or card.key.intersects(card.label)):
			return false
	return true


func sweep(dimensions: Vector2i, touch: bool, direction := .0) -> void:
	Front.touch = touch
	root.size = dimensions
	await process_frame
	walk_buttons()
	hud.action = Posts.action("drain",true)
	hud.pin = "randy"
	hud.guidance_hint = Way.tracked_goal(hud.pin,record.fixed)
	hud.position_3d = Vector3(2.*direction,1.,6.) if direction else Vector3(0.,1.,-6.)
	hud.toast(RECEIPT)
	for step in 3:
		Prefs.options.text = step
		Prefs.options.motion = int(step==2)
		Prefs.options.contrast = int(step==2)
		for warning in ["","Clear the yard.\nThen Menu > Save game."]:
			hud.fault = warning
			hud.queue_redraw()
			await process_frame
			await process_frame
			var cards := hud.layout.cards
			check(cards.has_all(["action","notice","stock","bearing"]),"all labels retained")
			check(not cards.has("guide") and cards.has("bearing") and hud.guidance_hint in cards.bearing.words,
				"objective and distance share a single label")
			check(cards.has("bearing") and cards.bearing.side==direction and "\u00a0m" in cards.bearing.words,
				"distance retained and arrow points toward the selected side")
			check(clear_layout(),"bounds, control clearance and measured text fit")
			check(cards.has("action") and cards.action.words==Way.Layout.compact(hud.action)
				and cards.action.cap==("USE" if touch else "E"),"complete prompt and correct key")
			check(cards.has("stock") and "Water 1d low" in cards.stock.words and cards.has("log")!=touch,
				"low stock shown in words, no duplicate touch TX-77")
			check(cards.has("notice") and cards.notice.words==Way.Layout.compact(RECEIPT),"full receipt")
			check(hud.contrast==bool(Prefs.options.contrast),"contrast follows settings")
			if cards.has("action"):
				check(cards.action.px*root.size.y/hud.size.y>=17.+2.*step,"readable scaled prompt")


func draw_frame() -> Dictionary:
	hud.queue_redraw()
	await process_frame
	await process_frame
	return hud.layout.cards


func touch_heading() -> void:
	Front.touch = true
	hud.action = ""
	hud.fault = ""
	hud.guidance_hint = ""
	hud.pin = "ticket"
	hud.left = 0.
	hud.appear(5.)
	for dimensions: Vector2i in [Vector2i(320,480),Vector2i(480,320)]:
		root.size = dimensions
		await process_frame
		walk_buttons()
		record.profile = {}
		var cards := await draw_frame()
		check(cards.has_all(["guide","move","bearing"]) and "BRAZOS BONEYARD" in cards.guide.words
			and "Meet Mara by the fire" in cards.guide.words and clear_layout(),"opening time, place and goal")
		record.profile = ConvoyState.DEFAULT.duplicate()
		hud.guidance_hint = "Speak to Mara Vale"
		cards = await draw_frame()
		check(cards.has_all(["guide","stock","bearing"]) and "LAST LIGHT" in cards.guide.words
			and hud.guidance_hint in cards.guide.words and clear_layout(),"signed company and goal")
		hud.guidance_hint = ""
	hud.appearance = 0.


func dawn() -> void:
	var field := preload("res://gameplay/hud.gd").new()
	root.add_child(field)
	field.screen.set_process(false)
	field.art.sight = true
	hud.w.game.hud = field
	record.day = 2
	record.route = "pilar"
	# BELL and weapon swap become available after the first night.
	root.size = Vector2i(320,480)
	await process_frame
	walk_buttons()
	thumbs.pad("V","BELL",-1,-70,50)
	thumbs.pad("swap","GUN",430,215,38)
	Walk.apply(thumbs.pads,thumbs.size,"walk")
	thumbs.stick = 0
	thumbs.root = hud.size*Vector2(.25,.32)
	thumbs.axis = Vector2.UP
	thumbs.sprint = true
	var tip := thumbs.root+thumbs.axis*96.*Walk.stick_draw_unit(thumbs.size)
	hud.fault = "Checkpoint pending.\nMenu > Save game."
	hud.toast("Can’t save right now.")
	var held := await draw_frame()
	check(hud.layout.blocked[thumbs.pads.size()+1].has_point(tip),"sprint knob beyond ring is protected")
	check(held.has("warning") and not held.has("notice") and clear_layout(),"recovery reflows around held stick")
	thumbs.stick = -1
	thumbs.sprint = false
	thumbs.axis = Vector2.ZERO
	Front.touch = false
	root.size = Vector2i(1280,720)
	await process_frame
	field.art.left = Rect2(52.,607.,256.,84.)
	field.art.right = Rect2(972.,607.,256.,84.)
	field.art.foe = .75
	field.art.foe_top = 607.
	field.put("status","Ironhide scout",Vector2(490.,647.),300.,19,HORIZONTAL_ALIGNMENT_CENTER)
	field.put("prompt","E) Open door",Vector2(330.,432.),620.,19,HORIZONTAL_ALIGNMENT_CENTER)
	hud.fault = ""
	hud.pin = "ticket"
	hud.position_3d = Vector3(-2.,1.,6.)
	hud.turning = true
	hud.toast(RECEIPT)
	var cards := await draw_frame()
	check(cards.has("bearing") and "Mara Vale" in cards.bearing.words and "›" not in cards.bearing.words,
		"local crew label and no conflicting right arrow on a left turn")
	check(cards.has("notice") and not cards.notice.rect.intersects(field.labels.status.get_rect().grow(7.))
		and not cards.notice.rect.intersects(field.labels.prompt.get_rect().grow(7.)),"receipt clears combat status and prompt")
	field.action = Posts.action("ticket",true)
	field.put("prompt","E) "+field.action,Vector2(330.,432.),620.,19,HORIZONTAL_ALIGNMENT_CENTER)
	cards = await draw_frame()
	check(not cards.has("bearing") and not cards.has("action"),"the visible field prompt owns reached crew")
	record.route = "ticket"
	hud.turning = false
	hud.position_3d = Vector3(2.,1.,-6.)
	cards = await draw_frame()
	check(cards.has("bearing") and "Fort Worth Stockyards" in cards.bearing.words,
		"talking to the sponsor at camp still shows the actual route destination")
	field.action = ""
	field.put("prompt","",Vector2.ZERO,620.,19)
	var baseline: float = cards.bearing.rect.position.y
	hud.position_3d.y = -1.
	cards = await draw_frame()
	check(cards.bearing.rect.position.y==baseline,"reduced motion steadies vertical camera movement")
	Prefs.options.motion = 0
	cards = await draw_frame()
	check(cards.bearing.rect.position.y!=baseline,"full motion follows the projected height")
	record.tracked = record.route
	hud.toast("On the road    /    Fort Worth Stockyards")
	cards = await draw_frame()
	check(cards.has("bearing") and "On the road" in cards.bearing.words
		and "Fort Worth Stockyards" in cards.bearing.words and not cards.has("notice"),"one travel confirmation")
	hud.position_3d = Vector3.INF
	cards = await draw_frame()
	check(not cards.has("bearing") and cards.has("notice") and "Fort Worth Stockyards" in cards.notice.words,
		"without a visible destination the stand-alone confirmation stays available")


func run() -> void:
	var camera := Camera3D.new()
	root.add_child(camera)
	front.process_mode = Node.PROCESS_MODE_DISABLED
	front.thumbs = thumbs
	root.add_child(front)
	front.add_child(thumbs)
	record.profile = ConvoyState.DEFAULT.duplicate()
	bag.stock = {"water":7,"food":42}
	hud.w = {"game":{"convoy":record,"ttl":0,"front":front,"player":{"camera":camera}},
		"ledger":CampLedger.new(record,bag)}
	root.add_child(hud)
	hud.show()
	for dims: Vector2i in [Vector2i(320,480),Vector2i(320,568),Vector2i(390,844),Vector2i(480,320),
			Vector2i(568,320),Vector2i(640,360),Vector2i(667,375),Vector2i(760,429),Vector2i(844,390),Vector2i(1280,720)]:
		for direction: float in [-1.,0.,1.]:
			await sweep(dims,true,direction)
	for dims: Vector2i in [Vector2i(1280,720),Vector2i(1920,1080)]:
		await sweep(dims,false)
	hud.action = Posts.action("randy",true)
	hud.pad = true
	hud.toast("Can’t save right now.")
	await process_frame
	await process_frame
	var cards := hud.layout.cards
	check(cards.has("action") and cards.action.cap=="A" and not cards.has("guide")
		and not cards.has("bearing") and not cards.has("notice"),"one reached action, one save warning")
	check(Way.Layout.prompt("Talk to Mara",true,false)==["TALK","Mara"],"no repeated talk verb")
	check(Way.Layout.prompt("Collect Water",true,false)==["TAKE","Water"],"pickup button matches")
	check(Way.Layout.prompt("Use the pump",true,false)==["USE","the pump"],"no doubled use verb")
	check(Way.Layout.prompt("Call for a tow    T) Repair",true,false)==["USE","Call for a tow"],"touch tow is a single action")
	check(Way.Layout.prompt("Drive    T) Trunk",false,true)==["A","Drive"],"controller omits keyboard-only hints")
	check(Way.Layout.prompt("Drive    T) Trunk",false,false)==["E","Drive    T) Trunk"],"keyboard retains trunk shortcut")
	await touch_heading()
	await dawn()
	print("FIRST_WATCH_GEOMETRY passed=%d failed=%d" % [passed,failed])
	quit(1 if failed else 0)
