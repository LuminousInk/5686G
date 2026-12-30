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
