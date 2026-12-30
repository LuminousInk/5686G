extends RefCounted

# The same dispatches and consequences authored in content/story/pages.json.
# Loaded only for a desktop campaign's opening or closing pages.
const PRESS := preload("res://beta/letterpress.gd")
const PLATES := [
	preload("res://beta/print/convoy.svg"),
	preload("res://beta/print/overpass.svg"),
	preload("res://beta/print/gate.svg"),
	preload("res://beta/print/no_six.svg")]
const CAPTIONS := ["The I-35 run","The overpass","The gate"]
var stock: ImageTexture


func paint(art: Control, pages: Array, index: int, turn: float, opening: bool) -> void:
	if not stock:
		stock = PRESS.fibers()
	var row: Dictionary = pages[index]
	var size := art.size
	var pixels := art.get_viewport().get_screen_transform()*size
	var small := pixels.y<=480
	var portrait := size.x<size.y
	var unit := minf(size.x/1280,size.y/720)
	var margin := (36 if small else 64)*unit
	var wide := size.x*(.34 if small else .45)
	var area := Rect2(0,0,wide,size.y)
	if portrait:
		area = Rect2(0,0,size.x,minf(size.y*.39,size.x*.93))
	var end_card := opening and index==pages.size()-1
	var image: Texture2D = PLATES[index] if opening else PLATES.back()
	var heading := String(row.get("head","Brazos Boneyard"))
	var content := String(row.text)
	if end_card:
		heading = content.get_slice(" — ",0)
		content = content.get_slice(" — ",1)
	elif opening:
		heading = CAPTIONS[index]
	art.draw_rect(Rect2(Vector2.ZERO,size),PRESS.DARK)
	PRESS.picture(art,image,area)
	art.draw_texture_rect(stock,area,true)
	var page := Rect2(Vector2(area.size.x,0),Vector2(size.x-area.size.x,size.y))
	if portrait:
		page = Rect2(0,area.size.y,size.x,size.y-area.size.y)
		art.draw_rect(Rect2(page.position,Vector2(size.x,5*unit)),PRESS.GOLD)
	else:
		art.draw_rect(Rect2(page.position,Vector2(5*unit,size.y)),PRESS.GOLD)
	var inner := page.grow(-margin)
	var x := inner.position.x
	var y := inner.position.y
	var bottom := inner.end.y
	var width := inner.size.x
	var meta := roundi((24 if small else 17)*unit)
	var num := "%02d  /  %02d"%[index+1,pages.size()]
	PRESS.label(art,PRESS.MONO,"ACT ONE" if opening else "DISPATCHES",x,y+meta,meta,PRESS.GOLD)
	PRESS.label(art,PRESS.MONO,num,x,y+meta,meta,PRESS.GOLD,width,HORIZONTAL_ALIGNMENT_RIGHT)
	art.draw_rect(Rect2(x,y+meta+18*unit,width,2*unit),PRESS.RULE)
	var large := roundi(55*unit)
	while large>12 and PRESS.TITLE.get_string_size(heading,HORIZONTAL_ALIGNMENT_LEFT,-1,large).x>width:
		large-=1
	var points := roundi((34 if small else 25)*unit)
	var limit := inner.size.y-(large+meta+153*unit)
	var text_height := PRESS.BOOK.get_multiline_string_size(content,HORIZONTAL_ALIGNMENT_LEFT,width,points).y
	while points>14 and text_height>limit:
		points-=1
		text_height = PRESS.BOOK.get_multiline_string_size(content,HORIZONTAL_ALIGNMENT_LEFT,width,points).y
	var space := 18*unit
	var title_y := (y+bottom+large-text_height)*.5-space
	PRESS.label(art,PRESS.TITLE,heading,x,title_y,large,PRESS.MILK)
	art.draw_multiline_string(PRESS.BOOK,Vector2(x,title_y+space+points),content,HORIZONTAL_ALIGNMENT_LEFT,width,points,-1,PRESS.MILK)
	if end_card:
		var controls := "WASD  Move     Left click  Fire     Right click  Aim     R  Reload"
		var small_type := roundi((24 if small else 19)*unit)
		PRESS.label(art,PRESS.BOOK,controls,x,title_y+space+points+64*unit,small_type,PRESS.GOLD,width)
	var caption := "Defend the gate" if end_card else ("Return to the yard" if not opening and index==pages.size()-1 else "Continue")
	var key := Rect2(x,bottom-40*unit,119*unit,42*unit)
	art.draw_rect(key,PRESS.GOLD)
	PRESS.label(art,PRESS.MONO,"ENTER",x,bottom-12*unit,roundi(22*unit),PRESS.DARK,key.size.x,HORIZONTAL_ALIGNMENT_CENTER)
	PRESS.label(art,PRESS.TITLE,caption,key.end.x+18*unit,bottom-11*unit,roundi(27*unit),PRESS.MILK)
	PRESS.wings(art,Vector2(inner.end.x-44*unit,bottom-20*unit),15*unit,PRESS.GOLD)
	if turn<.24:
		art.draw_rect(Rect2(Vector2.ZERO,size),Color(PRESS.DEEP,.8*(1.0-turn/.24)))
