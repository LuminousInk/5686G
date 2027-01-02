extends "res://first_watch/ui/display.gd"

# Show the action under the reticle and one optional bearing.
const Posts = preload("res://first_watch/story/posts.gd")
const Cast = preload("res://first_watch/story/roster.gd")
const Layout = preload("res://first_watch/ui/wayfinding_layout.gd")
const Footpath = preload("res://first_watch/play/footpath.gd")
var layout := Layout.new()
var low := false
var w
var appearance := .0
var report := ""
var left := .0
var saved_left := .0
var action := ""
var turning := false
var route_blocked := false
var directional_only := false
var remaining := .0
var pad := false
var pin := ""
var position_3d := Vector3.INF
var fault := ""
var fade := .0
var guidance_hint := ""


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	hide()


func appear(duration: float) -> void:
	appearance = duration
	queue_redraw()


func toast(text: String, seconds := 3.5) -> void:
	# A quick save must not cut short a transaction receipt.
	var concurrent := text=="Saved" and left>0. and report not in ["","Saved","Can’t save right now."]
	saved_left = seconds if concurrent else .0
	if not concurrent:
		report = text
		left = seconds
	queue_redraw()


func update(delta: float) -> void:
	var game = w.game
	var record: ConvoyState = game.convoy
	appearance = maxf(.0,appearance-delta)
	left = maxf(.0,left-delta)
	saved_left = .0 if fault else maxf(.0,saved_left-delta)
	action = game.focus() if record.day==1 and not game.car.driving else ""
	turning = false
	route_blocked = false
	directional_only = false
	remaining = .0
	pin = record.tracked if record.active() else "ticket"
	guidance_hint = ""
	# Optional guidance only: the signed convoy has no tracked marker until the
	# player chooses one. Offer the actual authored lead, never write a route.
	if record.first_night() and Prefs.options.guidance:
		if record.tracked:
			guidance_hint = tracked_goal(record.tracked,record.fixed)
			if record.tracked=="fire" and record.route:
				var unheard: int = ConvoyState.CREW.size()-record.heard.size()
				if unheard>0:
					guidance_hint = "%d lead%s left / Or go to the fire" % [unheard,"" if unheard==1 else "s"]
		elif record.route:
			pin = "fire"
			var unheard: int = ConvoyState.CREW.size()-record.heard.size()
			guidance_hint = ("%d lead%s left / Or go to the fire" % [unheard,"" if unheard==1 else "s"]) if unheard>0 else "Return to the fire when ready"
		elif "breaker" in record.found and not w.ledger.requirement("randy") and w.camp.usable("randy"):
			pin = "randy"
			guidance_hint = tracked_goal(pin,record.fixed)
		elif record.heard.is_empty() and record.profile.deputy in ConvoyState.CREW and w.camp.usable(record.profile.deputy):
			pin = record.profile.deputy
			guidance_hint = "Speak to "+ConvoyState.CREW[pin].name
		elif not record.heard.is_empty():
			# One heard lead is enough to choose, but it needn't end the
			# crew introductions. This is an optional local bearing only;
			# never replace a saved marker or a selected supply route.
			pin = next_unheard_crew(record)
			guidance_hint = "Talk to "+String(ConvoyState.CREW[pin].name)+" / Or choose on TX-77" if pin else "Choose a route on the TX-77"
	elif record.day>1 and not record.visited and not record.tracked and record.route in ConvoyState.CREW and Prefs.options.guidance and not game.hud.has_live_side_goal(game):
		# Existing world marker only: do not add a second Day2 HUD label or mutate the saved route.
		pin = record.route
	# Keep the one existing campfire marker and all selected lead/work pins.
	# Only the optional live Day 1 gate defence changes the fire's wording.
	if pin=="fire" and Prefs.options.guidance and game.director.first_watch_defense_due():
		var unheard: int = ConvoyState.CREW.size()-record.heard.size()
		guidance_hint = ("%d lead%s left / Fire: defend or rest" % [unheard,"" if unheard==1 else "s"]) if unheard>0 else "Fire: defend the gate or rest"
	if position_3d.is_finite():
		position_3d = Vector3.INF
	if pin and Prefs.options.guidance and not game.car.driving:
		var other := ConvoyState.other_lead_id(pin)
		if record.can_follow_other_lead(other):
			position_3d = w.other_lead_destination(other)
			directional_only = true
		elif record.day>1 and pin==record.route:
			position_3d = w.destination()
		elif pin=="truck" and w.camp.truck_locatable():
			# The repaired truck is no longer a camp work order. This is a
			# direct bearing to its actual moving body, not a surveyed route.
			position_3d = w.camp.aim_at(pin)+Vector3.UP*.63
		elif w.camp.usable(pin):
			position_3d = w.camp.aim_at(pin)
			position_3d.y += 1. if pin in ConvoyState.CREW else .63
			var path: PackedVector2Array = w.trail.route(pin)
			route_blocked = w.trail.route_kind==Footpath.RouteKind.BLOCKED
			directional_only = w.trail.route_kind==Footpath.RouteKind.FAR
			if route_blocked:
				# The selected objective remains tracked. Never draw a false
				# walkable line or distance through an actual obstruction.
				position_3d = Vector3.INF
				guidance_hint = "Find a clear approach to "+Posts.label(pin)
			for i in range(1,path.size()):
				remaining += path[i-1].distance_to(path[i])
				if not turning and i<path.size()-1 and path[i].distance_to(path[0])>.83:
					turning = true
					position_3d = Vector3(path[i].x,1.18,path[i].y)
	queue_redraw()


func next_unheard_crew(record: ConvoyState) -> String:
	var deputy: String = record.profile.deputy
	if unheard_crew_available(record,deputy):
		return deputy
	var best := ""
	var nearest := INF
	for id: String in ConvoyState.CREW:
		if not unheard_crew_available(record,id):
			continue
		var at: Vector3 = w.camp.aim_at(id)
		if not at.is_finite():
			continue
		var distance: float = w.game.player.global_position.distance_squared_to(at)
		if distance<nearest:
			nearest = distance
			best = id
	return best


func unheard_crew_available(record: ConvoyState,id: String) -> bool:
	if id not in ConvoyState.CREW or id in record.heard:
		return false
	var actor: Node3D = w.camp.people.get(id) as Node3D
	return is_instance_valid(actor) and actor.is_inside_tree() and actor.is_visible_in_tree() and w.camp.usable(id) and w.camp.aim_at(id).is_finite()


func _draw() -> void:
	palette()
	var record: ConvoyState = w.game.convoy
	var physical := Handset.units(get_window())
	if size.x<=0. or size.y<=0.:
		return
	if physical.x<=0. or physical.y<=0.:
		physical = size
	var hits: Array[Rect2] = []
	if Front.touch and is_instance_valid(w.game.front):
		hits = Layout.controls(self,w.game.front.thumbs)
	layout.begin(size,physical,hits)
	if record.day==1:
		var center := size*.5
		draw_circle(center,4.*layout.unit,Color(BLACK,.8),true,-1,true)
		draw_circle(center,2.4*layout.unit,IVORY if not action else gold,true,-1,true)
		layout.blocked.append(Rect2(center-Vector2.ONE*7.*layout.unit,Vector2.ONE*14.*layout.unit))
	else:
		layout.reserve_field_hud(self,w.game.hud)
	var recovery := not fault.is_empty() and _checkpoint_fault(physical)
	var focused: String = action if record.day==1 else w.game.hud.action
	# Speaking to the route sponsor at camp does not reach their destination.
	var other := ConvoyState.other_lead_id(pin)
	var independent := record.can_follow_other_lead(other)
	var local := not independent and (record.day==1 or pin!=record.route)
	var reached := local and not focused.is_empty() and pin!="" and focused==Posts.action(pin,record.active())
	var goal := guidance_hint if appearance<=0. or record.tracked else ""
	if record.day>1 and position_3d.is_finite():
		goal = Cast.CLAIMS[other][1] if independent else Cast.CLAIMS[pin][1] if not local and pin in ConvoyState.CREW else Posts.label(pin)
	# The record confirms a new pin for a few seconds. Attach that feedback
	# to the objective, keeping the original notice when guidance is disabled.
	var confirmation := ""
	if goal and pin and left>0. and pin==record.tracked:
		if report=="Tracking   /   "+Posts.label(pin):
			confirmation = "Tracking"
		elif report=="On the road    /    "+goal:
			confirmation = "On the road"
		elif independent and report=="Exploring   /   "+goal:
			confirmation = "Exploring"
	_feedback(record,reached,recovery,not confirmation.is_empty())
	if not reached:
		if confirmation:
			goal = confirmation+"   /   "+goal
		if position_3d.is_finite():
			_marker(goal)
		if goal and not layout.cards.has("bearing") and (record.day==1 or confirmation or route_blocked):
			_guide(goal)
	if saved_left>0. and not fault:
		layout.add("save","Saved",size*Vector2(.5,.90),23+2*int(Prefs.options.text))
	for id in layout.cards:
		_draw_card(id,layout.cards[id])
	if fade:
		draw_rect(Rect2(Vector2.ZERO,size),Color(.02,.018,.013,fade))


func _feedback(record: ConvoyState, reached: bool, recovery: bool, confirming: bool) -> void:
	var portrait := Front.touch and size.x<size.y
	var step := int(Prefs.options.text)
	var message := report if left>0. else ""
	if record.day==1:
		if not message and w.game.ttl>0:
			message = w.game.message
		if action:
			var parts := Layout.prompt(action,Front.touch,pad)
			var where := Vector2(.5,.36 if portrait else .72)
			layout.add("action",Layout.compact(parts[1]),size*where,25+3*step,parts[0])
		if record.active():
			var water: int = w.ledger.days("water")
			var food: int = w.ledger.days("food")
			low = water<2 or food<2
			var stock := "Water %dd%s   /   Food %dd%s" % [water," low" if water<2 else "",food," low" if food<2 else ""]
			layout.add("stock",stock,size*Vector2(.5,.235) if portrait else Vector2(0.,size.y-45.),20+2*step)
			if not Front.touch:
				layout.add("log",("View" if pad else "Tab")+"    TX-77",size-Vector2(90,45),20+2*step)
		elif not action and appearance>0. and not message:
			var hint := "Left thumb walks / right thumb looks" if Front.touch else "L    Walk       R    Look" if pad else "W A S D    Walk        Mouse    Look"
			layout.add("move",hint,size*Vector2(.5,.9),22+2*step)
	# A persistent warning already gives the reason and a way to recover.
	if recovery and message=="Can’t save right now.":
		message = ""
	if message and message!=action and not confirming:
		layout.add("notice",Layout.compact(Thumbs.plain(message)),size*Vector2(.5,.30 if portrait else .90),23+2*step)
	if record.day==1 and not reached and not (record.tracked and guidance_hint) and (not record.active() or appearance>0.):
		_heading(record)


func _draw_card(id: String, card: Dictionary) -> void:
	var ink_color := ALERT if id=="warning" or (id=="stock" and low) else gold if id=="log" else IVORY
	var strong: bool = id=="action"
	box(card.rect,Color("080a09fa") if contrast else Color("080a09e8"),4,Color(RIM,.46 if strong else .22),1)
	if strong:
		box(card.key,gold,3)
		ink(card.key,card.cap,LABEL,roundi(22.*layout.unit),BLACK,1)
	if card.side:
		var offset: float = card.side*(card.rect.size.x*.5-18.*layout.unit)
		_arrow(card.rect.get_center()+Vector2.RIGHT*offset,card.side)
	var origin: Vector2 = card.label.position+Vector2.DOWN*BODY.get_ascent(card.px)
	draw_multiline_string(BODY,origin,card.words,HORIZONTAL_ALIGNMENT_CENTER,card.label.size.x,card.px,-1,ink_color,Layout.BREAKS)


static func checkpoint_fault_bounds(viewport_size: Vector2, physical_size := Vector2.ZERO, blocked: Array[Rect2] = []) -> Rect2:
	return Layout.checkpoint_fault_bounds(viewport_size,physical_size,blocked)


func _checkpoint_fault(physical: Vector2) -> bool:
	var rect := layout.reserve_warning(physical,fault,23+2*int(Prefs.options.text))
	if not rect.has_area():
		return layout.cards.has("warning")
	var ratio := size/physical
	var padding := 12.*ratio.x
	var font_size := maxi(12,roundi(22.*ratio.y))
	box(rect,Color("080a09fa") if contrast else Color("080a09de"),maxi(4,roundi(4.*ratio.y)),Color(ALERT,.65),maxi(1,roundi(ratio.y)))
	var lines := fault.split("\n",false)
	var row_height := rect.size.y/maxf(1.,float(lines.size()))
	for i in lines.size():
		ink(Rect2(rect.position+Vector2(padding,i*row_height),Vector2(rect.size.x-padding*2.,row_height)),lines[i],BODY,font_size,ALERT,1)
	return true


static func tracked_goal(id: String, fixed: Array) -> String:
	if id=="fire":
		return "Return to the campfire"
	if id in Posts.FINDS:
		return "Salvage "+Posts.label(id).to_lower()
	if id=="truck" and id in fixed:
		return "Locate the convoy truck"
	return Posts.action(id,true)


func _heading(record: ConvoyState) -> void:
	var p := Vector2(36,30)
	var alpha := smoothstep(.0,.413,appearance) if record.active() and not Prefs.options.motion else 1.
	var h := Color("131713e8") if contrast else Color("10130fe0")
	var label := "Meet Mara by the fire"
	var detail := "BRAZOS BONEYARD   /   11:35 PM"
	if record.active():
		detail = "FIRST WATCH   /   "+record.profile.company.to_upper()
		label = "Listen to your crew"
		if guidance_hint:
			label = guidance_hint
		elif record.route:
			label = "Return to the fire when ready"
		elif record.heard:
			label = "Choose a route on the TX-77"
	var width := maxf(366.,type_size(TYPE,detail,17).x+46)
	var rect := Rect2(p-Vector2(18,17),Vector2(width+94,97))
	if Front.touch or not layout.clear_of_controls(rect) or rect.end.x>size.x:
		_guide(label,detail)
		return
	layout.blocked.append(rect)
	ramp(rect,Color(h,h.a*alpha),Color(h,0),true)
	draw_rect(Rect2(p.x-6,p.y+1,3,59),Color(gold,alpha))
	ink(Rect2(p+Vector2(12,-3),Vector2(width,28)),detail,TYPE,17,Color(gold,alpha),0,true)
	ink(Rect2(p+Vector2(12,18),Vector2(width,49)),label,LABEL,31,Color(BONE,alpha),0,true)


func _guide(label: String, detail := "") -> void:
	var at := size*Vector2(.5,.16) if Front.touch and size.x<size.y else Vector2(0.,44.)
	if detail:
		layout.add("guide",detail+"\n"+label,at,21+2*int(Prefs.options.text))
	if not layout.cards.has("guide"):
		layout.add("guide",label,at,23+2*int(Prefs.options.text))


func _marker(goal: String) -> void:
	var cam: Camera3D = w.game.player.camera
	var at := cam.to_local(position_3d)
	var far := Vector2(at.x,at.z).length()
	if far<(0.73 if turning else 2.29) or at.length_squared()<.001:
		return
	var projected := Vector2.INF if cam.is_position_behind(position_3d) else cam.unproject_position(position_3d)
	var sign_x := signf(at.x) if absf(at.x)>.001 else 1.
	var on_side := projected.x<108 or projected.x>size.x-108
	var edge := maxf(47.,22.*layout.unit)
	var p := Vector2(edge if sign_x<0. else size.x-edge,size.y*.472)
	if not on_side:
		p = projected
		p.y = clampf(p.y,191.,size.y*.529)
		if Prefs.options.motion:
			p.y = size.y*.411
		elif absf(p.x-size.x*.5)<92:
			p.y = minf(p.y,size.y*.411)
	var meters := "%d\u00a0m" % roundi(maxf(far,remaining))
	var tag := (goal+"   " if goal else "")+("Bearing only" if directional_only else meters)
	if turning and not on_side:
		tag = "›   " + tag
	var unit := layout.unit
	var side := sign_x if on_side else .0
	layout.add("bearing",tag,p if on_side else p-Vector2.DOWN*21.*unit,21+2*int(Prefs.options.text),"",side)
	if layout.cards.has("bearing"):
		if on_side:
			return
		p.y = layout.cards.bearing.rect.end.y+14.*unit
	else:
		var arrow_box := layout.place(Vector2.ONE*28.*unit,p,true)
		if not arrow_box.has_area():
			return
		p = arrow_box.get_center()
		layout.blocked.append(arrow_box)
	_arrow(p,side)


func _arrow(p: Vector2, side: float) -> void:
	var unit := layout.unit
	var arrow := PackedVector2Array()
	var theta := -.5*PI*side
	for vertex in [Vector2(-9,-5),Vector2(0,3),Vector2(9,-5)]:
		arrow.append(p+vertex.rotated(theta)*unit)
	draw_polyline(arrow,BLACK,8.*unit,true)
	draw_polyline(arrow,gold,4.*unit,true)
