class_name PadInk
extends Control

# Shared page drawing. One ink, thin rules, boxed selection. Rows record click targets.
var spots := []
var small := 16
var dim := .7
var stroke := 2.


func box_line(box: Rect2, fade := 1.0) -> void:
	for side: Rect2 in [Rect2(box.position,Vector2(box.size.x,stroke)),
			Rect2(box.position.x,box.end.y-stroke,box.size.x,stroke),
			Rect2(box.position,Vector2(stroke,box.size.y)),
			Rect2(box.end.x-stroke,box.position.y,stroke,box.size.y)]:
		HudArt.line(self,side,fade)


# A rule that turns down at its right end, as on the page header and item cells.
func bracket(box: Rect2, drop := 12.0) -> void:
	HudArt.line(self,Rect2(box.position,Vector2(box.size.x,stroke)))
	HudArt.line(self,Rect2(box.end.x-stroke,box.position.y,stroke,drop))


func draw_rows(box: Rect2, rows: Array, chosen: int, side := -1, min_height := 0., label := Callable()) -> void:
	var tall := maxf(small+13.0,min_height)
	if chosen<0:
		tall = minf(tall,box.size.y/rows.size())
	var fit := maxi(1,int(box.size.y/tall))
	var start := clampi(chosen-fit/2,0,maxi(0,rows.size()-fit))
	for i in range(start,mini(rows.size(),start+fit)):
		var row: Dictionary = rows[i]
		var strip := Rect2(box.position.x,box.position.y+(i-start)*tall,box.size.x,tall-3)
		if i==chosen:
			draw_rect(strip,Color(HudArt.INK,.16))
			box_line(strip)
		if chosen>=0 or side>=0:
			spots.append({"rect":strip,"row":i} if side<0 else {"rect":strip,"row":i,"pane":side})
		var fade := dim if row.dim else 1.0
		var base := strip.position+Vector2(0,roundf((strip.size.y+small*.68)*.5))
		if row.mark:
			HudArt.line(self,Rect2(strip.position.x+8,roundf(strip.get_center().y)-4,8,8),fade)
		if label.is_valid():
			label.call(self,strip,row,fade)
			continue
		var room := HudArt.font().get_string_size(row.value,HORIZONTAL_ALIGNMENT_LEFT,-1,small).x+18
		# A long name steps down a little before it is cut.
		var fit_wide := strip.size.x-room-26
		var long := HudArt.font().get_string_size(row.text,HORIZONTAL_ALIGNMENT_LEFT,-1,small).x
		HudArt.write(self,base+Vector2(24,0),row.text,maxi(roundi(small*.72),mini(small,floori(small*fit_wide/maxf(1,long)))),fade,fit_wide)
		HudArt.write(self,base,row.value,small,fade,strip.size.x-10,HORIZONTAL_ALIGNMENT_RIGHT)
	if start>0:
		arrow(Vector2(box.end.x+8,box.position.y+8),-1)
	if start+fit<rows.size():
		arrow(Vector2(box.end.x+8,box.position.y+fit*tall-8),1)


func arrow(at: Vector2, way: int) -> void:
	draw_colored_polygon(PackedVector2Array([at+Vector2(-5,-3*way),at+Vector2(5,-3*way),at+Vector2(0,5*way)]),HudArt.INK)


# Item facts sit in ruled cells, two across, like a printed card.
func draw_detail(box: Rect2, detail: Dictionary) -> void:
	var y := box.position.y
	if detail.has("flag"):
		var high := small*3.0
		draw_texture_rect(detail.flag,Rect2(box.position.x,y,high*1.5,high),false)
		HudArt.write(self,Vector2(box.position.x+high*1.5+14,y+small+2),detail.title,small,1,box.size.x-high*1.5-14)
		HudArt.write(self,Vector2(box.position.x+high*1.5+14,y+small*2.4+2),detail.owner,small,dim,box.size.x-high*1.5-14)
		y += high+10
	if detail.has("lead"):
		y = paragraph(Vector2(box.position.x,y),detail.lead,box.size.x,1,box.end.y)+small
	var cell := (box.size.x-14)*.5
	var tall := small+15.0
	var narrow := []
	var broad := []
	for stat in detail.stats:
		var need := HudArt.font().get_string_size(stat[0]+"  "+stat[1],HORIZONTAL_ALIGNMENT_LEFT,-1,small).x+16
		(narrow if need<=cell else broad).append(stat)
	for i in narrow.size():
		fact(Rect2(box.position.x+(i%2)*(cell+14),y+(i/2)*tall,cell,tall),narrow[i])
	y += ceili(narrow.size()/2.0)*tall
	for stat in broad:
		fact(Rect2(box.position.x,y,box.size.x,tall),stat)
		y += tall
	paragraph(Vector2(box.position.x,y+4),detail.text,box.size.x,1 if detail.stats else dim,box.end.y)


func fact(box: Rect2, stat: Array) -> void:
	if box.end.y>size.y:
		return
	bracket(box,small+4.0)
	var fade: float = dim if stat.size()>2 and stat[2]==2 else 1.0
	HudArt.write(self,box.position+Vector2(0,small+5),stat[0],small,fade)
	HudArt.write(self,box.position+Vector2(0,small+5),stat[1],small,fade,box.size.x-10,HORIZONTAL_ALIGNMENT_RIGHT)


func paragraph(from: Vector2, text: String, width: float, fade: float, limit: float, side := HORIZONTAL_ALIGNMENT_LEFT) -> float:
	var face := HudArt.font()
	var high := face.get_height(small)
	var lines := maxi(0,int((limit-from.y)/high))
	if text.is_empty() or lines==0:
		return from.y
	# What does not fit is dropped by the sentence, never mid-thought.
	while face.get_multiline_string_size(text,side,width,small).y>lines*high+1 and text.rstrip(".").rfind(". ")>0:
		text = text.left(text.rstrip(".").rfind(". ")+1)
	var base := from+Vector2(0,face.get_ascent(small))
	draw_multiline_string(face,base+Vector2.ONE,text,side,width,small,lines,Color(HudArt.SHADOW,HudArt.SHADOW.a*fade))
	draw_multiline_string(face,base,text,side,width,small,lines,Color(HudArt.INK,fade))
	return from.y+minf(face.get_multiline_string_size(text,side,width,small).y,lines*high)
