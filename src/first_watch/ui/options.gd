extends "res://first_watch/ui/panel.gd"

signal finished
const GROUPS := ["Presentation","Controls","Audio"]
const CHOICES := [
	["motion","contrast","text","guidance","treatment","visual_preset"],
	["sensitivity","fov","vibration","window","vsync"],
	["master","sfx","speech","cues","music","radio"]
]
const HELP := {
	"motion":"Reduces camera travel and recoil. Keeps the wrist display still.",
	"contrast":"Bright text on dark glass. Removes glare and scanlines.",
	"text":"Choose a caption size for conversations at the Boneyard.",
	"guidance":"Show the distance and direction to your current objective.",
	"treatment":"Skip the bullet removal and stitches. Your story stays the same.",
	"speech":"Keep written dialogue with or without the voices.",
	"cues":"Controls the sounds of the TX-77 panel and its switches.",
	"vibration":"Optional feedback on a connected controller.",
	"fov":"Vertical field of view on foot, in degrees.",
	"visual_preset":"Lighting style: * waits for the storm; ! means unavailable."
}
var page := 0
var game


func _ready() -> void:
	super()
	command.connect(_command)
	hide()


func open(session = null) -> void:
	game = session
	page = 0
	reset("motion")
	show()


func setting_key(id: String) -> String:
	return id.trim_prefix("-").trim_prefix("+")


func move_cursor(step: int) -> void:
	# A pointer can still be hovering a specific +/- button when a key is pressed.
	if get_parent().compact_layout:
		cursor = setting_key(cursor)
	super(step)


func _command(id: String) -> void:
	if id == "back":
		feedback.emit("close")
		hide()
		finished.emit()
		return
	if id.begins_with("page"):
		page = int(id[-1])
		reset(CHOICES[page][0])
		feedback.emit("step")
		return
	var k := setting_key(id)
	if k in CHOICES[page]:
		Prefs.change(k,-1 if id.begins_with("-") else 1,game)
		select(k)
		feedback.emit("click")
		queue_redraw()


func keypress(code: int, event: InputEvent) -> bool:
	if code in [KEY_Q,KEY_E,KEY_TAB]:
		activate("page%d" % posmod(page+(-1 if code==KEY_Q else 1),3))
		return true
	if code in [KEY_LEFT, KEY_RIGHT, KEY_A, KEY_D] and cursor != "back":
		activate(("-" if code in [KEY_LEFT,KEY_A] else "+")+setting_key(cursor))
		return true
	return super(code,event)


func _draw() -> void:
	if get_parent().compact_layout:
		_compact_options()
		return
	layout()
	draw_rect(Rect2(Vector2.ZERO,size),Color("050503dc"))
	var window := Rect2((size-Vector2(964,644))*.5,Vector2(964,644))
	var p := window.position
	casework(window)
	ink(Rect2(p+Vector2(36,11),Vector2(475,60)),"SETTINGS",LABEL,38,gold,0,true)
	ink(Rect2(p+Vector2(530,18),Vector2(396,43)),"TX-77     /     PERSONAL CONTROLS",TYPE,17,IVORY,2,true)
	for i in GROUPS.size():
		var r := Rect2(p+Vector2(40+i*299,82),Vector2(283,48))
		var id := "page%d" % i
		target(id,r,false)
		var cap := relief(r,page==i,page==i or cursor==id)
		ink(cap,GROUPS[i].to_upper(),LABEL,26,IVORY if page==i else gold,1,true)
	var body := Rect2(p+Vector2(36,153),Vector2(892,374))
	glass(body)
	for i in CHOICES[page].size():
		var k: String = CHOICES[page][i]
		var row := Rect2(body.position+Vector2(18,12+i*58),Vector2(856,56))
		var label := ""
		if Prefs.ROWS.has(k):
			label = Prefs.ROWS[k][0]
		else:
			for q in GameSettings.ROWS:
				if q[0] == k:
					label = q[1]
		var sel := cursor.ends_with(k)
		if sel:
			box(row,Color(lime,.105),2)
			box(Rect2(row.position+Vector2(0,8),Vector2(4,40)),lime,0)
		var field := row.grow_individual(-18,0,-60,0)
		ink(field,label,BODY,26,lime if sel else BONE)
		ink(Rect2(row.position+Vector2(490,0),Vector2(295,56)),Prefs.value(k),CRT,22,lime,1)
		for side in ["-","+"]:
			var cap := Rect2(row.position+Vector2(442 if side=="-" else 791,9),Vector2(48,37))
			target(side+k,cap.grow(6),false)
			cap = relief(cap,push(side+k),cursor==side+k)
			ink(cap,side,CRT,25,gold,1,true)
		target(k,row)
	ink(Rect2(p+Vector2(40,536),Vector2(695,51)),HELP.get(setting_key(cursor),
		"Use left and right to adjust the selected setting."),BODY,23,BONE,0,true)
	ink(Rect2(p+Vector2(40,580),Vector2(670,42)),
		way("Tap a section, then  -  or  +","Q   E    Section        Arrow keys    Adjust","LB   RB    Section        D-pad    Adjust"), TYPE,17,gold,0,true)
	button("back",Rect2(p+Vector2(746,559),Vector2(171,48)),"Done",true)

func _compact_options() -> void:
	layout()
	# One focus stop per setting. Only the two buttons accept taps.
	links.assign(CHOICES[page])
	draw_rect(Rect2(Vector2.ZERO,size),Color("050503ec"))
	casework(Rect2(Vector2.ZERO,size),false)
	var margin := 10.
	var width := size.x-2.*margin
	ink(Rect2(margin,8.,width,32.),"PRESET AFTER STORM" if GameSettings.visual_pending else "PRESET UNAVAILABLE" if GameSettings.visual_unavailable else "SETTINGS / TX-77",LABEL,24,gold,1)
	var tw := (width-16.)/3.
	for i in GROUPS.size():
		var id := "page%d"%i
		var r := Rect2(margin+i*(tw+8.),46.,tw,46.)
		target(id,r,false)
		ink(relief(r,page==i,page==i or cursor==id),GROUPS[i].to_upper(),LABEL,18,IVORY if page==i else gold,1,true)
	# At 480x320 six rows cannot fit above Done in one column.
	var short_landscape := size.x>=440. and size.x<560. and size.x>size.y and size.y<450.
	var cols := 2 if size.x>=560. or short_landscape else 1
	var cell := (width-8.*(cols-1))/cols
	var row_count := ceili(float(CHOICES[page].size())/cols)
	var stride := minf(58.,maxf(48.,(size.y-66.-100.+4.)/row_count))
	var row_height := stride-4.
	for i in CHOICES[page].size():
		var k: String = CHOICES[page][i]
		var row := Rect2(margin+(i%cols)*(cell+8.),100.+floori(float(i)/cols)*stride,cell,row_height)
		glass(row)
		if cursor.ends_with(k):
			box(row.grow(1.),Color(lime,.105),3,lime,2)
		var label := ""
		if Prefs.ROWS.has(k):
			label = Prefs.ROWS[k][0]
		else:
			for q in GameSettings.ROWS:
				if q[0]==k:
					label=q[1]
		var value_width := row.size.x-104.
		var half := row_height*.5
		var words: String = Prefs.value(k)
		# Narrow cells keep the actual color-only distinction visible on its label.
		if short_landscape and k=="visual_preset" and words.begins_with("Hyperrealism color"):
			label = "Preset / color"
			words = words.replace("Hyperrealism color","Hyperrealism")
		ink(Rect2(row.position+Vector2(52.,0.),Vector2(value_width,half)),label,BODY,18,BONE,1)
		ink(Rect2(row.position+Vector2(52.,half),Vector2(value_width,half)),words,CRT,18,lime,1)
		var minus := Rect2(row.position+Vector2(4.,(row_height-44.)*.5),Vector2(44.,44.))
		var plus := Rect2(row.position+Vector2(row.size.x-48.,(row_height-44.)*.5),Vector2(44.,44.))
		target("-"+k,minus,false)
		target("+"+k,plus,false)
		ink(relief(minus,push("-"+k),cursor=="-"+k),"-",CRT,25,gold,1,true)
		ink(relief(plus,push("+"+k),cursor=="+"+k),"+",CRT,25,gold,1,true)
	button("back",Rect2(margin,size.y-58.,width,48.),"Done",true)
