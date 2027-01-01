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


func setup(session) -> void:
	game = session
	layer = 25
	process_mode = Node.PROCESS_MODE_ALWAYS
	art.set_anchors_preset(Control.PRESET_FULL_RECT)
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(art)
	art.draw.connect(paint)


# One line at a time, held as long as it takes to read.
# A line with an "unless" is dropped if that has happened by the time its turn comes.
func say(who: String, text: String, extra := 0.0, unless := []) -> void:
	if queue.size()<4:
		queue.append({"who":who,"text":text,"left":1.6+text.length()*.052+extra,"unless":unless})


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
		get_tree().paused = false
		if after.is_valid():
			var call := after
			after = Callable()
			call.call()


func take(event: InputEvent) -> bool:
	if not reading():
		return false
	if event is InputEventKey and event.pressed and event.physical_keycode==KEY_ESCAPE and turn>=.35:
		page = pages.size()-1
	if (event is InputEventKey and event.pressed and not event.echo) or (event is InputEventMouseButton and event.pressed) or (event is InputEventJoypadButton and event.pressed) or (event is InputEventScreenTouch and event.pressed):
		next_page()
	return true


func _process(delta: float) -> void:
	clock += delta
	turn += delta
	var covered: bool = game.watch!=null and (not visible or game.overview.visible or game.hud.screen.covers() or (game.front!=null and not game.front.state.is_empty()))
	if not get_tree().paused and not covered:
		# Nobody is talked over: what comes in during a conversation waits for the end of it.
		if said and not game.conversation.active:
			said.left -= delta
			if said.left<=0:
				said = {}
		if not said and queue:
			said = queue.pop_front()
			if said.unless.any(game.story.has):
				said = {}
		# Objective feedback is hidden while conversation owns the screen.
		# Keep its remaining reading time until the player can actually see it.
		if head and not game.conversation.active and (game.watch==null or not game.modal):
			head.left -= delta
			if head.left<=0:
				head = {}
	art.queue_redraw()


func paint() -> void:
	var size := art.size
	var unit := clampf(size.y/720,.8,3)
	if reading():
		paint_page(size,unit)
		return
	if (game.front and game.front.state) or get_tree().paused or game.overview.visible or game.hud.screen.covers():
		return
	if not game.modal:
		paint_goals(size,unit)
	var lesson: String = game.director.opening.lesson() if not said else ""
	if lesson and not game.hud.labels.prompt.visible:
		HudArt.write(art,Vector2(0,size.y*.68),lesson,roundi(20*unit),1,size.x,HORIZONTAL_ALIGNMENT_CENTER)
	var card := objective_card(size,unit)
	if said and not game.conversation.active:
		var points := roundi(20*unit)
		# On a phone the thumbs own the corners, so words keep to the middle, under the sights.
		var flat := size.x>size.y
		var wide := size.x*.5 if Front.touch and flat else minf(760*unit,size.x-28)
		var text: String = (said.who+": " if said.who else "")+said.text
		var tall := HudArt.font().get_multiline_string_size(text,HORIZONTAL_ALIGNMENT_CENTER,wide,points).y
		var y := size.y*((.8 if flat else .575) if Front.touch else (.8 if flat else .7))-tall
		var origin := Vector2((size.x-wide)*.5,y)
		var compact := short_walk_caption(size,text,points,card.get("box",Rect2()))
		if compact.has_area():
			origin = compact.position
			wide = compact.size.x
		block(origin,text,points,wide,clampf(said.left*3,0,1),HORIZONTAL_ALIGNMENT_CENTER)
	# One location for arrival guidance and actual quest-change feedback. Never takes input.
	if not card.is_empty():
		var box: Rect2 = card.box
		var fade: float = card.fade
		HudArt.write(art,box.position+Vector2(0,card.heading_size),card.heading,card.heading_size,fade,box.size.x,HORIZONTAL_ALIGNMENT_RIGHT)
		HudArt.line(art,Rect2(box.position+Vector2(box.size.x*.35,card.heading_size+5*unit),Vector2(box.size.x*.65,1.6*unit)),fade)
		block(box.position+Vector2(0,card.heading_size+10*unit),card.text,card.points,box.size.x,fade,HORIZONTAL_ALIGNMENT_RIGHT)


# On the shortest landscape walk screens, the old caption strip can cover
# the actual action prompt and aim buttons. Reserve real HUD/control geometry
# and keep the full existing line, font size and reading time.
static func short_walk_caption_size(size: Vector2) -> bool:
	return size.x>=480. and size.x<=760. and size.y>=320. and size.y<=429. and size.x>=size.y


func short_walk_caption(size: Vector2, text: String, points: int, objective: Rect2) -> Rect2:
	if not Front.touch or not short_walk_caption_size(size) or not game.front or not is_instance_valid(game.front.thumbs):
		return Rect2()
	var thumbs = game.front.thumbs
	if not thumbs.is_visible_in_tree() or thumbs.mode!="walk":
		return Rect2()
	var blocked: Array[Rect2] = []
	if objective.has_area():
		blocked.append(objective)
	var to_news := art.get_global_transform_with_canvas().affine_inverse()
	var hud_art: HudArt = game.hud.art
	if hud_art.is_visible_in_tree():
		var hud_local := to_news*hud_art.get_global_transform_with_canvas()
		for box in [hud_art.left,hud_art.right]:
			if box.has_area():
				blocked.append(hud_local*box)
		# Damage direction is live feedback, not empty screen space.
		var mid := (hud_art.size*.5).floor()
		var reach := minf(hud_art.size.x,hud_art.size.y)*.23
		for wound in hud_art.wounds:
			var way := wrapf(wound.x-hud_art.heading,-PI,PI)-PI/2.
			var arc := Rect2(mid+Vector2.from_angle(way-.3375)*reach,Vector2.ZERO)
			for i in 9:
				arc = arc.expand(mid+Vector2.from_angle(way+(i-4.5)*.075+.08)*reach)
			blocked.append(hud_local*arc.grow(6.*hud_art.unit))
	for id in ["notice","status","prompt","supplies","weapon","hp","caps","ap","ammo"]:
		var label: Label = game.hud.labels.get(id)
		if is_instance_valid(label) and label.is_visible_in_tree() and not label.text.is_empty():
			var local: Rect2 = (to_news*label.get_global_transform_with_canvas())*Rect2(Vector2.ZERO,label.size)
			blocked.append(local)
	var to_local: Transform2D = to_news*thumbs.get_global_transform_with_canvas()
	for item in thumbs.pads:
		var radius: float = item.r*1.18
		blocked.append(to_local*Rect2(item.at-Vector2.ONE*radius,Vector2.ONE*radius*2.))
	var layout := preload("res://gameplay/thumbs_portrait_layout.gd")
	var stick_at: Vector2 = thumbs.root if thumbs.stick>=0 else layout.stick_center(thumbs.size)
	var stick_radius: float = layout.stick_radius(thumbs.size)
	blocked.append(to_local*Rect2(stick_at-Vector2.ONE*stick_radius,Vector2.ONE*stick_radius*2.))
	return compact_caption_rect(size,text,points,HudArt.font(),blocked)


# A measured empty strip above the reticle, not another fixed overlay.
# Return empty when no full-size line fits; keep the existing caption rather
# than clipping or dropping words. This helper has no input/state side effects.
static func compact_caption_rect(size: Vector2, text: String, points: int, face: Font, blocked: Array[Rect2]) -> Rect2:
	if not short_walk_caption_size(size) or text.is_empty() or not face:
		return Rect2()
	var ceiling := size.y*.46
	var margin := 14.
	var outline := 6.
	var screen := Rect2(Vector2.ZERO,Vector2(size.x,ceiling))
	var widths: Array[float] = [size.x*.68,size.x*.60,size.x*.52]
	for wide in widths:
		wide = floorf(minf(wide,size.x-margin*2.))
		var tall := ceilf(face.get_multiline_string_size(text,HORIZONTAL_ALIGNMENT_CENTER,wide,points).y)
		var last := floorf(ceiling-tall-outline)
		if last<outline:
			continue
		var tops: Array[float] = [roundf(size.y*.29),last,outline]
		for hit in blocked:
			tops.append(ceilf(hit.end.y+outline))
		var target := size.y*.29
		tops.sort_custom(func(a,b):return absf(a-target)<absf(b-target))
		var xs: Array[float] = [roundf((size.x-wide)*.5),margin,floorf(size.x-wide-margin)]
		for top in tops:
			if top<outline or top>last:
				continue
			for x in xs:
				var rect := Rect2(x,top,wide,tall)
				var footprint := rect.grow(outline)
				if screen.encloses(footprint) and not blocked.any(func(hit: Rect2):return hit.intersects(footprint)):
					return rect
	return Rect2()


# This is presentation only: the existing story owns every step, including the initial objective.
# No page, pause, success, progress, or input is generated here.
func objective_card(size: Vector2, unit: float) -> Dictionary:
	if game.modal or game.overview.visible or game.corridor.atlas.visible or game.hud.screen.covers() or get_tree().paused or (game.has_method("observer_only") and game.observer_only()) or game.hp<=0 or game.car.driving or game.yard.selected>=0 or game.armory.aiming or (game.front and game.front.state) or reading():
		return {}
	var title := ""
	var detail := ""
	var fade := 1.0
	if head:
		title = "OBJECTIVE COMPLETE" if head.done else "OBJECTIVE UPDATED"
		detail = String(head.text)
		fade = clampf(head.left*2,0,1)*clampf((6.5-head.left)*3,0,1)
	elif game.director.acting and not game.yard.defense.active and not said and not game.ttl and game.story.has_method("active_guidance"):
		var active: Dictionary = game.story.active_guidance()
		# Only the first quarter hour's work stays visible. Later updates use the existing event card.
		if active.get("quest","")!="act1_timetable" or not (game.director.opening.early() or game.story.at("act1_timetable","waybill")):
			return {}
		detail = String(active.get("objective",""))
		title = "OBJECTIVE"
		# The expedition is shown separately. A prologue due at the bell has not started.
		if active.stage=="wake" and game.watch!=null and game.director.due()=="raid_prologue":
			var convoy: ConvoyState = game.convoy
			var automatic_route: bool = convoy.active() and convoy.day>1 and not convoy.visited and not convoy.tracked and WristPad.Prefs.options.guidance
			if convoy.route in ConvoyState.CREW and (convoy.tracked==convoy.route or automatic_route):
				title = "YARD WATCH PENDING"
				detail = "Ring the yard bell when ready to defend the gate."
	if detail.is_empty():
		return {}
	var points := maxi(14,roundi(17*unit))
	var heading_size := maxi(15,roundi(19*unit))
	var inset := 14.0 if size.x<=760 else 52*unit
	var wide := minf(430*unit,size.x-inset*2)
	if wide<160:
		return {}
	var y := maxf(size.y*.17+16*unit,72*unit)
	var tall := HudArt.font().get_multiline_string_size(detail,HORIZONTAL_ALIGNMENT_RIGHT,wide,points).y
	var box := Rect2(size.x-wide-inset,y,wide,heading_size+10*unit+tall+3*unit)
	if box.end.y>size.y*.46:
		return {}
	# If the actual HUD or a mobile button needs these pixels, the card yields.
	for id in ["notice","status","prompt"]:
		var label: Label = game.hud.labels.get(id)
		if label and label.visible and label.get_rect().intersects(box):
			return {}
	if Front.touch and game.front and game.front.thumbs:
		for item in game.front.thumbs.pads:
			var r: float = item.r*1.18
			if Rect2(item.at-Vector2.ONE*r,Vector2.ONE*r*2).intersects(box):
				return {}
	return {"box":box,"heading":title,"text":detail,"fade":fade,"points":points,"heading_size":heading_size}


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
	if turn>=.35:
		HudArt.write(art,Vector2(x,size.y-54*unit),"Tap to continue" if Front.touch else "Enter) Continue"+("    Esc) Skip" if page<pages.size()-1 else ""),roundi(17*unit),.85)
