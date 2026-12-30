class_name News
extends CanvasLayer

# What the story puts on the glass: a line of speech, a changed objective, the way to it, and full pages of words.
var game
var art := Control.new()
var queue := []
var said := {}
var head := {}
var pages := []
var page := 0
var turn := 0.0
var after := Callable()
var here := Vector2.ZERO
var clock := 0.0
var dispatch
var showing := false


func setup(session) -> void:
	game = session
	layer = 25
	process_mode = Node.PROCESS_MODE_ALWAYS
	art.set_anchors_preset(Control.PRESET_FULL_RECT)
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(art)
	art.draw.connect(paint)


# One line at a time, held as long as it takes to read.
func say(who: String, text: String, extra := 0.0) -> void:
	if queue.size()<4:
		queue.append({"who":who,"text":text,"left":1.6+text.length()*.052+extra})


func hush() -> void:
	queue.clear()
	said = {}


func quest(title: String, objective: String, done: bool) -> void:
	head = {"title":title,"text":objective,"done":done,"left":6.5}


# Full pages. The world waits behind them.
func show_pages(list: Array, then := Callable()) -> void:
	pages = list
	page = 0
	turn = 0
	after = then
	hush()
	if game.director.campaign:
		dispatch = load("res://beta/dispatch_pages.gd").new()
		art.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
		art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	art.queue_redraw()
	get_tree().paused = true


func reading() -> bool:
	return not pages.is_empty()


func next_page() -> void:
	if turn<.35:
		return
	turn = 0
	page += 1
	if page>=pages.size():
		pages = []
		dispatch = null
		art.queue_redraw()
		get_tree().paused = false
		if after.is_valid():
			var call := after
			after = Callable()
			call.call()


func take(event: InputEvent) -> bool:
	if not reading():
		return false
	if (event is InputEventKey and event.pressed and not event.echo) or (event is InputEventMouseButton and event.pressed) or (event is InputEventJoypadButton and event.pressed) or (event is InputEventScreenTouch and event.pressed):
		next_page()
	return true


func _process(delta: float) -> void:
	clock += delta
	turn += delta
	if not get_tree().paused:
		# Nobody is talked over: what comes in during a conversation waits for the end of it.
		if said and not game.conversation.active:
			said.left -= delta
			if said.left<=0:
				said = {}
		if not said and queue:
			said = queue.pop_front()
		if head:
			head.left -= delta
			if head.left<=0:
				head = {}
	if reading() and dispatch and turn>.25 and turn-delta>.25:
		return
	var active: bool = reading() or not said.is_empty() or not head.is_empty() or not game.story.tracked.is_empty()
	if active or showing:
		art.queue_redraw()
	showing = active


func paint() -> void:
	var size := art.size
	var unit := clampf(size.y/720,.8,3)
	if reading():
		if dispatch:
			dispatch.paint(art,pages,page,turn,game.story.at("act1_timetable","wake"))
		else:
			paint_page(size,unit)
		return
	if (game.front and game.front.state) or get_tree().paused or game.overview.visible or game.hud.screen.covers():
		return
	if not game.modal:
		paint_goals(size,unit)
	if said and not game.conversation.active:
		var points := roundi(20*unit)
		# On a phone the thumbs own the corners, so words keep to the middle, under the sights.
		var flat := size.x>size.y
		var wide := size.x*.5 if Front.touch and flat else minf(760*unit,size.x-28)
		var text: String = (said.who+": " if said.who else "")+said.text
		var tall := HudArt.font().get_multiline_string_size(text,HORIZONTAL_ALIGNMENT_CENTER,wide,points).y
		var y := size.y*((.8 if flat else .575) if Front.touch else (.8 if flat else .7))-tall
		block(Vector2((size.x-wide)*.5,y),text,points,wide,clampf(said.left*3,0,1),HORIZONTAL_ALIGNMENT_CENTER)
	if head and not game.modal:
		var fade := clampf(head.left*2,0,1)*clampf((6.5-head.left)*3,0,1)
		var small := roundi(19*unit)
		var wide := minf(430*unit,size.x-28)
		var x := size.x-wide-(14.0 if size.x<=760 else 52*unit)
		var y := size.y*.17+30*unit if Front.touch else 52*unit
		var title := String(head.title).get_slice(" — ",0)
		HudArt.write(art,Vector2(x,y),title,roundi(24*unit),fade,wide,HORIZONTAL_ALIGNMENT_RIGHT)
		HudArt.line(art,Rect2(x+wide*.35,y+9*unit,wide*.65,1.6*unit),fade)
		block(Vector2(x,y+16*unit),("Done. " if head.done else "")+head.text,small,wide,fade,HORIZONTAL_ALIGNMENT_RIGHT)


func block(at: Vector2, text: String, points: int, wide: float, fade: float, side: int) -> void:
	var face := HudArt.font()
	art.draw_multiline_string_outline(face,at+Vector2(0,points),text,side,wide,points,-1,5,Color(HudArt.SHADOW,HudArt.SHADOW.a*fade))
	art.draw_multiline_string(face,at+Vector2(0,points),text,side,wide,points,-1,Color(HudArt.INK,fade))


# A small open diamond over the place, with its distance, held at the edge when it is behind.
func paint_goals(size: Vector2, unit: float) -> void:
	var eye: Camera3D = art.get_viewport().get_camera_3d()
	if not eye or game.yard.selected>=0 or size.x<200*unit:
		return
	for spot in game.story.goals():
		var local: Vector3 = eye.global_transform.affine_inverse()*spot
		var far := local.length()
		var at := eye.unproject_position(spot)
		var edge := 46*unit
		var off := local.z>=0 or not Rect2(Vector2.ONE*edge,size-Vector2.ONE*edge*2).has_point(at)
		if off:
			# Only the compass points behind.
			continue
		var fade := clampf((far-2.6)*.8,0,1)*(.92 if far>12 else .7)
		if game.armory.aiming:
			fade *= .25
		var r := 7*unit
		var ring := PackedVector2Array([at+Vector2(0,-r),at+Vector2(r,0),at+Vector2(0,r),at+Vector2(-r,0),at+Vector2(0,-r)])
		art.draw_polyline(ring,Color(HudArt.SHADOW,.7*fade),4.4*unit)
		art.draw_polyline(ring,Color(HudArt.INK,fade),1.8*unit,true)
		if far>8:
			HudArt.write(art,at+Vector2(-50*unit,r+18*unit),("%d m" % roundi(far)) if far<1000 else "%.1f km" % (far/1000),roundi(15*unit),fade,100*unit,HORIZONTAL_ALIGNMENT_CENTER)


func paint_page(size: Vector2, unit: float) -> void:
	var row: Dictionary = pages[page]
	art.draw_rect(Rect2(Vector2.ZERO,size),Color("070502",row.get("shade",1.0)))
	var fade := clampf(turn*1.6,0,1)
	var wide := minf(720*unit,size.x*.84)
	var x := (size.x-wide)*.5
	var points := roundi(22*unit)
	var tall := HudArt.font().get_multiline_string_size(row.text,HORIZONTAL_ALIGNMENT_LEFT,wide,points).y
	var y := (size.y-tall)*.46
	if row.get("head",""):
		HudArt.write(art,Vector2(x,y-26*unit),row.head,roundi(34*unit),fade)
		HudArt.line(art,Rect2(x,y-12*unit,wide*.6,1.8*unit),fade)
	block(Vector2(x,y+4*unit),row.text,points,wide,fade,HORIZONTAL_ALIGNMENT_LEFT)
	if turn>1:
		HudArt.write(art,Vector2(x,size.y-54*unit),"Tap to go on" if Front.touch else "Enter) Go on",roundi(17*unit),.55+.25*sin(clock*3))
