extends "res://first_watch/ui/panel.gd"

signal chosen(text: String)
const KEYS := ["1234567890","QWERTYUIOP","ASDFGHJKL'","ZXCVBNM-.,"]
var value := ""
var heading := ""
var limit := 18
var select_all := true
var caps := false
var last := false


func _ready() -> void:
	super()
	command.connect(_command)
	hide()


func start(old: String, group: bool) -> void:
	value = old
	select_all = true
	limit = 22 if group else 18
	heading = "CONVOY NAME" if group else "YOUR NAME"
	reset("Q")
	show()


func _type(word: String) -> void:
	if select_all:
		value = ""
	select_all = false
	for ch in word:
		if value.length()>=limit:
			break
		if ch==" " and (value.is_empty() or value.ends_with(" ")):
			continue
		if ch==" " or ConvoyState.legal_name(ch,1):
			value += ch
	queue_redraw()


func _command(id: String) -> void:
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
		var i := links.find(cursor)
		if i < 40:
			select(links[maxi(0,i-10)] if code==KEY_UP else links[mini(i+10,44)],true)
		else:
			select(links[30+(i-40)*2] if code==KEY_UP else links[0],true)
		return true
	if not event is InputEventKey and code == KEY_X:
		activate("delete")
		return true
	return super(code,event)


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
	ink(Rect2(p+Vector2(620,18),Vector2(145,41)),"%d / %d" % [value.length(),limit],TYPE,20,IVORY,2,true)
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
	var columns := maxi(1,mini(20,floori((width+6.)/50.)))
	var keys: String = "".join(KEYS)
	var count := ceili(float(keys.length())/columns)
	var step := (width+6.)/columns
	var h := 44.
	var total := 105.+count*50.+104.
	var y := maxf(8.,(size.y-total)*.5)
	ink(Rect2(margin,y,width,34.),heading,LABEL,24,gold,0,true)
	glass(Rect2(margin,y+37.,width,54.))
	ink(Rect2(margin+8.,y+38.,width-16.,52.),value+("" if select_all else "_"),CRT,24,lime)
	for i in keys.length():
		var k: String = keys[i]
		var r := Rect2(margin+(i%columns)*step,y+100.+floori(float(i)/columns)*50.,step-6.,h)
		target(k,r)
		var upper := caps or select_all or not value or value.ends_with(" ")
		ink(relief(r,push(k),cursor==k),k if upper else k.to_lower(),CRT,23,IVORY if cursor==k else gold,1,true)
	var foot := y+100.+count*50.
	var bw := (width-16.)/3.
	button("back",Rect2(margin,foot,bw,44.),"Cancel")
	button("caps",Rect2(margin+bw+8.,foot,bw,44.),"Abc" if caps else "ABC")
	button("delete",Rect2(margin+2.*(bw+8.),foot,bw,44.),"Delete")
	var half := (width-8.)*.5
	button("space",Rect2(margin,foot+50.,half,44.),"Space")
	button("ok",Rect2(margin+half+8.,foot+50.,half,44.),"Done",true)
