extends "res://first_watch/ui/survey.gd"

# The record is also the route selector. A marker can be moved without
# choosing a faction and a provisional destination stays editable until dawn.
const PAGES := ["Yard","Leads","Repairs","Supplies","Manifest"]
var tab := 0
var entries := []


func _ready() -> void:
	super()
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
		selected = state.route
	reset(selected)


func _preview(id: String) -> void:
	var item := id.trim_prefix("map:")
	if item in entries or id.begins_with("map:"):
		selected = item


func _pick(id: String) -> void:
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
	elif id!="commit":
		return
	if not selected:
		return
	if tab==1 and selected in state.heard and state.first_night():
		ledger.choose(selected)
		w.notice("Tomorrow    /    "+Cast.CLAIMS[selected][1])
		w.cue("plan")
		w.checkpoint()
	elif tab==1 and state.day>1 and selected==state.route:
		state.tracked = selected
		w.notice("On the road    /    "+Cast.CLAIMS[selected][1])
	elif w.camp.usable(selected):
		state.tracked = "" if selected==marked else selected
		w.notice("Tracking   /   "+Posts.label(selected) if state.tracked else "Marker cleared")
		w.cue("click")
	else:
		w.cue("step")
		return
	w.back_out()


func handle(event: InputEvent) -> void:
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
	else:
		return super(code,event)
	return true


func _draw() -> void:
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
			2: order(right)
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
		if id==marked:
			tag = "Tracking"
		target(id,row.grow(2))
		var hot := selected==id
		var active := hot and (cursor==id or cursor.begins_with("map:"))
		if hot:
			box(row,Color(lime,.16),4,Color(lime,.78) if active else Color.TRANSPARENT,1 if active else 0)
			draw_rect(Rect2(row.position,Vector2(4,row.size.y)),lime)
		ink(row.grow_individual(-14,0,-148,0),Posts.label(id),BODY,25,lime if hot else BONE)
		ink(row.grow_individual(-274,0,-11,0),tag,TYPE,18,gold if id==marked or id==state.route else dim,2)


func _action() -> String:
	if tab==4:
		return ""
	if tab==1 and selected in state.heard:
		if state.first_night():
			return "Mark this route" if selected!=state.route else "Go to fire"
		if selected==state.route:
			return "Track destination"
	if not w.camp.usable(selected):
		return ""
	return "Clear marker" if selected==marked else "Track in world"


func _foot(p: Vector2) -> void:
	var hint := "D-pad   Browse    /    A   Select    /    Y   Gear" if using_pad else "Arrows   Browse     /     E   Select     /     I   Gear"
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
