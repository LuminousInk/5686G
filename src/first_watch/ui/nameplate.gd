extends "res://first_watch/ui/panel.gd"

signal chosen(text: String)
const KEYS := ["1234567890","QWERTYUIOP","ASDFGHJKL'","ZXCVBNM-.,"]
var value := ""
var heading := ""
var limit := 18
var select_all := true
var caps := false
var warning := ""


func _ready() -> void:
	super()
	command.connect(_command)
	hide()


func start(old: String, group: bool) -> void:
	value = old
	warning = ""
	caps = false
	select_all = true
	limit = 22 if group else 18
	heading = "CONVOY NAME" if group else "YOUR NAME"
	reset("Q")
	show()


func _type(word: String) -> void:
	warning = ""
	for ch in word:
		if ch==" ":
			if select_all or value.is_empty() or value.ends_with(" "):
				continue
		elif not ConvoyState.legal_name(ch,1):
			warning = "Invalid character"
			continue
		# Only an accepted character can replace the highlighted name.
		if select_all:
			value = ""
			select_all = false
		if value.length()>=limit:
			warning = "Name is full"
			break
		value += ch
	queue_redraw()


func _command(id: String) -> void:
	warning = ""
	match id:
		"back":
			hide()
			feedback.emit("close")
		"ok":
			if ConvoyState.legal_name(value.strip_edges(),limit):
				hide()
				chosen.emit(value.strip_edges())
				feedback.emit("click")
			else:
				warning = "Enter a name"
				feedback.emit("deny")
		"space": _type(" ")
		"delete":
			value = "" if select_all else value.left(-1)
			select_all = false
		"caps": caps = not caps
		_:
			var upper := select_all or value.is_empty() or value.ends_with(" ") or caps
			_type(id if upper else id.to_lower())
	queue_redraw()


func keypress(code: int, event: InputEvent) -> bool:
	if event is InputEventKey:
		if (event.ctrl_pressed or event.meta_pressed):
			if code == KEY_A:
				select_all = true
				queue_redraw()
			elif code == KEY_V and DisplayServer.get_name()!="headless":
				_type(DisplayServer.clipboard_get())
			return true
		if code in [KEY_ENTER,KEY_KP_ENTER]:
			activate("ok")
			return true
		if code in [KEY_BACKSPACE,KEY_DELETE]:
			activate("delete")
			return true
		if event.unicode>=32:
			_type(String.chr(event.unicode))
			return true
	if code in [KEY_UP,KEY_DOWN]:
		_vertical(1 if code==KEY_DOWN else -1)
		return true
	if not event is InputEventKey and code in [KEY_X,KEY_E,KEY_Q]:
		activate({KEY_X:"delete",KEY_E:"ok",KEY_Q:"back"}[code])
		return true
	return super(code,event)


func _vertical(direction: int) -> void:
	# Navigate the actual keys, including short rows and both footer layouts.
	if not targets.has(cursor):
		return
	var from: Vector2 = targets[cursor].get_center()
	var best := Vector2(INF,INF)
	var next := cursor
	for id in links:
		var offset: Vector2 = targets[id].get_center()-from
		var dy := offset.y*direction
		if dy<=1.:
			continue
		var distance := Vector2(dy,absf(offset.x))
		if distance<best:
			next = id
			best = distance
	select(next,true)


func ink(r: Rect2, words: String, font: Font, px: int, color: Color, align := 0, shade := false) -> void:
	if get_parent().compact_layout:
		preload("res://first_watch/ui/identity.gd").mobile_text(self,r,words,font,px,color,align,shade)
	else:
		super(r,words,font,px,color,align,shade)


func _status(r: Rect2) -> void:
	var count := "%d / %d" % [value.length(),limit]
	ink(r,warning if warning else count,TYPE,18,ALERT if warning else IVORY,2,true)


func _draw() -> void:
	if get_parent().compact_layout:
		_compact_nameplate()
		return
	layout()
	draw_rect(Rect2(Vector2.ZERO,size),Color("050604cf"))
	var area := Rect2((size-Vector2(810,568))*.5,Vector2(810,568))
	var p := area.position
	casework(area)
	ink(Rect2(p+Vector2(38,15),Vector2(490,48)),heading,LABEL,35,gold,0,true)
	_status(Rect2(p+Vector2(537,18),Vector2(228,41)))
	glass(Rect2(p+Vector2(40,82),Vector2(730,76)))
	if select_all:
		box(Rect2(p+Vector2(57,97),Vector2(minf(type_size(CRT,value,34).x+8,695),45)),Color(lime,.2),0)
	ink(Rect2(p+Vector2(62,87),Vector2(686,66)),value+("" if select_all else "_"),CRT,34,lime)
	for i in KEYS.size():
		for j in KEYS[i].length():
			var k: String = KEYS[i][j]
			var r := Rect2(p+Vector2(40+j*74,185+i*66),Vector2(63,53))
			target(k,r.grow(5))
			r = relief(r,push(k),cursor==k)
			var upper := caps or select_all or not value or value.ends_with(" ")
			ink(r,k if upper else k.to_lower(),CRT,26,IVORY if cursor==k else gold,1,true)
	button("back",Rect2(p+Vector2(40,467),Vector2(120,57)),"Cancel")
	button("caps",Rect2(p+Vector2(173,467),Vector2(102,57)),"Abc" if caps else "ABC")
	button("space",Rect2(p+Vector2(288,467),Vector2(177,57)),"Space")
	button("delete",Rect2(p+Vector2(478,467),Vector2(116,57)),"Delete")
	button("ok",Rect2(p+Vector2(607,467),Vector2(161,57)),"Done",true)


func _compact_nameplate() -> void:
	layout()
	draw_rect(Rect2(Vector2.ZERO,size),Color("050604ef"))
	var margin := 10.
	var width := size.x-2.*margin
	var keys: String = "".join(KEYS)
	var columns := clampi(floori((width+6.)/46.),1,10)
	var rows := ceili(float(keys.length())/columns)
	var stacked := width<410.
	var tight := not stacked and rows==5 and size.y<344.
	# Two rows of 44 px actions and the 6 px gap need only 94 px.
	# Leave room for all seven rows of keys at 320 x 480.
	var footer := 94. if stacked else (44. if tight else 50.)
	var padding := 12. if tight else 16.
	var header := 34. if tight else clampf(size.y-padding-footer-rows*50.,48.,96.)
	var step := minf(58.,(size.y-padding-header-footer)/rows)
	var stride := (width+6.)/columns
	var y := (size.y-header-step*rows-footer)*.5
	var separate_heading := header>=84.
	if separate_heading:
		ink(Rect2(margin,y,width*.5,32.),heading,LABEL,24,gold,0,true)
		_status(Rect2(margin+width*.5,y,width*.5,32.))
		y += 34.
		header -= 34.
	var field := Rect2(margin,y,width,header-(6. if tight else 10.))
	glass(field,8)
	var text := field.grow_individual(-8.,0.,-8.,0.)
	if not separate_heading:
		var status_width := 142. if warning else 76.
		_status(Rect2(text.end.x-status_width,text.position.y,status_width,text.size.y))
		text.size.x -= status_width+8.
	if select_all:
		box(text.grow_individual(0,-4,0,-4),Color(lime,.18))
	ink(text,value+("" if select_all else "_"),CRT,24,lime)
	y += header
	var upper := caps or select_all or not value or value.ends_with(" ")
	for i in keys.length():
		var k: String = keys[i]
		var r := Rect2(margin+(i%columns)*stride,y+floori(float(i)/columns)*step,stride-6.,step-6.)
		target(k,r.grow(2.))
		ink(relief(r,push(k),cursor==k),k if upper else k.to_lower(),CRT,23,IVORY if cursor==k else gold,1,true)
	var foot := y+rows*step
	var actions := ["back","caps","space","delete","ok"]
	var labels := ["Cancel","Abc" if caps else "ABC","Space","Delete","Done"]
	for i in actions.size():
		var second_row := stacked and i>=3
		var count := (2 if second_row else 3) if stacked else 5
		var extra := 24. if tight else 0.
		var span := (width+8.-extra)/count
		var x := margin+(i-3 if second_row else i)*span
		if i==4:
			span += extra
		button(actions[i],Rect2(x,foot+(50. if second_row else 0.),span-8.,44.),labels[i],i==4)
