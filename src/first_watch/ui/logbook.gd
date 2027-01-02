extends "res://first_watch/ui/survey.gd"

# The record is also the route selector. A marker can be moved without
# choosing a faction and a provisional destination stays editable until dawn.
const PAGES := ["Yard","Leads","Repairs","Supplies","Manifest"]
const CheckinPrefs := preload("res://first_watch/ui/preferences.gd")
# Short versions of the actual spoken pitches and motives, not extra
# promises or cargo. Keep the destination and real forecast separate.
const COMPACT_HEARD_LEADS := {
	"ticket":"Seek rubber, metal & fuel. Trace the ledger.",
	"vance":"Seek water, food & caps. Trace the blood list.",
	"pilar":"Seek fuel, tires & metal. Trace the tow chain.",
	"deacon":"Seek rounds, wood & metal. Trace the patrol.",
	"lyle":"Seek circuitry, metal & rubber. Trace the signal.",
	"nettie":"Seek food, water & wood. Ask about the girl."
}
var tab := 0
var entries := []
var list_offset := 0


func _ready() -> void:
	super()
	if OS.has_feature("mobile") or OS.get_environment("LONESTAR_TOUCH")!="" or (OS.has_feature("web") and OS.has_feature("owner_preview") and OS.has_feature("owner_web")):
		fit_authored()
	command.connect(_pick)
	highlighted.connect(_preview)
	hide()


func open(parent, page := 0) -> void:
	w = parent
	state = w.game.convoy
	ledger = w.ledger
	marked = state.tracked
	show()
	go(page)


func go(page: int) -> void:
	tab = posmod(page,PAGES.size())
	list_offset = 0
	var people := Crew.keys()
	entries = []
	match tab:
		0:
			entries = ["fire","chair"]
			for id in people:
				if w.camp.usable(id):
					entries.append(id)
		1: entries = people
		2: entries = Posts.JOBS.keys()
		3: entries = Posts.FINDS.keys()
	if not entries:
		selected = ""
		reset("field")
		return
	selected = marked if marked in entries else entries[0]
	if tab==1 and state.route:
		var other := ConvoyState.other_lead_id(marked)
		selected = other if state.can_follow_other_lead(other) else state.route
	reset(selected)


func _preview(id: String) -> void:
	var item := id.trim_prefix("map:")
	if item in entries or id.begins_with("map:"):
		selected = item


func _pick(id: String) -> void:
	if id in ["list_prev","list_next"]:
		list_offset = clampi(list_offset+(-1 if id=="list_prev" else 1),0,maxi(0,entries.size()-1))
		queue_redraw()
		return
	if id=="back":
		w.cue("close")
		w.back_out()
		return
	if id=="field":
		w.back_out()
		w.game.pad.open(0)
		w.game.hud.visible = true
		return
	if id.begins_with("tab:"):
		go(id.get_slice(":",1).to_int())
		w.cue("step")
		return
	if id.begins_with("map:") or id in entries:
		selected = id.trim_prefix("map:")
		queue_redraw()
		return
	if id!="commit":
		return
	if tab==4:
		crew_checkin()
		return
	if not selected:
		return
	if tab==1 and selected in state.heard and state.first_night():
		ledger.choose(selected)
		w.notice("Tomorrow    /    "+Cast.CLAIMS[selected][1])
		w.cue("plan")
		w.checkpoint()
	elif tab==1 and state.can_follow_other_lead(selected):
		var marker := ConvoyState.other_lead_marker(selected)
		if state.tracked==marker:
			state.tracked = ""
			w.notice("Marker cleared")
		elif w.other_lead_destination(selected).is_finite():
			state.tracked = marker
			w.notice("Exploring   /   "+Cast.CLAIMS[selected][1])
		else:
			w.cue("step")
			return
		w.cue("click")
	elif tab==1 and state.day>1 and selected==state.route:
		state.tracked = selected
		w.notice("On the road    /    "+Cast.CLAIMS[selected][1])
	elif w.camp.usable(selected) or _truck_marker_action():
		state.tracked = "" if selected==marked else selected
		w.notice("Tracking   /   "+Posts.label(selected) if state.tracked else "Marker cleared")
		w.cue("click")
	else:
		w.cue("step")
		return
	w.back_out()


# Explicit TX-77 read, never a simulated live radio call. The same signed
# manifest, shared stock, work flags and radio clue state are already
# maintained by the campaign even while the player is away.
func crew_checkin() -> void:
	if not state.active():
		return
	var deputy: String = Crew[state.profile.deputy].name
	var gate := "barricade ready" if "defense" in state.fixed else "barricade unfinished"
	var route := "No route marked"
	if Cast.CLAIMS.has(state.route):
		route = Cast.CLAIMS[state.route][1]+(" / reached" if state.visited else " / planned")
	var radio := "Radio: no relay"
	if w.game.story.has("mast_live"):
		radio = "Radio: yard mast live"
	elif w.game.story.has("has_crystal"):
		radio = "Radio: crystal ready"
	if w.game.story.has("inez_hillsboro_lead"):
		radio += " / Inez lead logged"
	elif w.game.story.has("inez_radio_lead"):
		radio += " / Inez clue logged"
	var body := "%s · %s. Local record, not a live call."%[deputy,gate]
	var numbers := "Day %d / %s\nWater %d · food %d · fuel %d L\n%s"%[state.day,route,ledger.count("water"),ledger.count("food"),state.fuel,radio]
	# This is the receiver switch only, never speech/static/music. Honor
	# actual receiver preference plus ordinary cue volume; no fallback beep.
	if CheckinPrefs.options.cues and float(GameSettings.book.get("radio_receiver",1.0))>0.0 and GameSettings.value("radio")>0.0 and is_instance_valid(w.game.score) and w.game.score.able("speaker.click"):
		w.game.score.bank.play("speaker.click",-6.0 if CheckinPrefs.options.cues==1 else 0.0)
	hide()
	w.note.open("crew_checkin","TX-77 / Local crew record","Crew check-in",body,numbers,{"back":"Close record"})


func handle(event: InputEvent) -> void:
	# Moving from a chosen row to the footer can cross other rows or map pins.
	if event is InputEventMouseMotion:
		var over := hit(event.position)
		if over in entries or over.begins_with("map:"):
			return
	if event is InputEventJoypadButton and event.pressed and event.button_index==JOY_BUTTON_BACK:
		activate("back")
	else:
		super(event)


func keypress(code: int, event: InputEvent) -> bool:
	if code==KEY_TAB:
		activate("back")
	elif code in [KEY_RIGHT,KEY_LEFT,KEY_D,KEY_A,KEY_Q] or using_pad and code==KEY_E:
		go(tab+(-1 if code in [KEY_LEFT,KEY_A,KEY_Q] else 1))
		feedback.emit("step")
	elif code in [KEY_I,KEY_Y]:
		activate("field")
	elif code in [KEY_E,KEY_ENTER,KEY_KP_ENTER,KEY_SPACE] and (cursor in entries or cursor.begins_with("map:")):
		activate("commit")
	else:
		return super(code,event)
	return true


func _draw() -> void:
	if compact_layout:
		_compact_logbook()
		return
	layout()
	var span := Vector2(1232,678)
	area = Rect2(((size-span)*.5).round(),span)
	var p := area.position
	draw_rect(Rect2(Vector2.ZERO,size),Color("080706e0"))
	casework(area)
	ink(Rect2(p+Vector2(34,17),Vector2(91,47)),"TX-77",LABEL,32,gold,0,true)
	for i in PAGES.size():
		var key := "tab:"+str(i)
		var r := Rect2(p+Vector2(150+211*i,20),Vector2(198,45))
		target(key,r.grow(3),false)
		var tile := relief(r,i==tab,i==tab or cursor==key)
		ink(tile,PAGES[i].to_upper(),LABEL,24,IVORY if tab==i else gold,1,true)
	var left := Rect2(p+Vector2(32,93),Vector2(487,460))
	var right := Rect2(p+Vector2(537,93),Vector2(661,460))
	glass(left)
	glass(right)
	if tab==4:
		profile(left,false)
		profile(right,true)
	else:
		_entries(left)
		match tab:
			0: overview(right)
			1: quote(right)
			2:
				if selected=="truck" and "truck" in state.fixed:
					_truck_location_detail(right)
				else:
					order(right)
			3: rations(right)
	scan(left)
	scan(right)
	_foot(p)


func _entries(r: Rect2) -> void:
	var intro := ["First watch" if state.first_night() else "Brazos","Faction leads","Work orders","Salvage"][tab] as String
	var p := r.position+Vector2(21,14)
	header(p,r.size.x-42,intro,lime)
	var height := minf(61.,375./entries.size())
	for i in entries.size():
		var id: String = entries[i]
		var row := Rect2(p+Vector2(0,61+i*height),Vector2(r.size.x-42,height-4))
		var tag := ""
		if tab<2 and id in Crew:
			tag = "Route" if id==state.route else "Heard" if id in state.heard else Crew[id].role
		elif tab==2:
			tag = "Done" if id in state.fixed else "Ready" if not ledger.requirement(id) else ""
		elif tab==3:
			tag = "Taken" if id in state.found else ""
		if tab==1 and state.can_follow_other_lead(id):
			tag = "Lead" if id in state.heard else "Unheard"
		if id==marked or (tab==1 and marked==ConvoyState.other_lead_marker(id)):
			tag = "Tracking"
		target(id,row.grow(2))
		var hot := selected==id
		var active := hot and (cursor==id or cursor.begins_with("map:"))
		if hot:
			box(row,Color(lime,.16),4,Color(lime,.78) if active else Color.TRANSPARENT,1 if active else 0)
			draw_rect(Rect2(row.position,Vector2(4,row.size.y)),lime)
		ink(row.grow_individual(-14,0,-148,0),_row_label(id),BODY,25,lime if hot else BONE)
		ink(row.grow_individual(-274,0,-11,0),tag,TYPE,18,gold if id==marked or id==state.route else dim,2)


func _action() -> String:
	if tab==4:
		return "Crew check-in" if state.active() else ""
	if tab==1 and state.can_follow_other_lead(selected):
		if marked==ConvoyState.other_lead_marker(selected):
			return "Clear lead marker"
		return "Explore destination" if w.other_lead_destination(selected).is_finite() else ""
	if tab==1 and selected in state.heard:
		if state.first_night():
			return "Mark this route" if selected!=state.route else "Go to fire"
		if selected==state.route:
			return "Track destination"
	if _truck_marker_action():
		return "Clear marker" if selected==marked else "Locate truck"
	if not w.camp.usable(selected):
		return ""
	return "Clear marker" if selected==marked else "Track in world"


func _foot(p: Vector2) -> void:
	var hint := way("Tap an entry to read it.","Arrows   Browse     /     E   Select     /     I   Gear","D-pad   Browse    /    A   Select    /    Y   Gear")
	ink(Rect2(p+Vector2(40,560),Vector2(581,40)),hint,BODY,21,BONE,0,true)
	var numbers := "DAY %02d     %d WATER     %d FOOD     %d POWER FREE" % [state.day,ledger.count("water"),ledger.count("food"),w.game.plots.power.spare()]
	ink(Rect2(p+Vector2(614,560),Vector2(575,40)),numbers,TYPE,19,IVORY,2,true)
	button("back",Rect2(p+Vector2(37,605),Vector2(164,48)),"Close")
	button("field",Rect2(p+Vector2(223,605),Vector2(211,48)),"Gear & perks")
	var action := _action()
	if action:
		button("commit",Rect2(p+Vector2(892,605),Vector2(298,48)),action,true)
	elif tab==4:
		ink(Rect2(p+Vector2(451,605),Vector2(739,48)),"TX-77    /    REGISTERED",TYPE,20,gold,2,true)

# Mobile rows retain the original selection/route/marker commands. The live
# survey remains visible; its tiny map pins are not touch targets in this view.
func _compact_logbook() -> void:
	layout()
	draw_rect(Rect2(Vector2.ZERO,size),Color("080706ef"))
	casework(Rect2(Vector2.ZERO,size),false)
	var width := size.x-20.
	var tw := (width-32.)/5.
	for i in PAGES.size():
		var id := "tab:"+str(i)
		var r := Rect2(10.+i*(tw+8.),10.,tw,46.)
		target(id,r,false)
		ink(relief(r,i==tab,i==tab or cursor==id),["Yard","Leads","Fix","Stock","Crew"][i],LABEL,17,IVORY if tab==i else gold,1)
	var footer := size.y-58.
	var portrait := size.x<size.y
	var body := Rect2(10.,64.,width,footer-72.)
	var left: Rect2
	var right: Rect2
	if portrait:
		var first := minf(260.,body.size.y*.43)
		left = Rect2(body.position,Vector2(width,first))
		right = Rect2(body.position+Vector2(0.,first+8.),Vector2(width,body.size.y-first-8.))
	else:
		var first := width*.42
		left = Rect2(body.position,Vector2(first,body.size.y))
		right = Rect2(body.position+Vector2(first+8.,0.),Vector2(width-first-8.,body.size.y))
	if tab==4:
		glass(body)
		var who := state.profile
		var job: Dictionary = ConvoyState.JOBS[who.job]
		var lines := [who.name+" / "+job.title,who.company,ConvoyState.ORIGINS[who.origin].title,ConvoyState.AIMS[who.aim].title,"Right hand: "+Crew[who.deputy].name,"Health: %d / %d"%[w.game.hp,w.game.progress.max_hp()]]
		# Six fixed 37px rows require 230px of body height. Short phone
		# landscape has less; keep all six readouts above the same footer.
		var two_columns := not portrait and body.size.y<230.
		for i in lines.size():
			var column := 1 if two_columns and i>=3 else 0
			var row := i%3 if two_columns else i
			var line_width := (body.size.x-36.)*.5 if two_columns else body.size.x-28.
			var line_origin := body.position+Vector2(14.+column*(line_width+8.),10.+row*37.)
			ink(Rect2(line_origin,Vector2(line_width,35.)),lines[i],BODY,22,lime if i==0 else BONE)
	else:
		glass(left)
		glass(right)
		var rows := maxi(1,floori((left.size.y-60.)/52.))
		list_offset = clampi(list_offset,0,maxi(0,entries.size()-rows))
		for i in mini(rows,entries.size()-list_offset):
			var id: String = entries[list_offset+i]
			var row := Rect2(left.position+Vector2(7.,5.+i*52.),Vector2(left.size.x-14.,46.))
			target(id,row)
			var cap := relief(row,id==selected,cursor==id or selected==id)
			if tab==1 and state.first_night() and id in Crew:
				# Existing six crew leads: expose real conversation progress without another tap.
				var status := "ROUTE" if id==state.route else "HEARD" if id in state.heard else "UNHEARD"
				ink(Rect2(cap.position+Vector2(6.,1.),Vector2(cap.size.x-12.,24.)),_row_label(id),BODY,21,lime if id==selected else BONE,1)
				ink(Rect2(cap.position+Vector2(6.,24.),Vector2(cap.size.x-12.,17.)),status,LABEL,15,gold if id==state.route else lime if id in state.heard else BONE,1)
			else:
				ink(cap,_row_label(id),BODY,21,lime if id==selected else BONE,1)
		if entries.size()>rows:
			var half := (left.size.x-24.)*.5
			button("list_prev",Rect2(left.position.x+8.,left.end.y-49.,half,44.),"Previous")
			button("list_next",Rect2(left.end.x-8.-half,left.end.y-49.,half,44.),"Next")
		_compact_detail(right)
	var third := (width-16.)/3.
	button("back",Rect2(10.,footer,third,48.),"Close")
	button("field",Rect2(18.+third,footer,third,48.),"Gear")
	var action := _action()
	if action:
		var label := "Check-in" if tab==4 else "Clear" if selected==marked else "Locate" if _truck_marker_action() else "Track"
		if tab==1:
			if selected in state.heard and state.first_night():
				label = "Mark fire" if selected==state.route else "Mark route"
			elif state.can_follow_other_lead(selected):
				label = "Clear lead" if marked==ConvoyState.other_lead_marker(selected) else "Explore"
			elif state.day>1 and selected==state.route:
				label = "Track"
			else:
				label = "Clear" if selected==marked else "Track"
		button("commit",Rect2(26.+2.*third,footer,third,48.),label)


func _compact_detail(r: Rect2) -> void:
	var p := r.position+Vector2(12.,6.)
	var width := r.size.x-24.
	var title: String = Posts.label(selected) if selected else PAGES[tab]
	if tab==1 and state.can_follow_other_lead(selected):
		title += " / Other lead" if selected in state.heard else " / Unheard lead"
	elif tab==1 and selected in state.heard:
		title += " / Cargo"
	ink(Rect2(p,Vector2(width,30.)),title,LABEL,22,lime)
	if tab==0:
		survey(r.grow_individual(-10.,-42.,-10.,-12.))
		for id in targets.keys():
			if id.begins_with("map:"):
				targets.erase(id)
		return
	if not selected:
		return
	var copy := ""
	match tab:
		1:
			_compact_lead_detail(r,p,width)
			return
		2:
			if selected=="truck" and "truck" in state.fixed:
				copy = _truck_location_copy()
			else:
				copy = Posts.JOBS[selected][2]+"\n"
				var quoted := ledger.cost_for(selected)
				for key in quoted:
					copy += "%s: %d / %d\n"%[CampLedger.NAMES[key],ledger.count(key),quoted[key]]
				if not ledger.aid_savings(selected).is_empty() and selected not in state.fixed:
					copy += "Faction material aid included.\n"
				copy += ledger.requirement(selected)
		3:
			if size.x>=480. and size.x<=760. and size.y>=320. and size.y<430. and size.x>=size.y:
				_compact_stock_detail(r,p,width)
				return
			copy = "Water %d / food %d / fuel %d L\n"%[ledger.count("water"),ledger.count("food"),state.fuel]
			for key in ["metal_scrap","wood_scrap","rubber","circuitry"]:
				copy += "%s: %d\n"%[CampLedger.NAMES[key],ledger.count(key)]
			copy += ("Already collected." if selected in state.found else Posts.CLUES[selected])+"\n"+CampLedger.describe(ConvoyState.FINDS[selected])
	paragraph(Rect2(p+Vector2(0.,35.),Vector2(width,r.size.y-49.)),copy,BODY,20,BONE)


# The compact panel has a physical-size content box, not the full logical HUD.
# Keep all existing resource counts and the actual chosen clue/gain above the footer.
func _compact_stock_detail(r: Rect2,p: Vector2,width: float) -> void:
	var copy := "Water %d / food %d / fuel %d L\n"%[ledger.count("water"),ledger.count("food"),state.fuel]
	copy += "metal: %d / wood: %d\n"%[ledger.count("metal_scrap"),ledger.count("wood_scrap")]
	copy += "rubber: %d / circuitry: %d\n"%[ledger.count("rubber"),ledger.count("circuitry")]
	copy += ("Already collected." if selected in state.found else Posts.CLUES[selected])+"\n"+CampLedger.describe(ConvoyState.FINDS[selected])
	var area := Rect2(p+Vector2(0.,35.),Vector2(width,r.size.y-49.))
	var points := 20
	while points>16 and _stock_lines(copy,width,points)*points*1.19>area.size.y-4.:
		points -= 1
	paragraph(area,copy,BODY,points,BONE)


# Same wrapping rule as display.paragraph, including authored line breaks.
func _stock_lines(copy: String,width: float,points: int) -> int:
	var count := 0
	for block in copy.split("\n"):
		var line := ""
		for word in block.split(" ",false):
			var next := line+(" " if line else "")+word
			if line and type_size(BODY,next,points).x>width:
				count += 1
				line = word
			else:
				line = next
		count += 1
	return count


# Keep each distinct cargo item intact and reserve at most two readable rows.
func _compact_cargo(copy: String,width: float) -> Dictionary:
	var parts := copy.split(" / ")
	for px in [17,16,15,14]:
		if type_size(BODY,copy,px).x<=width:
			return {"rows":[copy],"px":px}
		for i in range(1,parts.size()):
			var one := " / ".join(parts.slice(0,i))
			var two := " / ".join(parts.slice(i))
			if maxf(type_size(BODY,one,px).x,type_size(BODY,two,px).x)<=width:
				return {"rows":[one,two],"px":px}
	# Never silently truncate a cargo list on an unusually narrow viewport.
	return {"rows":[copy if parts.size()==1 else "See exact forecast at fire"],"px":14}


# Same survey/quote content; compact view keeps the actual projected cargo and
# existing authored pitch/arrival. Only after the chosen route is genuinely
# visited can an unheard dossier reveal its other authored destination (no cargo).
func _compact_lead_detail(r: Rect2,p: Vector2,width: float) -> void:
	var heard: bool = selected in state.heard
	var independent := state.can_follow_other_lead(selected)
	var known := heard or independent
	var note: Dictionary = w.book.leads[selected]
	var clue: Array = Cast.CLAIMS[selected]
	var cargo: Dictionary = _compact_cargo(_route_cargo(selected),width) if known else {}
	var two_rows: bool = known and cargo.rows.size()==2
	var footer_y := r.end.y-(48. if two_rows else 32.)
	var body_offset := 54.
	var copy: String = Cast.PITCH[selected]
	if known:
		ink(Rect2(p+Vector2(0.,29.),Vector2(width,25.)),clue[1],LABEL,19,gold)
		# Retain original faction/claim on standard compact layouts. Very
		# short landscape detail keeps destination, story and cargo first.
		if r.size.y>=230.:
			ink(Rect2(p+Vector2(0.,54.),Vector2(width,22.)),clue[0]+" / "+clue[3],BODY,16,dim)
			body_offset = 80.
		copy = note.arrival if state.visited and state.route==selected else note.pitch if heard else Cast.PITCH[selected]
		var row_height := 22. if two_rows else 25.
		for i in cargo.rows.size():
			ink(Rect2(p.x,footer_y+i*row_height,width,row_height),cargo.rows[i],BODY,int(cargo.px),lime)
	else:
		ink(Rect2(p+Vector2(0.,29.),Vector2(width,25.)),Crew[selected].role,LABEL,19,gold)
		var status := "Ask for their lead tonight." if state.first_night() else "This lead went cold at dawn."
		ink(Rect2(p.x,footer_y,width,25.),status,BODY,17,dim)
	var body_y := p.y+body_offset
	var available := maxf(0.,footer_y-body_y-4.)
	var copy_px := 16 if two_rows else (20 if available>=100. else 18)
	# Display.paragraph wraps but does not clip vertically. On a short
	# compact view, keep an already-heard actionable lead above its cargo,
	# without replacing an actual later arrival report or revealing an
	# unheard conversation. The full authored dialogue remains unchanged.
	if heard and not (state.visited and state.route==selected):
		if _stock_lines(copy,width,copy_px)*copy_px*1.19>available:
			copy = COMPACT_HEARD_LEADS[selected]
			while copy_px>14 and _stock_lines(copy,width,copy_px)*copy_px*1.19>available:
				copy_px -= 1
			if _stock_lines(copy,width,copy_px)*copy_px*1.19>available:
				return
	paragraph(Rect2(p.x,body_y,width,available),copy,BODY,copy_px,BONE)


func _row_label(id: String) -> String:
	# Preview the repaired truck's available footer action.
	if tab==2 and id=="truck" and "truck" in state.fixed:
		if id==marked:
			return "Clear truck marker"
		if w.camp.truck_locatable():
			return "Locate truck"
	return Posts.label(id)


func _truck_marker_action() -> bool:
	# Locating requires a real current truck. A player may still clear their
	# own stale marker when that truck is no longer visible/available.
	return tab==2 and selected=="truck" and "truck" in state.fixed and (selected==marked or w.camp.truck_locatable())


func _truck_location_copy() -> String:
	if not w.camp.truck_locatable():
		return "Truck location unavailable. Clear marker." if selected==marked else "Truck repaired. Its current position is unavailable."
	var status := "Truck wrecked." if w.game.car.hp<=0 else "Truck repaired."
	return status+"\nClear the marker when done." if selected==marked else status+"\nLocate marks the truck's current position."


func _truck_location_detail(r: Rect2) -> void:
	var p := r.position+Vector2(24,13)
	var wid := r.size.x-48.
	header(p,wid,Posts.label(selected),lime)
	paragraph(Rect2(p+Vector2(0,70),Vector2(wid,126)),_truck_location_copy(),BODY,24,BONE)
