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
	if OS.has_feature("mobile") or OS.get_environment("LONESTAR_TOUCH")!="" or (OS.has_feature("web") and OS.has_feature("owner_preview") and OS.has_feature("owner_web")):
		fit_authored()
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
		var width := minf(size.x-(28. if compact_layout else 84.),814.)
		var row: float = 48.+Prefs.options.text*5.
		# Keep the original IDs/order. Physical handset rows hold wrapped words
		# instead of shrinking whole answers into unreadable single lines.
		var columns := 2 if size.x < 1100. and size.y < 500. and size.x > size.y and answers.size()>2 else 1
		var gap := 8.
		var cell := (width-gap*(columns-1))/float(columns)
		var answer_px: int = 25+Prefs.options.text*3
		var rows := ceili(float(answers.size())/float(columns))
		var heights: Array[float] = []
		if compact_layout:
			answer_px = [17,19,21][Prefs.options.text] if size.x>size.y and size.y<380. else [19,21,23][Prefs.options.text]
			var choice_plan := _compact_choice_plan(cell,columns,answer_px,row)
			answer_px = choice_plan.px
			heights = choice_plan.heights
		else:
			for line_index in rows:
				heights.append(row)
		y -= _choice_height(heights)
		var offsets: Array[float] = []
		var offset := 0.
		for height: float in heights:
			offsets.append(offset)
			offset += height+6.
		for key in answers:
			var i := answers.keys().find(key)
			var column := i % columns
			var line_index := floori(float(i)/float(columns))
			_answer(Rect2(cx-width*.5+column*(cell+gap),y+offsets[line_index],cell,heights[line_index]),key,i,answer_px)
		y -= 13.
	elif cue:
		y -= 45
		var qualifier := "A" if using_pad else "E"
		var width := type_size(BODY,cue,23).x+81.
		if compact_layout:
			width = minf(width,size.x-24.)
		var pos := Rect2(cx-width*.5,y,width,46. if compact_layout else 42.)
		_prompt(pos,qualifier)
		if switch_position.is_finite():
			# The 3D camera projection is viewport-local; the fitted dialogue
			# panel may be scaled into that viewport on a real handset.
			var at := get_global_transform_with_canvas().affine_inverse()*switch_position
			var switch_hit := Rect2(at-Vector2.ONE*51,Vector2.ONE*102).intersection(Rect2(Vector2.ZERO,size))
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


func _wrapped(text: String, face: Font, px: int, width: float) -> PackedStringArray:
	var lines := PackedStringArray()
	var row := ""
	for word in text.split(" ",false):
		var trial := row+(" " if row else "")+word
		if row and type_size(face,trial,px).x>width:
			lines.append(row)
			row = word
		else:
			row = trial
	if row:
		lines.append(row)
	return lines


# Real font wrapping and whole button geometry. Keep the old uniform
# layout whenever it fits; narrow landscape only gets per-row heights.
func _choice_height(heights: Array[float]) -> float:
	var total := 0.
	for height: float in heights:
		total += height+6.
	return total


func _compact_caption_minimum() -> float:
	if words.is_empty():
		return 0.
	var measure := maxf(40.,minf(size.x-56.,824.))
	return ceilf(16.*1.18)*_wrapped(words,BODY,16,measure).size()+(30. if speaker else 9.)+10.


func _compact_measured_rows(cell: float, columns: int, px: int, minimum: float) -> Array[float]:
	var heights: Array[float] = []
	for i in ceili(float(answers.size())/float(columns)):
		heights.append(minimum)
	for i in answers.size():
		var line_index := floori(float(i)/float(columns))
		var lines := _wrapped(String(answers[answers.keys()[i]]),BODY,px,maxf(24.,cell-77.))
		heights[line_index] = maxf(heights[line_index],ceilf(lines.size()*px*1.15+10.))
	return heights


func _compact_choice_plan(cell: float, columns: int, px: int, minimum: float) -> Dictionary:
	var measured := _compact_measured_rows(cell,columns,px,minimum)
	var row := minimum
	for h: float in measured:
		row = maxf(row,h)
	var uniform: Array[float] = []
	for i in measured.size():
		uniform.append(row)
	# Bottom inset, gap above answer rows, and same minimum caption padding
	# used by _caption_compact. Do not hide or renumber any existing response.
	var budget := size.y-21.-13.-6.-_compact_caption_minimum()
	if _choice_height(uniform)<=budget:
		return {"px":px,"heights":uniform,"fallback":false}
	# Per-pair rows avoid making every short answer as tall as the longest.
	# Preserve the requested type size if possible, then reduce no lower
	# than the existing compact caption's 16px floor.
	while _choice_height(measured)>budget and px>16:
		px -= 1
		measured = _compact_measured_rows(cell,columns,px,minimum)
	return {"px":px,"heights":measured,"fallback":true}


func _caption_compact(cx: float, y: float) -> void:
	var px: int = [21,24,27][Prefs.options.text]
	var measure := maxf(40.,minf(size.x-56.,824.))
	var top := 30. if speaker else 9.
	var lines := _wrapped(words,BODY,px,measure)
	var lead := ceilf(px*1.18)
	var height := lead*lines.size()+top+10.
	# On short landscape retain the complete authored caption above choices.
	# Reduce only the compact type a little when the available height demands.
	while height>y-6. and px>16:
		px -= 1
		lines = _wrapped(words,BODY,px,measure)
		lead = ceilf(px*1.18)
		height = lead*lines.size()+top+10.
	var max_w := minf(220.,measure)
	for line in lines:
		max_w = maxf(max_w,minf(measure,type_size(BODY,line,px).x))
	var caption := Rect2(cx-max_w*.5-16.,maxf(4.,y-height),max_w+32.,height)
	box(caption,Color("030605") if contrast else Color("080b09e9"),5)
	if speaker:
		var name_tag: String = CREW[speaker].name if speaker in CREW else speaker
		ink(Rect2(caption.position+Vector2(0,4),Vector2(caption.size.x,24)),name_tag.to_upper(),LABEL,19,gold,1)
	for i in lines.size():
		ink(Rect2(cx-max_w*.5,caption.position.y+top+lead*i,max_w,lead),lines[i],BODY,px,BONE,1)


func _caption(cx: float, y: float) -> void:
	if compact_layout:
		_caption_compact(cx,y)
		return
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


func _answer(r: Rect2, key: String, i: int, px: int) -> void:
	var sel := key==cursor
	target(key,r.grow(2))
	box(r,Color("20251eff") if sel else Color("0c0e0cea"),4,gold if sel else RIM,2 if sel else 1)
	var n := Rect2(r.position+Vector2(11,8),Vector2(34,r.size.y-16))
	var label := str(i+1)
	if using_pad:
		label = "A" if sel else "·"
	box(n,gold if sel else Color("383b32"),3)
	ink(n,label,LABEL,22,BLACK if sel else IVORY,1)
	var label_r := r.grow_individual(-57,0,-20,0)
	if not compact_layout:
		ink(label_r,answers[key],BODY,px,IVORY if sel else BONE)
		return
	var lines := _wrapped(String(answers[key]),BODY,px,label_r.size.x)
	var lead := px*1.15
	var top := label_r.get_center().y-lines.size()*lead*.5
	for j in lines.size():
		ink(Rect2(label_r.position.x,top+j*lead,label_r.size.x,lead),lines[j],BODY,px,IVORY if sel else BONE)
