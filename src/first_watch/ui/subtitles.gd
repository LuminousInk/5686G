extends "res://first_watch/ui/panel.gd"

# Speech is readable at once. The voice can finish without making a choice
# disappear. An optional conversation can always be left with Back.
const CREW := ConvoyState.CREW
var speaker := ""
var words := ""
var cue := ""
var answers := {}
var fade := .0
var dismiss := "pause"
var switch_position := Vector2.INF


func _ready() -> void:
	super()
	hide()


func speak(id: String, text: String, prompt: String, back := "pause", choices := {}) -> void:
	speaker = id
	words = text
	cue = prompt
	answers = choices
	dismiss = back
	switch_position = Vector2.INF
	reset(answers.keys()[0] if answers else "advance" if cue else "")
	show()


func keypress(code: int, event: InputEvent) -> bool:
	if code in [KEY_ESCAPE,KEY_BACKSPACE]:
		activate(dismiss)
		return true
	if code in [KEY_1,KEY_2,KEY_3,KEY_4,KEY_5] and code-KEY_1<answers.size():
		activate(answers.keys()[code-KEY_1])
		return true
	if code in [KEY_ENTER,KEY_KP_ENTER,KEY_E,KEY_SPACE] and answers.is_empty():
		if cue:
			activate("advance")
		return true
	return super(code,event)


func handle(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_RIGHT:
		if event.pressed:
			activate(dismiss)
		return
	if event is InputEventJoypadButton and event.button_index==JOY_BUTTON_START:
		if event.pressed:
			activate("pause")
		return
	super(event)


# The projected device key is a second pointer target, not a replacement for
# the always-visible Continue/Power on prompt. Keep both normal input routes.
func activate(id: String) -> void:
	super("advance" if id == "switch_power" else id)


func _draw() -> void:
	layout()
	var y := size.y-21.
	var cx := size.x*.5
	if cue or words or answers:
		ramp(Rect2(0,y-234,size.x,255),Color.TRANSPARENT,Color("040705a3"))
	if answers:
		var width := minf(size.x-84,814.)
		var row: float = 48.+Prefs.options.text*5.
		# A short phone landscape screen cannot fit five answer rows plus speech.
		# Keep the original choice IDs/order and use two columns when needed.
		var columns := 2 if size.x < 1100. and size.y < 500. and size.x > size.y and answers.size()>2 else 1
		var gap := 8.
		var cell := (width-gap*(columns-1))/float(columns)
		var rows := ceili(float(answers.size())/float(columns))
		y -= rows*(row+6.)
		for key in answers:
			var i := answers.keys().find(key)
			var column := i % columns
			var line_index := floori(float(i)/float(columns))
			_answer(Rect2(cx-width*.5+column*(cell+gap),y+line_index*(row+6.),cell,row),key,i)
		y -= 13.
	elif cue:
		y -= 45
		var qualifier := "A" if using_pad else "E"
		var width := type_size(BODY,cue,23).x+81.
		var pos := Rect2(cx-width*.5,y,width,42)
		_prompt(pos,qualifier)
		if switch_position.is_finite():
			var switch_hit := Rect2(switch_position-Vector2.ONE*51,Vector2.ONE*102).intersection(Rect2(Vector2.ZERO,size))
			if switch_hit.size.x >= 44. and switch_hit.size.y >= 44.:
				target("switch_power",switch_hit,false)
		# hit() returns the first containing target: prompt, then key, then fallback.
		if answers.is_empty():
			target("play",Rect2(Vector2.ZERO,size),false)
		y -= 14.
	if words:
		_caption(cx,y)
	if fade>0.:
		draw_rect(Rect2(Vector2.ZERO,size),Color(.018,.014,.007,fade))


func _prompt(r: Rect2, key: String) -> void:
	var hit_box := r.grow(6)
	target("advance",hit_box)
	box(r,Color("090b09ee"),6,Color("ba9c6e86"),1)
	var cap := Rect2(r.position+Vector2(8,6),Vector2(35,30))
	box(cap,gold if not push("advance") else BONE,3)
	ink(cap,key,LABEL,22,BLACK,1)
	ink(Rect2(r.position+Vector2(53,0),r.size-Vector2(62,0)),cue,BODY,23,BONE)


func _caption(cx: float, y: float) -> void:
	var px: int = [28,33,39][Prefs.options.text]
	var measure := minf(size.x-112.,minf(1014.,28.9*px))
	var lines := PackedStringArray()
	var row := ""
	var max_w := 233.
	for word in words.split(" ",false):
		var trial := row+(" " if row else "")+word
		if row and type_size(BODY,trial,px).x>measure:
			max_w = maxf(max_w,type_size(BODY,row,px).x)
			lines.append(row)
			row = word
		else:
			row = trial
	lines.append(row)
	max_w = maxf(max_w,type_size(BODY,row,px).x)
	var lead := ceilf(px*1.18)
	var top := 39. if speaker else 11.
	var height := lead*lines.size()+top+12.
	var caption := Rect2(cx-max_w*.5-25.,y-height,max_w+50.,height)
	box(caption,Color("030605") if contrast else Color("080b09e9"),5)
	if speaker:
		var name_tag: String = CREW[speaker].name if speaker in CREW else speaker
		ink(Rect2(caption.position+Vector2(0,6),Vector2(caption.size.x,31)),name_tag.to_upper(),LABEL,23,gold,1)
	for i in lines.size():
		var line := Rect2(cx-max_w*.5,caption.position.y+top+lead*i,max_w,lead)
		ink(line,lines[i],BODY,px,BONE,1)


func _answer(r: Rect2, key: String, i: int) -> void:
	var sel := key==cursor
	target(key,r.grow(2))
	box(r,Color("20251eff") if sel else Color("0c0e0cea"),4,gold if sel else RIM,2 if sel else 1)
	var n := Rect2(r.position+Vector2(11,8),Vector2(34,r.size.y-16))
	var label := str(i+1)
	if using_pad:
		label = "A" if sel else "·"
	box(n,gold if sel else Color("383b32"),3)
	ink(n,label,LABEL,22,BLACK if sel else IVORY,1)
	ink(r.grow_individual(-57,0,-20,0),answers[key],BODY,25+Prefs.options.text*3,IVORY if sel else BONE)
