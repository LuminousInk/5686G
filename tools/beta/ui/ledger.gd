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
# Shared design-space rectangles for drawing and pointer hits.
const NAV := [Rect2(264,603,242,96),Rect2(519,603,242,96),Rect2(774,603,242,96)]
var pointer := -3
var pressed_command := 0


func _ready():
	mouse_filter=MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	hide()


func show_file(index:int, payment:=""):
	page=posmod(index,STATIONS.size())
	receipt=payment
	pointer=-3
	pressed_command=0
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
	var body:String=mail.ROUTE[id][2] if found else "No copy on file. Travel to "+STATIONS[page]+" and follow the gold pointer to the amber lamp. Face the box and press E."
	draw_multiline_string(REG,Vector2(310,272),body,HORIZONTAL_ALIGNMENT_LEFT,655,23,-1,INK)
	draw_rect(Rect2(310,512,660,2),INK)
	label(310,557,"RECEIVED    %d / 5"%mail.count(),17,RED)
	var note:String=receipt
	if note.is_empty():
		note="All thirteen accounted for" if mail.count()==5 else "Brazos Boneyard   /   Dead letter office"
	label(548,557,note,18)
	for i in NAV.size():
		var rect: Rect2 = NAV[i]
		draw_rect(rect,Color("222c2ae6"))
		draw_rect(rect,PAPER,false,2)
		var copy: String = ["←  PREVIOUS","NEXT  →","ESC/F3  CLOSE"][i]
		var width := HEAVY.get_string_size(copy,HORIZONTAL_ALIGNMENT_LEFT,-1,24).x
		label(rect.get_center().x-width*.5,rect.get_center().y+8,copy,24,PAPER)


# Input on release, so a synthesized release cannot also trigger gameplay.
# Ignore Godot's emulated mouse/touch twins; accept physical mouse and touch.
func command(event: InputEvent) -> int:
	if event is InputEventKey:
		if event.pressed and not event.echo:
			if event.keycode in [KEY_LEFT,KEY_RIGHT]:
				return -1 if event.keycode==KEY_LEFT else 1
			if event.keycode in [KEY_ESCAPE,KEY_E,KEY_ENTER,KEY_F3]:
				return 2
		return 0
	if event.device==InputEvent.DEVICE_ID_EMULATION:
		return 0
	var id := -3
	var point := Vector2.ZERO
	var down := false
	var canceled := false
	if event is InputEventScreenTouch:
		id=event.index
		point=event.position
		down=event.pressed
		canceled=event.canceled
	elif event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
		id=-2
		point=event.position
		down=event.pressed
	else:
		return 0
	var hit := hit_command(point)
	if down and not canceled:
		if pointer==-3 and hit!=0:
			pointer=id
			pressed_command=hit
		return 0
	if pointer!=id:
		return 0
	var result := pressed_command if hit==pressed_command and not canceled else 0
	pointer=-3
	pressed_command=0
	return result


func hit_command(viewport_point: Vector2) -> int:
	var k := minf(size.x/1280,size.y/720)
	if k<=0:
		return 0
	var point := get_global_transform_with_canvas().affine_inverse()*viewport_point
	point=(point-(size-Vector2(1280,720)*k)*.5)/k
	for i in NAV.size():
		if NAV[i].has_point(point):
			return [-1,1,2][i]
	return 0
