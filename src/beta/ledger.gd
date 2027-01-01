extends Control

const PAPER := Color("e8d6af")
const INK := Color("222c2a")
const RED := Color("963729")
const REG := preload("res://addons/phantom_camera/fonts/Nunito-Regular.ttf")
const HEAVY := preload("res://addons/phantom_camera/fonts/Nunito-Black.ttf")
const STATIONS := ["MISSION SAN JOSÉ","RIVER WALK","NEW AUSTIN","FORT WORTH","DALLAS"]
var mail
var page := 0
var receipt := ""
# Drawing and pointer hits share these design-space rectangles.
const NAV := [Rect2(264,611,242,92),Rect2(519,611,242,92),Rect2(774,611,242,92)]
const NOBODY := -3
var pointer := NOBODY
var pressed := 0


func _ready():
	mouse_filter=MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	hide()


func show_file(index:int, payment:=""):
	page=posmod(index,STATIONS.size())
	receipt=payment
	pointer=NOBODY
	pressed=0
	mail.game.player.set_paused(true)
	mail.game.modal=" "
	mail.mail_open=true
	show()
	queue_redraw()


func label(x,y,value,px,tint:=INK,font:=HEAVY):
	draw_string(font,Vector2(x,y),value,HORIZONTAL_ALIGNMENT_LEFT,-1,px,tint)


func _draw():
	var id=mail.ROUTE.keys()[page]
	var found:bool=mail.recovered(id)
	draw_rect(Rect2(Vector2.ZERO,size),Color("071516cf"))
	var k:=minf(size.x/1280,size.y/720)
	draw_set_transform((size-Vector2(1280,720)*k)/2,0,Vector2.ONE*k)
	var sheet:=Rect2(264,86,752,512)
	draw_rect(Rect2(sheet.position+Vector2(10,13),sheet.size),Color("051114a8"))
	draw_rect(sheet,PAPER)
	for j in 48:
		var x:=268+j*15.6
		draw_line(Vector2(x,92),Vector2(x+8,92),RED if j%2 else INK,4)
	for j in 10:
		draw_line(Vector2(310,226+j*32),Vector2(970,226+j*32),Color("2a343424"),1)
	label(310,139,"TEXAS   /   NIGHT MAIL",22)
	label(310,170,"FREIGHT  608     •     "+STATIONS[page],16,RED)
	draw_rect(Rect2(820,119,150,50),RED,false,2)
	label(842,152,"FILE  %02d / 05"%(page+1),19,RED)
	label(310,218,mail.ROUTE[id][1] if found else "MISSING  DISPATCH",24)
	var body:String=mail.ROUTE[id][2] if found else "No copy on file. Travel to "+STATIONS[page]+" and follow the gold pointer to the amber lamp. Face the box and "+("tap READ." if Front.touch else "press E.")
	draw_multiline_string(REG,Vector2(310,272),body,HORIZONTAL_ALIGNMENT_LEFT,655,23,-1,INK)
	draw_rect(Rect2(310,512,660,2),INK)
	label(310,557,"RECEIVED    %d / 5"%mail.count(),17,RED)
	var note:String=receipt
	if note.is_empty():
		note="All thirteen accounted for" if mail.count()==5 else "Brazos Boneyard   /   Dead letter office"
	label(548,557,note,18)
	for i in NAV.size():
		draw_rect(NAV[i],INK)
		draw_rect(NAV[i],PAPER,false,2)
		var copy: String = ["←   PREVIOUS","NEXT   →","CLOSE" if Front.touch else "ESC   CLOSE"][i]
		var wide := HEAVY.get_string_size(copy,HORIZONTAL_ALIGNMENT_LEFT,-1,24).x
		label(NAV[i].get_center().x-wide*.5,NAV[i].get_center().y+9,copy,24,PAPER)


# -1 and 1 turn the file, 2 closes it, 0 does nothing. One pointer owns a press
# until its release, so a canceled or dragged-off tap never turns or closes.
func command(event: InputEvent) -> int:
	if event is InputEventKey:
		if not event.pressed or event.echo:
			return 0
		return {KEY_LEFT:-1,KEY_RIGHT:1,KEY_ESCAPE:2,KEY_E:2,KEY_ENTER:2,KEY_F3:2}.get(event.keycode,0)
	if event.device==InputEvent.DEVICE_ID_EMULATION:
		return 0
	var id := NOBODY
	if event is InputEventScreenTouch:
		id=event.index
	elif event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
		id=-2
	if id==NOBODY:
		return 0
	var canceled: bool=event.is_canceled()
	var hit:=hit_command(event.position)
	if event.pressed and not canceled:
		if pointer==NOBODY and hit:
			pointer=id
			pressed=hit
		return 0
	if pointer!=id:
		return 0
	var result:=pressed if hit==pressed and not canceled else 0
	pointer=NOBODY
	pressed=0
	return result


func hit_command(at: Vector2) -> int:
	var k:=minf(size.x/1280,size.y/720)
	if k<=0:
		return 0
	var point:=get_global_transform_with_canvas().affine_inverse()*at
	point=(point-(size-Vector2(1280,720)*k)*.5)/k
	for i in NAV.size():
		if NAV[i].has_point(point):
			return [-1,1,2][i]
	return 0
