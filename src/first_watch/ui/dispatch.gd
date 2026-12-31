extends "res://first_watch/ui/panel.gd"

# A work order fits on one piece of glass. The quote is always next to the
# action. Buying and resting each take an explicit press.
var kicker := ""
var heading := ""
var body := ""
var numbers := ""
var actions := {}
var warning := false
var secondary := ""
var origin := ""


func _ready() -> void:
	super()
	if OS.has_feature("mobile") or OS.get_environment("LONESTAR_TOUCH")!="" or (OS.has_feature("web") and OS.has_feature("owner_preview") and OS.has_feature("owner_web")):
		fit_authored()
	hide()


func open(id: String, top: String, title: String, copy: String, data: String, choices: Dictionary, first := "", danger := false) -> void:
	origin = id
	kicker = top
	heading = title
	body = copy
	numbers = data
	actions = choices
	warning = danger
	reset(first if first in actions else String(actions.keys()[0]))
	show()


func keypress(code: int, event: InputEvent) -> bool:
	if code>=KEY_1 and code<KEY_1+actions.size():
		activate(actions.keys()[code-KEY_1])
		return true
	return super(code,event)


func _draw() -> void:
	layout()
	draw_rect(Rect2(Vector2.ZERO,size),Color("0506049f"))
	if (size.x < 640. and size.y > size.x) or (size.x < 1100. and size.y < 500. and size.x > size.y):
		_handheld()
		return
	var price_lines := numbers.count("\n")+1 if numbers else 0
	var many := actions.size()>5
	var row := 47. if many else 54.
	var glass_h := (176. if many else 211.)+price_lines*28.
	var area := Vector2(789.,glass_h+actions.size()*row+86.)
	var outer := Rect2(((size-area)*.5).round(),area)
	casework(outer)
	var glass_r := Rect2(outer.position+Vector2(28,27),Vector2(area.x-56.,glass_h))
	glass(glass_r)
	var p := glass_r.position+Vector2(25,11)
	var width := glass_r.size.x-50.
	var accent := ALERT if warning else lime
	ink(Rect2(p,Vector2(width,32)),kicker.to_upper(),TYPE,19,dim)
	ink(Rect2(p+Vector2(0,28),Vector2(width,50)),heading.to_upper(),CRT,32,accent)
	paragraph(Rect2(p+Vector2(0,87),Vector2(width,96)),body,BODY,24,BONE)
	if numbers:
		var top := glass_r.end.y-22.-price_lines*28.
		draw_line(Vector2(p.x,top-7),Vector2(p.x+width,top-7),Color(accent,.43))
		for line in numbers.split("\n"):
			ink(Rect2(p.x,top,width,28.),line,TYPE,20,accent)
			top += 28.
	scan(glass_r)
	for i in actions.size():
		var key := String(actions.keys()[i])
		var r := Rect2(glass_r.position.x+3,glass_r.end.y+23.+i*row,glass_r.size.x-6.,row-11.)
		target(key,r.grow(3))
		var sel := key==cursor
		var face := relief(r,push(key),sel)
		var n := Rect2(face.position+Vector2(7,4),Vector2(35,face.size.y-8))
		box(n,gold if sel else Color("171712ae"),4)
		var mark := ("A" if sel else "·") if using_pad else str(i+1)
		ink(n,mark,LABEL,21,BLACK if sel else gold,1)
		var title := String(actions[key])
		var label := face.grow_individual(-56,0,-19,0)
		if "@" in title:
			ink(label,title.get_slice("@",1),TYPE,19,gold,2,true)
			label.size.x -= 238.
		ink(label,title.get_slice("@",0),LABEL,24,IVORY if sel else BONE,0,true)


# Handheld portrait or short landscape layout. Keep the same work order content, exact command
# keys, quotes and explicit confirmation. Desktop rendering above is unchanged.
func _wrapped_rows(text: String, face: Font, px: int, width: float) -> int:
	var count := 0
	for block in text.split("\n"):
		var line := ""
		for word in block.split(" ",false):
			var trial := line+(" " if line else "")+word
			if line and type_size(face,trial,px).x>width:
				count += 1
				line = word
			else:
				line = trial
		count += 1
	return count


func _handheld() -> void:
	var landscape := size.x > size.y
	var outer_w := minf(size.x-20.,900.)
	var glass_w := outer_w-24.
	var text_w := glass_w-24.
	var body_px: int = [17,19,21][Prefs.options.text]
	var quote_px: int = [15,17,19][Prefs.options.text]
	var body_lead := 1.19
	var quote_lead := 1.22
	var body_h := _wrapped_rows(body,BODY,body_px,text_w)*body_px*body_lead if body else 0.
	var quotes_h := _wrapped_rows(numbers,TYPE,quote_px,text_w)*quote_px*quote_lead+12. if numbers else 0.
	var glass_h := 69.+body_h+quotes_h
	var row := 53. if landscape else 57.
	var columns := 2 if landscape and actions.size()>3 else 1
	var row_count := ceili(float(actions.size())/float(columns))
	var column_gap := 8.
	var cell_w := (glass_w-column_gap*(columns-1))/float(columns)
	var outer_h := 12.+glass_h+15.+row_count*row+8.
	var outer := Rect2(Vector2((size.x-outer_w)*.5,maxf(6.,(size.y-outer_h)*.5)),Vector2(outer_w,outer_h))
	casework(outer)
	var glass_r := Rect2(outer.position+Vector2(12,12),Vector2(glass_w,glass_h))
	glass(glass_r,8)
	var p := glass_r.position+Vector2(12,7)
	var accent := ALERT if warning else lime
	ink(Rect2(p,Vector2(text_w,20)),kicker.to_upper(),TYPE,15,dim)
	ink(Rect2(p+Vector2(0,21),Vector2(text_w,35)),heading.to_upper(),CRT,24,accent)
	var y := p.y+56.
	if body:
		y = paragraph(Rect2(p.x,y,text_w,body_h),body,BODY,body_px,BONE,body_lead)
	if numbers:
		y += 3.
		draw_line(Vector2(p.x,y),Vector2(p.x+text_w,y),Color(accent,.43))
		y += 6.
		for line in numbers.split("\n"):
			y = paragraph(Rect2(p.x,y,text_w,quotes_h),line,TYPE,quote_px,accent,quote_lead)
	scan(glass_r)
	for i in actions.size():
		var key := String(actions.keys()[i])
		var column := i % columns
		var row_index := floori(float(i)/float(columns))
		var r := Rect2(glass_r.position.x+column*(cell_w+column_gap),glass_r.end.y+12.+row_index*row,cell_w,row-7.)
		target(key,r.grow(3))
		var sel := key==cursor
		var face := relief(r,push(key),sel)
		var mark := ("A" if sel else "·") if using_pad else str(i+1)
		var badge := Rect2(face.position+Vector2(7,7),Vector2(30,face.size.y-14))
		box(badge,gold if sel else Color("171712ae"),4)
		ink(badge,mark,LABEL,19,BLACK if sel else gold,1)
		var title := String(actions[key])
		var label := face.grow_individual(-46,0,-9,0)
		if "@" in title:
			var quote := Rect2(label.position+Vector2(0,25),Vector2(label.size.x,20))
			ink(quote,title.get_slice("@",1),TYPE,15,gold,0,true)
			label.size.y = 25.
		ink(label,title.get_slice("@",0),LABEL,23,IVORY if sel else BONE,0,true)
