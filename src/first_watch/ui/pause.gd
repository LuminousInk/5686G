extends "res://first_watch/ui/panel.gd"

signal picked(action: String)
var options := preload("res://first_watch/ui/options.gd").new()
var list := {}
var confirm := ""
var status := ""
var place := ""
var session
var lost := false


func _ready() -> void:
	super()
	if OS.has_feature("mobile") or OS.get_environment("LONESTAR_TOUCH")!="" or (OS.has_feature("web") and OS.has_feature("owner_preview") and OS.has_feature("owner_web")):
		fit_authored()
	add_child(options)
	options.feedback.connect(feedback.emit)
	options.finished.connect(queue_redraw)
	command.connect(_pick)
	hide()


func open(game, message := "") -> void:
	session = game
	lost = game.hp<=0
	list = {}
	if not lost:
		list.resume = "Resume"
		if game.convoy.active() and not game.car.driving and not game.yard.defense.active:
			list.save = "Save game"
	if not game.car.driving and FileAccess.file_exists(game.saves.slot) and game.convoy.active():
		list.load = "Load checkpoint"
	if not lost and game.convoy.day>1 and not game.yard.defense.active and not game.car.driving:
		list.travel = "Travel desk"
	# A keyboard has F for this. Driving has its own lights.
	if Front.touch and not lost and not game.car.driving:
		list.lamp = "Headlamp off" if lighting().headlamp_on else "Headlamp on"
	list.settings = "Settings"
	list.title = "Title screen"
	list.quit = "Quit game"
	place = "DAY %02d    /    %s" % [game.convoy.day,game.convoy.profile.company.to_upper()] if game.convoy.active() else "BRAZOS BONEYARD"
	confirm = ""
	status = message
	options.hide()
	reset(list.keys()[0])
	show()


func lighting():
	return session.get_parent().lighting


func _pick(id: String) -> void:
	# A stale action may reach this handler after the menu's offer changed.
	if id=="lamp" and (not visible or options.visible or not confirm.is_empty() or not Front.touch or not list.has("lamp")
			or not is_instance_valid(session) or lost or session.hp<=0 or session.car.driving):
		return
	if confirm:
		var choice := confirm
		confirm = ""
		reset(choice)
		if id=="yes":
			picked.emit(choice)
		else:
			feedback.emit("close")
		return
	if id=="back":
		if not lost:
			picked.emit("resume")
		return
	status = ""
	if id in ["title","quit","load"] and not lost:
		confirm = id
		reset("no")
		feedback.emit("step")
	elif id=="lamp":
		lighting().toggle_headlamp()
		picked.emit("resume")
	elif id=="settings":
		options.open(session)
		feedback.emit("click")
	elif id in list:
		picked.emit(id)


func handle(event: InputEvent) -> void:
	if options.visible:
		options.handle(event)
	elif event is InputEventJoypadButton and event.button_index==JOY_BUTTON_START and event.pressed:
		_pick("back")
	else:
		super(event)


func _draw() -> void:
	if options.visible:
		return
	if compact_layout:
		_compact_pause()
		return
	layout()
	draw_rect(Rect2(Vector2.ZERO,size),Color("060705a8"))
	var area := Vector2(494,186.+list.size()*63.)
	var r := Rect2(((size-area)*.5).round(),area)
	casework(r)
	var top := r.grow_individual(-25,-24,-25,0)
	top.size.y = 86.
	glass(top)
	ink(top.grow_individual(-18,-5,-18,-49),place,TYPE,17,dim)
	var label := "PAUSED" if not lost else "WATCH ENDED"
	ink(top.grow_individual(-18,-29,-18,-4),label,CRT,31,lime)
	if confirm:
		var q := {"title":"Return to the title?", "load":"Load your last checkpoint?", "quit":"Quit the game?"}
		var at := top.position+Vector2(12,107)
		paragraph(Rect2(at,Vector2(top.size.x-24,64)),q[confirm],LABEL,30,IVORY)
		paragraph(Rect2(at+Vector2(0,62),Vector2(top.size.x-24,90)),
			"You’ll lose any progress since your last save." if session.convoy.active() else "This opening will start over. Your previous checkpoint stays safe.",BODY,24,BONE)
		var base := r.end.y-93
		button("no",Rect2(top.position.x,base,207,51),"Go back")
		button("yes",Rect2(top.end.x-207,base,207,51),list[confirm],true)
		return
	for i in list.size():
		var id := String(list.keys()[i])
		button(id,Rect2(top.position+Vector2(3,105+i*63.),Vector2(top.size.x-6,49)),list[id],i==0)
	if not status and not session.convoy.active():
		status = "The first checkpoint follows registration."
	ink(Rect2(top.position.x,r.end.y-59,top.size.x,43),status,BODY,21,IVORY,1,true)

func _compact_pause() -> void:
	layout()
	draw_rect(Rect2(Vector2.ZERO,size),Color("060705e8"))
	var width := size.x-28.
	var r := Rect2(14.,14.,width,size.y-28.)
	casework(r)
	# The narrow physical landscape can have seven real signed Day2 choices.
	# Keep all targets accessible, with a distinct status footer. Confirmations
	# retain their existing two-button layout.
	# Last grown hit ends at y=90+54*(N-1)+49; reserve the 43px footer
	# and 28px outer margins in the physical panel height.
	var normal_columns := 1 if size.x<560. and 156.+list.size()*54.<=size.y else 2
	var normal_rows := ceili(float(list.size())/normal_columns)
	var normal_last_hit := r.position.y+90.+maxi(0,normal_rows-1)*54.+49.
	var short_landscape := not confirm and size.x>=440. and size.x>size.y and normal_last_hit>r.end.y-43.
	glass(Rect2(r.position+Vector2(10,8),Vector2(width-20,56. if short_landscape else 68.)))
	ink(Rect2(r.position+Vector2(18,10),Vector2(width-36.,20. if short_landscape else 26.)),place,TYPE,17,dim)
	ink(Rect2(r.position+Vector2(18,32. if short_landscape else 36.),Vector2(width-36.,24. if short_landscape else 34.)),"WATCH ENDED" if lost else "PAUSED",CRT,25,lime)
	if confirm:
		var questions := {"title":"Return to the title?","load":"Load your last checkpoint?","quit":"Quit the game?"}
		paragraph(Rect2(r.position+Vector2(20.,92.),Vector2(width-40.,68.)),questions[confirm],LABEL,26,IVORY)
		paragraph(Rect2(r.position+Vector2(20.,158.),Vector2(width-40.,80.)),"You will lose progress since your last save." if session.convoy.active() else "This opening will start over. Your previous checkpoint stays safe.",BODY,22,BONE)
		var half := (width-38.)*.5
		button("no",Rect2(r.position.x+14.,r.end.y-62.,half,48.),"Go back")
		button("yes",Rect2(r.end.x-14.-half,r.end.y-62.,half,48.),list[confirm],true)
		return
	var columns := (3 if size.y<320. else 2) if short_landscape else normal_columns
	var cell := (width-28.-8.*(columns-1))/columns
	var first_y := 73. if short_landscape else 90.
	var stride := 51. if short_landscape else 54.
	var button_height := 44. if short_landscape else 46.
	for i in list.size():
		var id := String(list.keys()[i])
		var at := r.position+Vector2(14.+(i%columns)*(cell+8.),first_y+floori(float(i)/columns)*stride)
		button(id,Rect2(at,Vector2(cell,button_height)),list[id],i==0)
	var msg := status
	if not msg and not session.convoy.active():
		msg = "The first checkpoint follows registration."
	var footer := Rect2(r.position.x+12.,r.end.y-19.,width-24.,18.) if short_landscape else Rect2(r.position.x+12.,r.end.y-43.,width-24.,36.)
	ink(footer,msg,BODY,18,IVORY,1,true)
