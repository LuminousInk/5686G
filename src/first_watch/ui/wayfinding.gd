extends "res://first_watch/ui/display.gd"

# Quiet space at eye level. The prompt describes the verb under the reticle,
# an optional single bearing guides a player who asks where to find something.
const Posts = preload("res://first_watch/story/posts.gd")
const Cast = preload("res://first_watch/story/roster.gd")
var w
var appearance := .0
var report := ""
var left := .0
var action := ""
var turning := false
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
	report = text
	left = seconds
	queue_redraw()


func update(delta: float) -> void:
	var game = w.game
	var record: ConvoyState = game.convoy
	appearance = maxf(.0,appearance-delta)
	left = maxf(.0,left-delta)
	action = game.focus() if record.day==1 and not game.car.driving else ""
	turning = false
	remaining = .0
	pin = record.tracked if record.active() else "ticket"
	guidance_hint = ""
	# Optional guidance only: the signed convoy has no tracked marker until the
	# player chooses one. Offer the actual authored lead, never write a route.
	if record.first_night() and Prefs.options.guidance:
		if record.tracked:
			guidance_hint = tracked_goal(record.tracked,record.fixed)
		elif record.route:
			pin = "fire"
			guidance_hint = "Return to the fire when ready"
		elif "breaker" in record.found and not w.ledger.requirement("randy") and w.camp.usable("randy"):
			pin = "randy"
			guidance_hint = tracked_goal(pin,record.fixed)
		elif record.heard.is_empty() and record.profile.deputy in ConvoyState.CREW and w.camp.usable(record.profile.deputy):
			pin = record.profile.deputy
			guidance_hint = "Speak to "+ConvoyState.CREW[pin].name
		elif not record.heard.is_empty():
			guidance_hint = "Choose a route on the TX-77"
	if position_3d.is_finite():
		position_3d = Vector3.INF
	if pin and Prefs.options.guidance and not game.car.driving:
		if record.day>1 and pin==record.route:
			position_3d = w.destination()
		elif pin=="truck" and w.camp.truck_locatable():
			# The repaired truck is no longer a camp work order. This is a
			# direct bearing to its actual moving body, not a surveyed route.
			position_3d = w.camp.aim_at(pin)+Vector3.UP*.63
		elif w.camp.usable(pin):
			position_3d = w.camp.aim_at(pin)
			position_3d.y += 1. if pin in ConvoyState.CREW else .63
			var path: PackedVector2Array = w.trail.route(pin)
			for i in range(1,path.size()):
				remaining += path[i-1].distance_to(path[i])
				if not turning and i<path.size()-1 and path[i].distance_to(path[0])>.83:
					turning = true
					position_3d = Vector3(path[i].x,1.18,path[i].y)
	queue_redraw()


func _draw() -> void:
	palette()
	var record: ConvoyState = w.game.convoy
	var first := record.day==1
	var warning := _checkpoint_fault_rect() if fault else Rect2()
	if first:
		var center := size*.5
		draw_circle(center,4.,Color(BLACK,.8),true,-1,true)
		draw_circle(center,2.4,IVORY if not action else gold,true,-1,true)
		if action:
			_prompt(center)
		# A persistent save warning outranks only a redundant overlapping guide.
		var guide_overlapped := _portrait_touch() and warning.intersects(Rect2(14.,size.y*.155,size.x-28.,60.))
		if not guide_overlapped:
			if not record.active() or appearance>.0:
				_heading(record)
			elif guidance_hint:
				_guidance_chip()
		if record.active():
			_stocks()
		elif not action and appearance>.0:
			var hint := "Left thumb walks / right thumb looks" if Front.touch else "L    Walk       R    Look" if pad else "W A S D    Walk        Mouse    Look"
			_badge(Rect2(center.x-168,size.y-99,336,43),hint,22,IVORY)
		if not left and w.game.ttl>0:
			_toast(w.game.message)
	if position_3d.is_finite():
		_marker()
	if warning.has_area():
		_checkpoint_fault(warning)
	if left>0 and report:
		_toast(report)
	if fade:
		draw_rect(Rect2(Vector2.ZERO,size),Color(.02,.018,.013,fade))



# Keep a two-line persistent save recovery message inside the actual viewport.
# Compact landscape uses the strip between the heading and reticle; portrait
# uses the top strip above its guidance and supply cards.
static func checkpoint_fault_bounds(viewport_size: Vector2, physical_size := Vector2.ZERO, blocked: Array[Rect2] = []) -> Rect2:
	if viewport_size.x<=0. or viewport_size.y<=0.:
		return Rect2()
	# canvas_items stretching gives a small phone a larger logical viewport.
	# Design this warning in actual screen pixels, then convert to local units.
	var physical := physical_size if physical_size.x>0. and physical_size.y>0. else viewport_size
	var ratio := viewport_size/physical
	var margin := 14.
	var width := maxf(0.,minf(412.,physical.x-margin*2.))
	var height := maxf(0.,minf(52.,physical.y-margin*2.))
	var y := margin
	if physical.x<820. and physical.x>=physical.y:
		y = minf(96.,maxf(margin,physical.y-height-margin))
	# Prefer the first completely free physical strip; never cover a live touch hit area.
	var candidates: Array[float] = [y]
	for hit in blocked:
		candidates.append(maxf(y,hit.end.y+5.))
	candidates.sort()
	for top in candidates:
		var candidate_rect := Rect2(physical.x-width-margin,top,width,height)
		if not Rect2(Vector2.ZERO,physical).encloses(candidate_rect):
			continue
		if not blocked.any(func(hit:Rect2):return hit.intersects(candidate_rect)):
			return Rect2(candidate_rect.position*ratio,candidate_rect.size*ratio)
	return Rect2()


func _checkpoint_physical_size() -> Vector2:
	var physical := Vector2(get_window().size)
	return physical if physical.x>0. and physical.y>0. else size


func _checkpoint_fault_rect() -> Rect2:
	var physical := _checkpoint_physical_size()
	if size.x<=0. or size.y<=0.:
		return Rect2()
	var ratio := physical/size
	var blocked: Array[Rect2] = []
	if Front.touch and is_instance_valid(w.game.front.thumbs) and w.game.front.thumbs.visible:
		var thumbs = w.game.front.thumbs
		var to_local: Transform2D = get_global_transform_with_canvas().affine_inverse()*thumbs.get_global_transform_with_canvas()
		for pad in thumbs.pads:
			var radius:float = pad.r*1.18
			var local:Rect2 = to_local*Rect2(pad.at-Vector2.ONE*radius,Vector2.ONE*radius*2.)
			blocked.append(Rect2(local.position*ratio,local.size*ratio))
	# Preserve live first-night supplies, reticle and prompt. Heading/guidance
	# alone may temporarily yield when its actual rectangle overlaps the warning.
	if w.game.convoy.day==1:
		var reticle := Rect2(size*.5-Vector2(7,7),Vector2(14,14))
		blocked.append(Rect2(reticle.position*ratio,reticle.size*ratio))
		if _portrait_touch() and w.game.convoy.active():
			var stock := Rect2(14.,size.y*.235,size.x-28.,38.)
			blocked.append(Rect2(stock.position*ratio,stock.size*ratio))
		if _portrait_touch() and action:
			var prompt := Rect2(14.,size.y*.365,size.x-28.,56.)
			blocked.append(Rect2(prompt.position*ratio,prompt.size*ratio))
	return checkpoint_fault_bounds(size,physical,blocked)


func _checkpoint_fault(rect: Rect2) -> void:
	var physical := _checkpoint_physical_size()
	var ratio := size/physical
	var padding := 12.*ratio.x
	var font_size := maxi(12,roundi(22.*ratio.y))
	box(rect,Color("080a09fa") if contrast else Color("080a09de"),maxi(4,roundi(4.*ratio.y)),Color(ALERT,.65),maxi(1,roundi(ratio.y)))
	var lines := fault.split("\n",false)
	var row_height := rect.size.y/maxf(1.,float(lines.size()))
	for i in lines.size():
		ink(Rect2(rect.position+Vector2(padding,i*row_height),Vector2(rect.size.x-padding*2.,row_height)),lines[i],BODY,font_size,ALERT,1)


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
	var alpha := smoothstep(.0,.413,appearance) if record.active() else 1.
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
	if _portrait_touch():
		var rect := Rect2(14.,size.y*.155,size.x-28.,60.)
		box(rect,Color("10130fea"),5,Color(gold,.44),1)
		ink(Rect2(rect.position+Vector2(10.,2.),Vector2(rect.size.x-20.,23.)),detail,TYPE,15,Color(gold,alpha),0,true)
		ink(Rect2(rect.position+Vector2(10.,24.),Vector2(rect.size.x-20.,33.)),label,LABEL,25,Color(BONE,alpha),0,true)
		return
	var width := maxf(366.,type_size(TYPE,detail,17).x+46)
	ramp(Rect2(p-Vector2(18,17),Vector2(width+94,97)),Color(h,h.a*alpha),Color(h,0),true)
	draw_rect(Rect2(p.x-6,p.y+1,3,59),Color(gold,alpha))
	ink(Rect2(p+Vector2(12,-3),Vector2(width,28)),detail,TYPE,17,Color(gold,alpha),0,true)
	ink(Rect2(p+Vector2(12,18),Vector2(width,49)),label,LABEL,31,Color(BONE,alpha),0,true)


func _portrait_touch() -> bool:
	return Front.touch and size.x<size.y


func _guidance_chip() -> void:
	var width := minf(maxf(220.,type_size(BODY,guidance_hint,21).x+28.),size.x-28.)
	var p := Vector2(14.,size.y*.155) if _portrait_touch() else Vector2(30.,24.)
	_badge(Rect2(p,Vector2(width,40.)),guidance_hint,21,IVORY)


func _badge(r: Rect2, text: String, px: int, tint: Color) -> void:
	box(r,Color("080a09fa") if contrast else Color("080a09de"),4,Color(RIM,.22),1)
	ink(r.grow_individual(-12,0,-12,0),text,BODY,px,tint,1)


func _toast(text: String) -> void:
	if _portrait_touch():
		_badge(Rect2(14.,size.y*.30,size.x-28.,48.),text,21,IVORY)
		return
	var wid := clampf(type_size(BODY,text,24).x+56,300.,maxf(300.,size.x-310))
	_badge(Rect2((size.x-wid)*.5,size.y-94,wid,46),text,24,IVORY)


func _prompt(center: Vector2) -> void:
	var label := action
	if _portrait_touch():
		var r := Rect2(14.,size.y*.365,size.x-28.,56.)
		box(r,Color("0b0e0bee"),5,Color(RIM,.46),1)
		var cap := Rect2(r.position+Vector2(8.,8.),Vector2(64.,40.))
		box(cap,gold,3)
		ink(cap,"TALK" if label.begins_with("Talk") else "TAKE" if label.begins_with("Collect") or label.begins_with("Loot") else "USE",LABEL,19,BLACK,1)
		paragraph(Rect2(r.position+Vector2(82.,7.),Vector2(r.size.x-90.,46.)),label,BODY,18,BONE)
		return
	var px: int = 25+Prefs.options.text*3
	var width := minf(type_size(BODY,label,px).x+87,size.x-180.)
	var p := Vector2(center.x-width*.5,size.y*.72)
	box(Rect2(p,Vector2(width,50.)),Color("0b0e0bee"),5,Color(RIM,.46),1)
	var cap := Rect2(p+Vector2(9,8),Vector2(40,34))
	box(cap,gold,3)
	ink(cap,"USE" if Front.touch else "A" if pad else "E",LABEL,19 if Front.touch else 23,BLACK,1)
	ink(Rect2(p+Vector2(63,0),Vector2(width-74,50)),label,BODY,px,BONE)


func _marker() -> void:
	var cam: Camera3D = w.game.player.camera
	var at := cam.to_local(position_3d)
	var px := size.x*.5
	var far := Vector2(at.x,at.z).length()
	if far<(0.73 if turning else 2.29) or at.length_squared()<.001:
		return
	var label := Posts.label(pin)
	if w.game.convoy.day>1 and pin in ConvoyState.CREW:
		label = Cast.CLAIMS[pin][1]
	var visible_pin := not cam.is_position_behind(position_3d)
	if visible_pin:
		px = cam.unproject_position(position_3d).x
	var sign_x := signf(at.x) if absf(at.x)>.001 else 1.
	var on_side := not visible_pin or px<108 or px>size.x-108
	var p := Vector2(47. if sign_x<0. else size.x-47.,size.y*.472)
	if not on_side:
		p = cam.unproject_position(position_3d)
		p.y = clampf(p.y,191.,size.y*.529)
		if absf(p.x-size.x*.5)<92:
			p.y = minf(p.y,size.y*.411)
	else:
		px = 137. if sign_x<.0 else size.x-137.
	var arrow := PackedVector2Array()
	var theta := -.5*PI*sign_x if on_side else .0
	for vertex in [Vector2(-9,-5),Vector2(0,3),Vector2(9,-5)]:
		arrow.append(p+vertex.rotated(theta))
	draw_polyline(arrow,BLACK,8.,true)
	draw_polyline(arrow,gold,4.,true)
	var tag := "%s   %d m" % [label,roundi(maxf(far,remaining))]
	if turning:
		tag = "›   " + tag
	var wid := clampf(type_size(BODY,tag,21).x+29,102,241)
	_badge(_bearing_label_rect(px,p,wid),tag,21,IVORY)


func _bearing_label_rect(px: float, anchor: Vector2, width: float) -> Rect2:
	var rect := Rect2(clampf(px-width*.5,20.,size.x-width-20.),anchor.y-49.,width,34.)
	# Keep the actual bearing label clear of the reflowed portrait action prompt.
	# The arrow still points to its existing target; the label only shifts below it.
	var prompt := Rect2(14.,size.y*.365,size.x-28.,56.)
	if _portrait_touch() and not action.is_empty() and rect.intersects(prompt):
		rect.position.y = maxf(anchor.y+14.,prompt.end.y+8.)
	return rect


func _stocks() -> void:
	var p := Vector2(30,size.y-64)
	var low: bool = w.ledger.days("water")<2 or w.ledger.days("food")<2
	var supplies := "%dd water    /    %dd food" % [w.ledger.days("water"),w.ledger.days("food")]
	if _portrait_touch():
		_badge(Rect2(14.,size.y*.235,size.x-28.,38.),supplies,19,ALERT if low else IVORY)
		return
	var area := Rect2(p,Vector2(258,39))
	box(area,Color("11140feb"),5)
	ink(area.grow_individual(-12,0,-12,0),supplies,TYPE,18,ALERT if low else IVORY,1)
	_badge(Rect2(size.x-193,p.y,162,39),("TX-77" if Front.touch else ("View" if pad else "Tab")+"    TX-77"),20,gold)
