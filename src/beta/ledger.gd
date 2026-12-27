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


func _ready():
	mouse_filter=MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	hide()


func show_file(index:int, payment:=""):
	page=posmod(index,STATIONS.size())
	receipt=payment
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
	if id=="river_walk" and mail.game.corridor.south.secured():
		body += "\n\nWatch report   •   The sisters lit both lamps. The mailboat crossed safely."
	draw_multiline_string(REG,Vector2(310,272),body,HORIZONTAL_ALIGNMENT_LEFT,655,23,-1,INK)
	draw_rect(Rect2(310,512,660,2),INK)
	label(310,557,"RECEIVED    %d / 5"%mail.count(),17,RED)
	var note:String=receipt
	if note.is_empty():
		note="All thirteen accounted for" if mail.count()==5 else "Brazos Boneyard   /   Dead letter office"
	label(548,557,note,18)
	label(350,648,"←   PREVIOUS          →   NEXT          F3   JOURNAL          ESC   CLOSE",17,PAPER)
