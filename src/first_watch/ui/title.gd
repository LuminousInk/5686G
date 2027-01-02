extends "res://first_watch/ui/panel.gd"

signal picked(mode: String)
const PAINT = preload("res://first_watch/art/roundhouse.webp")
const SLOT := ConvoyState.SLOT
const CrewClaims = preload("res://first_watch/story/roster.gd")
# A title preview is optional; never reject or rewrite a real Continue
# checkpoint just because its presentation read is unavailable.
const PREVIEW_MAX_BYTES := 8*1024*1024
const MENU := {"continue":"Continue","new":"New game","travel":"Travel desk","settings":"Settings","quit":"Quit"}
var saved := false
var checkpoint_preview := {}
var confirm := ""
var options := preload("res://first_watch/ui/options.gd").new()
var loading
var status := ""


func _ready() -> void:
	super()
	fit_authored()
	add_child(options)
	options.finished.connect(queue_redraw)
	options.feedback.connect(feedback.emit)
	command.connect(_command)
	refresh()


func refresh(message := "") -> void:
	saved = FileAccess.file_exists(SLOT)
	checkpoint_preview = review_checkpoint() if saved else {}
	status = message
	loading = null
	confirm = ""
	reset("continue" if saved else "new")


# Read the actual existing local slot once per title refresh. Use the
# game's own structural decoder, not an invented day or location. The
# ordinary Continue path still runs its complete restore preflight.
func review_checkpoint() -> Dictionary:
	var file := FileAccess.open(SLOT,FileAccess.READ)
	if not file:
		return {}
	if file.get_length()>PREVIEW_MAX_BYTES:
		file.close()
		return {}
	var raw := file.get_as_text()
	file.close()
	var doc := SaveManager.decode(raw)
	if doc.is_empty():
		return {}
	var result := {"day":int(doc.day),"company":"","lead":"","visited":false}
	var convoy: Dictionary = doc.runtime.get("convoy",{})
	if not convoy.is_empty():
		result.company = convoy.profile.company
		if CrewClaims.CLAIMS.has(convoy.route):
			result.lead = CrewClaims.CLAIMS[convoy.route][1]
			result.visited = convoy.visited
	return result


func saved_day_title() -> String:
	return "Saved day %d" % checkpoint_preview.day if not checkpoint_preview.is_empty() else "Last watch"


func saved_route_label() -> String:
	if checkpoint_preview.is_empty():
		return "Checkpoint found; details unavailable. Continue will check it."
	if String(checkpoint_preview.company).is_empty():
		return "Legacy campaign checkpoint."
	var lead: String = checkpoint_preview.lead
	return "%s · No lead marked" % checkpoint_preview.company if lead.is_empty() else "%s · Lead: %s (%s)" % [checkpoint_preview.company,lead,"reached" if checkpoint_preview.visited else "marked"]


func saved_compact_label() -> String:
	if checkpoint_preview.is_empty():
		return "Checkpoint found · Details unavailable"
	var lead: String = checkpoint_preview.lead
	if not lead.is_empty():
		return "%s · Lead: %s (%s)" % [saved_day_title(),lead,"reached" if checkpoint_preview.visited else "marked"]
	return saved_day_title()+" · "+(String(checkpoint_preview.company) if not String(checkpoint_preview.company).is_empty() else "Legacy campaign")


func _command(id: String) -> void:
	if loading:
		if id=="cancel_loading" and not loading.returning:
			loading.cancelled = true
			queue_redraw()
		return
	status = ""
	if confirm:
		var choice := confirm
		confirm = ""
		feedback.emit("click" if id == "yes" else "close")
		reset(choice)
		if id == "yes":
			picked.emit(choice)
		return
	match id:
		"settings":
			feedback.emit("click")
			options.open()
		"back","quit":
			feedback.emit("click")
			confirm = "quit"
			reset("back")
		"new":
			feedback.emit("click")
			if saved:
				confirm = "new"
				reset("back")
			else:
				picked.emit(id)
		"travel","continue":
			feedback.emit("click")
			picked.emit(id)
		"sound":
			picked.emit(id)


func handle(event: InputEvent) -> void:
	if options.visible:
		options.handle(event)
	elif loading:
		if key_for(event) == KEY_ESCAPE and not loading.returning:
			loading.cancelled = true
			queue_redraw()
		elif (compact_layout or fingers()) and (event is InputEventScreenTouch or event is InputEventMouseButton or event is InputEventScreenDrag):
			super(event)
	else:
		super(event)


func _draw() -> void:
	layout()
	if compact_layout:
		_compact_title()
		return
	var r := Rect2(Vector2.ZERO,size)
	casework(r)
	var w := clampf(roundf(size.x*.302),354,490)
	var footer := minf(99.,size.y*.126)
	var face := Rect2(37,37,size.x-w-105,size.y-footer-57)
	var rail := Rect2(size.x-w-35,face.position.y,w,face.size.y)
	_poster(face)
	_controls(rail)
	_bottom(footer)
	if confirm:
		_confirm()


func _poster(r: Rect2) -> void:
	bevel(r.grow(15),47)
	box(r.grow(14),Color("504d39"),46)
	box(r.grow(12),PLATE,44,RIM,1)
	box(r.grow(6),BLACK,38,Color("151512"),3)
	fit(PAINT,r,Vector2(.34,.50))
	var title_width := minf(r.size.x*.583, r.size.y*.865)
	var cx := r.position.x+title_width*.55
	var cy := r.get_center().y - 2
	var px := int(title_width*.237)
	var top := Rect2(cx-title_width*.42,cy-px*.98,title_width*.84,px*.5)
	ink(top,"F A L L O U T",LABEL,int(px*.285),gold,1,true)
	var block := Rect2(cx-title_width*.5,cy-px*.63,title_width,px*1.26)
	ink(Rect2(block.position+Vector2(1,4),block.size),"LONE STAR",TITLE,px,Color("1a110bda"),1)
	ink(block,"LONE STAR",TITLE,px,Color("f6ebca"),1,true)
	var y := cy+px*.796
	for side in [-1,1]:
		star(Vector2(cx+side*title_width*.195,y),px*.081,gold)
		draw_line(Vector2(cx+side*title_width*.231,y),Vector2(cx+side*title_width*.434,y),gold,1.5)
	ink(Rect2(cx-title_width*.164,y-22,title_width*.328,44),"T E X A S   /   2 2 5 4",LABEL,int(px*.23),gold,1,true)
	if not contrast:
		draw_texture_rect(WEAR,r,false,Color("ffffff38"))
		scan(r,.077)
		ramp(Rect2(r.position,Vector2(r.size.x,38)),SHADOW,Color.TRANSPARENT)
		ramp(Rect2(r.end-Vector2(r.size.x,60),Vector2(r.size.x,60)),Color.TRANSPARENT,SHADOW)
	# A wide raised ring rounds the glass without clipping or distorting the art.
	box(r.grow(13),Color.TRANSPARENT,45,Color("23251f"),13)
	box(r.grow(4),Color.TRANSPARENT,36,Color("0c0b0a"),5)
	box(r.grow(13),Color.TRANSPARENT,45,Color("c1b08057"),2)
	box(r.grow(3),Color.TRANSPARENT,35,RIM,1)


func _controls(r: Rect2) -> void:
	var n := 5 if saved else 4
	var gap := 8.
	var h := clampf(r.size.y/(n+3.45),58.,83.)
	var high := clampf(r.size.y*.328,165.,240.)
	var start := r.get_center().y - .5*(high + 32 + (h+gap)*n)
	var rx := r.position.x
	var screen_box := Rect2(rx,start,r.size.x,high)
	_readout(screen_box)
	var y := start+high+34
	var keys := Rect2(rx,y,r.size.x,n*(h+gap)-gap)
	box(keys.grow(9),RIM,7)
	box(keys.grow(7),BLACK,6)
	if loading:
		_travel(keys)
		return
	for id in MENU:
		if id=="continue" and not saved:
			continue
		button(id,Rect2(rx,y,r.size.x,h),MENU[id],false,true)
		y += h+gap


func _readout(r: Rect2) -> void:
	glass(r,22)
	var p := r.position+Vector2(21,13)
	var w := r.size.x-42
	var label := "RADIO   /   06"
	var heading := "Brazos Boneyard"
	var line := "Follow the tracks into Temple. We left a light on in the shed."
	match cursor:
		"travel":
			label = "TRAVEL   /   06"
			heading = "Free roam"
			line = "Explore six Texas stops outside the campaign."
		"continue":
			label = "FIELD LOG   /   01"
			heading = saved_day_title()
			line = saved_route_label()
		"settings","sound":
			label = "TX-77   /   SETUP"
			heading = "Personal controls"
			line = "Adjust sound, captions, motion and the medical scene."
		"quit":
			label = "RADIO   /   06"
			heading = "Sign off"
			line = "Close the game and return to the desktop."
	if status:
		heading = "Signal lost"
		line = status
	if loading:
		heading = "Brazos Boneyard"
		line = "Temple, Texas   /   2254"
	ink(Rect2(p,Vector2(w-66,26)),label,TYPE,17,lime)
	for i in 5:
		draw_rect(Rect2(p.x+w-34+7*i,p.y+19-i*3,4,4+i*3),lime)
	ink(Rect2(p+Vector2(0,29),Vector2(w,43)),heading,CRT,31,lime)
	draw_rect(Rect2(p+Vector2(0,80),Vector2(w,2)),Color(lime,.75))
	paragraph(Rect2(p+Vector2(0,91),Vector2(w,r.size.y-106)),line,BODY,23,lime)
	scan(r.grow(-12))


func _travel(r: Rect2) -> void:
	box(r,screen,4)
	var area := r.grow(-25)
	var p := area.position
	var title := "Returning" if loading.cancelled else "Tuning in"
	ink(Rect2(p,Vector2(area.size.x,38)),title.to_upper(),CRT,25,lime)
	var msg: String = loading.stage if loading.stage else "Opening the yard"
	paragraph(Rect2(p+Vector2(0,62),Vector2(area.size.x,78)),msg,BODY,23,BONE)
	var count: Vector2i = loading.sector_count + loading.block_count
	if count.y>0 and not loading.planning:
		ink(Rect2(p+Vector2(0,135),Vector2(area.size.x,34)),"%d / %d  ready" % [count.x,count.y],TYPE,20,lime)
		var fill := area.size.x * clampf(float(count.x)/count.y,0.,1.)
		draw_rect(Rect2(p+Vector2(0,181),Vector2(area.size.x,8)),Color(lime,.19))
		draw_rect(Rect2(p+Vector2(0,181),Vector2(fill,8)),lime)
	if not loading.cancelled and not loading.returning:
		if fingers():
			button("cancel_loading",Rect2(p.x,area.end.y-58,area.size.x,48),"Cancel")
		else:
			ink(Rect2(p.x,area.end.y-32,area.size.x,32),"Esc   Cancel",TYPE,17,dim)
	scan(r.grow(-6))


func _bottom(height: float) -> void:
	var y := size.y-height*.5-1
	ink(Rect2(32,y-20,104,40),"TX-77",LABEL,31,gold,0,true)
	counter(Vector2(111,y-16),"2254")
	draw_texture_rect(VENT,Rect2(size.x*.441-52,y-26,104,52),false)
	var muted := AudioServer.is_bus_mute(0)
	button("sound",Rect2(size.x-203,y-22,166,44),"Sound off   F4" if muted else "Sound on   F4")
	ink(Rect2(size.x-507,y-21,275,42),"TEMPLE    /    TEXAS",TYPE,17,IVORY,2,true)


func _confirm() -> void:
	targets.clear()
	links.clear()
	var r := Rect2((size-Vector2(638,275))*.5,Vector2(638,275))
	draw_rect(Rect2(Vector2.ZERO,size),Color("0a0805b9"))
	casework(r)
	var p := r.position+Vector2(32,32)
	glass(Rect2(p,Vector2(574,128)))
	ink(Rect2(p+Vector2(20,12),Vector2(534,42)),
		"Leave Lone Star?" if confirm == "quit" else "Start a new game?",CRT,29,lime)
	paragraph(Rect2(p+Vector2(20,63),Vector2(524,58)),
		"Return to the desktop." if confirm == "quit" else "The next campaign save replaces your checkpoint.",BODY,23,BONE)
	button("back",Rect2(p+Vector2(8,158),Vector2(215,48)),"Cancel")
	button("yes",Rect2(p+Vector2(336,158),Vector2(235,48)),"Quit" if confirm=="quit" else "New game",true)


# Real device-sized menu: original poster, palette, and commands, but a
# responsive grid instead of a shrunk 1280-wide desktop image.
func _compact_title() -> void:
	casework(Rect2(Vector2.ZERO,size),false)
	var margin := 14.
	var width := size.x-margin*2.
	# Five one-column choices overlap Sound in short landscape, even if saved.
	var short_landscape := size.x>=440. and size.x<560. and size.x>size.y and size.y<484.
	var columns := 2 if size.x>=560. or short_landscape else 1
	var ids := MENU.keys().filter(func(id):return id!="continue" or saved)
	var count := ceili(float(ids.size())/columns)
	var button_h := 44. if short_landscape else 50.
	var gap := 6. if short_landscape else 8.
	var menu_h := count*(button_h+gap)-gap
	var footer_y := size.y-58.
	var poster_h := clampf(footer_y-menu_h-68.,48. if short_landscape else 78.,size.y*.31)
	var poster := Rect2(margin,margin,width,poster_h)
	glass(poster,12)
	fit(PAINT,poster.grow(-4),Vector2(.34,.5))
	box(Rect2(poster.position,Vector2(width,poster_h)),Color("0b090755"),8)
	if short_landscape and poster_h<70.:
		# Same three title lines, fitted into the shorter poster.
		ink(Rect2(poster.position+Vector2(8,0),Vector2(width-16,poster_h*.28)),"F A L L O U T",LABEL,12,gold,1,true)
		ink(Rect2(poster.position+Vector2(8,poster_h*.28),Vector2(width-16,poster_h*.43)),"LONE STAR",TITLE,20,IVORY,1,true)
		ink(Rect2(poster.position+Vector2(8,poster_h*.71),Vector2(width-16,poster_h*.29)),"TEMPLE  /  TEXAS  /  2254",TYPE,12,gold,1,true)
	else:
		ink(Rect2(poster.position+Vector2(8,6),Vector2(width-16,poster_h*.32)),"F A L L O U T",LABEL,20,gold,1,true)
		ink(Rect2(poster.position+Vector2(8,poster_h*.30),Vector2(width-16,poster_h*.45)),"LONE STAR",TITLE,39,IVORY,1,true)
		ink(Rect2(poster.position+Vector2(8,poster_h*.75),Vector2(width-16,poster_h*.22)),"TEMPLE  /  TEXAS  /  2254",TYPE,16,gold,1,true)
	var line_y := poster.end.y+8.
	if loading:
		# The title footer is hidden during loading. Use that real screen space
		# for the current world stage, exact ready counts and the existing Cancel.
		var area := Rect2(margin,line_y,width,maxf(96.,size.y-margin-line_y))
		glass(area,10)
		var returning: bool = loading.cancelled or loading.returning
		var ready_count: Vector2i = loading.sector_count + loading.block_count
		var counted: bool = ready_count.y>0 and not loading.planning
		var readout := "%d/%d READY" % [ready_count.x,ready_count.y] if counted else ""
		var count_w := minf(area.size.x*.41,178.) if counted else 0.
		ink(Rect2(area.position+Vector2(12,10),Vector2(area.size.x-24-count_w,32)),"RETURNING" if returning else "TUNING IN",CRT,24,lime)
		if counted:
			ink(Rect2(area.end.x-12-count_w,area.position.y+10,count_w,32),readout,TYPE,16,lime,2,true)
		var stage_y := 44.
		if counted and area.size.y>=138.:
			var track := Rect2(area.position+Vector2(12,44),Vector2(area.size.x-24,5))
			draw_rect(track,Color(lime,.19))
			draw_rect(Rect2(track.position,Vector2(track.size.x*clampf(float(ready_count.x)/ready_count.y,0.,1.),track.size.y)),lime)
			stage_y = 54.
		var bottom_reserve := 66. if not returning else 12.
		var stage: String = loading.stage if loading.stage else ("Restoring last safe location" if returning else "Opening the yard")
		paragraph(Rect2(area.position+Vector2(12,stage_y),Vector2(area.size.x-24,maxf(18.,area.size.y-stage_y-bottom_reserve))),stage,BODY,20,BONE)
		if not returning:
			button("cancel_loading",Rect2(area.position.x+12,area.end.y-58,area.size.x-24,48),"Cancel")
		return
	var heading := "Brazos Boneyard" if not status else status
	if status.is_empty() and cursor=="continue" and saved:
		heading = saved_compact_label()
	ink(Rect2(margin,line_y,width,28),heading,CRT,21,lime,1)
	var y := line_y+36.
	var cell := (width-gap*(columns-1))/columns
	for i in ids.size():
		var id: String = ids[i]
		var at := Vector2(margin+(i%columns)*(cell+gap),y+floori(float(i)/columns)*(button_h+gap))
		button(id,Rect2(at,Vector2(cell,button_h)),MENU[id],id=="new" or id=="continue")
	var sound_width := minf(width,220.)
	button("sound",Rect2(size.x-margin-sound_width,footer_y,sound_width,48),"Sound off" if AudioServer.is_bus_mute(0) else "Sound on")
	if confirm:
		targets.clear();links.clear()
		draw_rect(Rect2(Vector2.ZERO,size),Color("080603b9"))
		var cw := minf(width,560.)
		var r := Rect2((size.x-cw)*.5,maxf(12.,(size.y-250.)*.5),cw,minf(250.,size.y-24.))
		casework(r)
		ink(Rect2(r.position+Vector2(12,12),Vector2(cw-24,38)),"Leave Lone Star?" if confirm=="quit" else "Start a new game?",CRT,24,lime,1)
		paragraph(Rect2(r.position+Vector2(16,60),Vector2(cw-32,88)),"Return to the desktop." if confirm=="quit" else "The next campaign save replaces your checkpoint.",BODY,21,BONE)
		var bw := (cw-36.)*.5
		button("back",Rect2(r.position.x+12,r.end.y-62,bw,48),"Cancel")
		button("yes",Rect2(r.end.x-12-bw,r.end.y-62,bw,48),"Quit" if confirm=="quit" else "New game",true)
