extends "res://first_watch/ui/panel.gd"

# All marks on the survey are projections of the actual camp posts. The
# player triangle and the compass work even when the HUD guide is disabled.
const Posts = preload("res://first_watch/story/posts.gd")
const Cast = preload("res://first_watch/story/roster.gd")
const Crew = ConvoyState.CREW
const Flag = preload("res://first_watch/ui/colors.gd")
const SECTOR := Vector2(-5.57,-18.456)
var w
var state: ConvoyState
var ledger: CampLedger
var marked := ""
var selected := ""
var area := Rect2()
var scope := .0
var center := Vector2.ZERO


func project(world: Vector3) -> Vector2:
	return center+(Vector2(world.x,world.z)-SECTOR)*scope


func _vehicle(id: String, half: Vector2) -> void:
	var data = w.camp.posts[id]
	var at := project(w.camp.xy(id))
	var angle := -deg_to_rad(data[2])
	var dimmer := Color(dim,.42)
	var edge := PackedVector2Array()
	for p in [Vector2(-1,-1),Vector2(1,-1),Vector2(1,1),Vector2(-1,1)]:
		edge.append(at+(p*half*scope).rotated(angle))
	draw_colored_polygon(edge,Color(dim,.104))
	edge.append(edge[0])
	draw_polyline(edge,dimmer,2,true)
	draw_line(edge[0],edge[2],dimmer,1.2,true)
	draw_line(edge[1],edge[3],dimmer,1.2,true)


func _train() -> void:
	var loco := Rect2(project(Vector3(.38,0,-22.71)),Vector2(2.4,13.62)*scope)
	var tanker := Rect2(project(Vector3(1.06,0,-29.66)),Vector2(2.58,5.74)*scope)
	for part in [loco,tanker]:
		draw_rect(part,Color(lime,.086))
		draw_rect(part,Color(dim,.515),false,1.5)
		for edge in [part.position.y,part.end.y]:
			var p := Vector2(part.get_center().x,edge)
			draw_line(p-Vector2(4,0),p+Vector2(4,0),dim,3.)
	ink(loco,"6",CRT,22,lime,1)


func survey(r: Rect2) -> void:
	scope = minf(r.size.x/34.,r.size.y/24.)
	center = r.get_center()
	var fine := Color(dim,.107)
	for i in range(-8,9):
		var x := center.x+scope*2.*i
		draw_line(Vector2(x,r.position.y),Vector2(x,r.end.y),fine)
	for i in range(-5,6):
		var y := center.y+scope*2.*i
		draw_line(Vector2(r.position.x,y),Vector2(r.end.x,y),fine)
	var rail := Color(dim,.26)
	for i in [-1.,1.]:
		var y: float = center.y+scope*(9.1+i*.63)
		draw_line(Vector2(r.position.x,y),Vector2(r.end.x,y),rail,2)
	for j in range(-15,16):
		var at := center+Vector2(j,9.1)*scope
		draw_line(at-Vector2.UP*scope,at+Vector2.UP*scope,rail,1.4)
	_train()
	if not w.camp.packed:
		_vehicle("tent",Vector2(1.69,1.77))
	if "truck" not in state.fixed:
		_vehicle("truck",Vector2(1.3,2.69))
	_vehicle("pickup",Vector2(.94,2.11))
	_vehicle("outrider",Vector2(.98,2.24))
	var north := r.position+Vector2(22,26)
	ink(Rect2(north-Vector2(21,19),Vector2(42,30)),"N",TYPE,19,dim,1)
	draw_line(north+Vector2(0,9),north+Vector2(0,31),dim,2.)
	draw_line(north+Vector2(0,9),north+Vector2(-4,19),dim,2.)
	var eye := project(w.game.player.global_position)
	for id in w.book.posts:
		if id in ["tent","colors"] or not w.camp.usable(id):
			continue
		var p := project(w.camp.xy(id))
		var tint := gold if id in [selected,marked] else lime if id in Crew else dim
		var hot: bool = id==selected
		if hot or id==marked:
			draw_circle(p,12 if not hot else 15,Color(BLACK,.88))
			draw_circle(p,12 if not hot else 15,tint,false,2,true)
		if id=="fire":
			star(p,11,tint)
		elif id in Crew:
			draw_circle(p,7,tint,true,-1,true)
			if id in state.heard:
				draw_circle(p,4,screen,true,-1,true)
		elif id in Posts.JOBS:
			draw_rect(Rect2(p-Vector2.ONE*5,Vector2.ONE*10),tint,false,2.)
		else:
			draw_circle(p,3.5,tint,true,-1,true)
		target("map:"+id,Rect2(p-Vector2.ONE*12,Vector2.ONE*24),false)
	if selected in w.book.posts and r.has_point(eye):
		var path: PackedVector2Array = w.trail.route(selected)
		for i in range(1,path.size()):
			var start := center+(path[i-1]-SECTOR)*scope
			var end := center+(path[i]-SECTOR)*scope
			draw_dashed_line(start,end,Color(gold,.77),2.,6.)
	if r.has_point(eye):
		var aim: Vector3 = -w.game.player.camera.global_basis.z
		var dir := Vector2(aim.x,aim.z).normalized()
		var left := dir.orthogonal()
		var pointer := PackedVector2Array([eye+dir*14,eye-dir*10-left*8,eye-dir*6,eye-dir*10+left*8])
		draw_colored_polygon(pointer,IVORY)
		pointer.append(pointer[0])
		draw_polyline(pointer,BLACK,1.5,true)


func pair(p: Vector2, wid: float, a: String, b: String, off := false) -> void:
	ink(Rect2(p,Vector2(wid*.48,40)),a,BODY,24,dim)
	ink(Rect2(p+Vector2(wid*.48,0),Vector2(wid*.52,40)),b,CRT,21,ALERT if off else lime,2)


func header(p: Vector2, wid: float, label: String, tint: Color) -> void:
	ink(Rect2(p,Vector2(wid,41)),label.to_upper(),CRT,25,tint)
	draw_rect(Rect2(p+Vector2(0,48),Vector2(wid,1)),Color(tint,.57))


func overview(r: Rect2) -> void:
	var p := r.position+Vector2(23,13)
	header(p,r.size.x-46,"Brazos Boneyard",lime)
	survey(r.grow_individual(-26,-76,-26,-72))
	var y := r.end.y-68
	var label := Posts.label(selected)
	if label.is_empty():
		label = "Brazos Boneyard"
	ink(Rect2(p.x,y,r.size.x-46,29),label,TYPE,20,gold)
	ink(Rect2(p.x,y+29,r.size.x-46,27),"●   Crew        □   Works        •   Salvage        ★   Fire",BODY,19,dim)


func quote(r: Rect2) -> void:
	var p := r.position+Vector2(24,13)
	var wid := r.size.x-48.
	var note: Dictionary = w.book.leads[selected]
	var clue: Array = Cast.CLAIMS[selected]
	var found := selected in state.heard
	var independent := state.can_follow_other_lead(selected)
	header(p,wid,clue[0] if found or independent else Crew[selected].name,lime)
	if not found and not independent:
		ink(Rect2(p+Vector2(0,60),Vector2(wid,44)),Crew[selected].role,LABEL,30,gold)
		paragraph(Rect2(p+Vector2(0,112),Vector2(wid,108)),Cast.PITCH[selected],BODY,26,BONE)
		var location := "Ask for their lead tonight." if state.first_night() else "This lead went cold at dawn."
		ink(Rect2(p+Vector2(0,264),Vector2(wid,38)),location,BODY,25,dim)
		return
	ink(Rect2(p+Vector2(0,65),Vector2(wid,42)),clue[1],LABEL,31,gold)
	ink(Rect2(p+Vector2(0,110),Vector2(wid,31)),clue[2].to_upper()+"    /    "+clue[3].to_upper(),TYPE,18,dim)
	var copy: String = note.arrival if state.visited and state.route==selected else note.pitch if found else Cast.PITCH[selected]
	paragraph(Rect2(p+Vector2(0,156),Vector2(wid,141)),copy,BODY,25,BONE)
	var brief := "INDEPENDENT LEAD / BEARING ONLY" if independent else "NEXT RUN CARGO" if selected==state.route else "PLANNED CARGO" if state.first_night() else "ROUTE NOT CHOSEN"
	ink(Rect2(p+Vector2(0,326),Vector2(wid,33)),brief,TYPE,18,dim)
	ink(Rect2(p+Vector2(0,360),Vector2(wid,42)),_route_cargo(selected),BODY,25,lime)


func _route_cargo(id: String) -> String:
	if state.can_follow_other_lead(id):
		var place: String = Crew[id].place
		return "Beacon recorded / No supply change" if place in w.game.progress.beacons else "Explore / No supply change"
	if state.day>1 and id!=state.route:
		return "Route not chosen at dawn."
	var cargo := ledger.haul_for(id)
	return CampLedger.describe(cargo).replace("   /   "," / ") if cargo else "Repair the truck for another run."


func order(r: Rect2) -> void:
	var p := r.position+Vector2(24,13)
	var wid := r.size.x-48.
	header(p,wid,Posts.label(selected),lime)
	paragraph(Rect2(p+Vector2(0,70),Vector2(wid,126)),Posts.JOBS[selected][2],BODY,24,BONE)
	var at := 204.
	var quoted := ledger.cost_for(selected)
	for key in quoted:
		var held := ledger.count(key)
		var cost: int = quoted[key]
		pair(p+Vector2(0,at),wid,CampLedger.NAMES[key].capitalize(),"%d / %d" % [held,cost],held<cost)
		at += 42.
	var need: String = ledger.requirement(selected)
	var ready := "Ready to wake Randy on site" if selected=="randy" else "Ready to build on site"
	if not ledger.aid_savings(selected).is_empty() and selected not in state.fixed:
		ready = "Faction aid included · Ready on site"
	ink(Rect2(p+Vector2(0,363),Vector2(wid,39)),need if need else ready,BODY,24,gold if need else lime)


func rations(r: Rect2) -> void:
	var p := r.position+Vector2(24,13)
	var wid := r.size.x-48.
	header(p,wid,"Stores    /    7 people",lime)
	for i in 2:
		var key: String = ["water","food"][i]
		var days := ledger.days(key)
		pair(p+Vector2(0,58+i*46),wid,key.capitalize()+"   "+str(ledger.count(key)),"%d days" % days,days<2)
	for i in 4:
		var key: String = ["metal_scrap","wood_scrap","rubber","circuitry"][i]
		var pos := p+Vector2((i%2)*(wid*.5+8),158.+(i/2)*42.)
		pair(pos,wid*.5-21,CampLedger.NAMES[key].capitalize(),str(ledger.count(key)))
	pair(p+Vector2(0,242),wid,"Fuel",str(state.fuel)+" L")
	draw_rect(Rect2(p+Vector2(0,297),Vector2(wid,1)),Color(dim,.42))
	var taken := selected in state.found
	var copy: String = "Already collected." if taken else Posts.CLUES[selected]
	ink(Rect2(p+Vector2(0,305),Vector2(wid,33)),copy,BODY,23,gold)
	ink(Rect2(p+Vector2(0,350),Vector2(wid,46)),CampLedger.describe(ConvoyState.FINDS[selected]),BODY,24,dim if taken else lime)


func profile(r: Rect2, company: bool) -> void:
	var p := r.position+Vector2(24,13)
	var wid := r.size.x-48.
	var who := state.profile
	var job: Dictionary = ConvoyState.JOBS[who.job]
	header(p,wid,who.company if company else who.name,lime)
	if company:
		var flag := Rect2(p+Vector2((wid-206)*.5,65),Vector2(206,126))
		Flag.paint(self,flag,who)
		pair(p+Vector2(0,200),wid,"Origin",ConvoyState.ORIGINS[who.origin].title)
		pair(p+Vector2(0,241),wid,"Aspiration",ConvoyState.AIMS[who.aim].title)
		pair(p+Vector2(0,282),wid,"Right hand",Crew[who.deputy].name)
		paragraph(Rect2(p+Vector2(0,337),Vector2(wid,80)),Crew[who.deputy].effect,BODY,23,dim)
	else:
		var info := [["Class",job.title],["Weapon",w.game.weapon.name],["Armor",job.armor],
			["Health","%d / %d" % [w.game.hp,w.game.progress.max_hp()]],["Caps",str(ledger.count("caps"))]]
		for i in info.size():
			pair(p+Vector2(0,62+i*45.),wid,info[i][0],info[i][1])
		paragraph(Rect2(p+Vector2(0,315),Vector2(wid,89)),job.effect,BODY,23,dim)
