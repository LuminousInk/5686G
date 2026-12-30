extends Control

# The mounted face is the size of a postcard. Condensed lettering keeps
# seven inventory lines, their controls and the current item in view.
const FACE := preload("res://beta/type/BarlowCondensed-Bold.ttf")
const INK := Color("ffb340")
const LIT := Color("ffd877")
const DIM := Color("d78839")
const DARK := Color("160b04")
const RULE := Color("915721")
const SOFT := Color("392108")
const ROW := 37
const COUNT := 7
var game
var spots := []
var stamp := []
var page := {}


func _process(_delta: float) -> void:
	if game.pad.tab<0 or (get_viewport() as SubViewport).render_target_update_mode==SubViewport.UPDATE_DISABLED:
		return
	var state := [game.pad.tab,game.pad.cursor,game.hp,game.ap,game.progress.level(),game.progress.max_hp(),game.bag.count("caps")]
	var next := PadPages.build(game,"pad",game.pad.cursor)
	if stamp!=state or page!=next:
		stamp = state
		page = next
		queue_redraw()


func write(text: String,x: float,y: float,wide: float,points: int,color := INK,side := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	var actual := FACE.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,points).x
	if actual>wide:
		points = maxi(21,floori(points*wide/actual))
		if FACE.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,points).x>wide:
			while text.length()>1 and FACE.get_string_size(text+"…",HORIZONTAL_ALIGNMENT_LEFT,-1,points).x>wide:
				text = text.left(text.length()-1)
			text += "…"
	draw_string(FACE,Vector2(x,y),text,side,wide,points,color)


func _draw() -> void:
	spots.clear()
	if stamp.is_empty() or page.is_empty():
		return
	draw_rect(Rect2(Vector2.ZERO,size),Color("0d0803"))
	header()
	list_rows()
	facts(page.detail)
	commands()
	labels()


func header() -> void:
	write("FIELD PAD",30,59,121,33,LIT)
	draw_rect(Rect2(30,72,636,2),RULE)
	var values := [["LV",str(stamp[4]),166,75],["HP","%d/%d"%[stamp[2],stamp[5]],251,148],
		["AP","%d/100"%stamp[3],408,143],["CAPS",str(stamp[6]),561,105]]
	for pair in values:
		var at: int = pair[2]
		var room: int = pair[3]
		var title := 52 if pair[0]=="CAPS" else 31
		draw_rect(Rect2(at-6,34,2,28),RULE)
		write(pair[0],at+3,58,title,26,DIM)
		write(pair[1],at+title+6,59,room-title-12,28,LIT,HORIZONTAL_ALIGNMENT_RIGHT)


func list_rows() -> void:
	var cursor: int = stamp[1]
	var first := clampi(cursor-COUNT/2,0,maxi(0,page.rows.size()-COUNT))
	var many: bool = page.rows.size()>COUNT
	var wide := 300 if many else 308
	for i in range(first,mini(page.rows.size(),first+COUNT)):
		var row: Dictionary = page.rows[i]
		var strip := Rect2(28,84+(i-first)*ROW,wide,ROW-2)
		var chosen := i==cursor
		var ink := DARK if chosen else (DIM if row.dim else INK)
		if chosen:
			draw_rect(strip,LIT)
		elif i%2==1:
			draw_rect(strip,Color("211103"))
		if row.mark:
			draw_rect(Rect2(strip.position+Vector2(7,13),Vector2(9,9)),ink)
		var width := 0. if not row.value else minf(120,FACE.get_string_size(row.value,HORIZONTAL_ALIGNMENT_LEFT,-1,27).x+12)
		var title := String(row.text).get_slice(" — ",0)
		write(title,49,strip.position.y+27,wide-30-width,29,ink)
		if width>0:
			write(row.value,strip.end.x-width,strip.position.y+27,width-8,27,ink,HORIZONTAL_ALIGNMENT_RIGHT)
		spots.append({"row":i,"rect":strip.grow_individual(0,1,0,1)})
	if many:
		var h: float = 256.*COUNT/page.rows.size()
		draw_rect(Rect2(332,84,4,256),SOFT)
		draw_rect(Rect2(332,84+256.*first/page.rows.size(),4,h),INK)


func facts(entry: Dictionary) -> void:
	var y := 111
	write(entry.title.to_upper(),356,y,310,32,LIT)
	y += 13
	for stat in entry.stats:
		draw_rect(Rect2(357,y,308,1.6),RULE)
		var value: String = stat[1]
		var room := clampf(FACE.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,29).x+14,95,205)
		var ink := DIM if stat.size()>2 and stat[2]==2 else LIT
		write({"DAM":"Damage","VAL":"Value"}.get(stat[0],stat[0]),357,y+28,308-room,27,INK)
		write(value,665-room,y+28,room,29,ink,HORIZONTAL_ALIGNMENT_RIGHT)
		y += 37
	var objective: String = entry.get("lead","")
	if objective:
		y = paragraph(objective,y,INK)+8
	if entry.text:
		paragraph(entry.text,y,DIM if objective else INK)


func paragraph(text: String,y: int,color: Color) -> int:
	var points := 27
	var high := 347-y
	while points>22 and FACE.get_multiline_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,309,points).y>high:
		points -= 1
	var lines := floori(high/FACE.get_height(points))
	if lines<=0:
		return y
	draw_multiline_string(FACE,Vector2(357,y+FACE.get_ascent(points)),text,HORIZONTAL_ALIGNMENT_LEFT,309,points,lines,color)
	return y+ceili(FACE.get_multiline_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,309,points).y)


func commands() -> void:
	draw_rect(Rect2(30,352,636,2),RULE)
	var options: Array = page.keys+[["Tab","Close"]]
	var widths := []
	var total := 0.
	for pair in options:
		var text: String = pair[1] if Front.touch else "%s  %s"%[pair[0].to_upper(),pair[1]]
		var width := FACE.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,26).x+24
		widths.append([pair[0],text,width])
		total += width
	var width := minf(636,total)
	var x := 348-width*.5
	for item in widths:
		var room: float = item[2]*width/total
		write(item[1],x+4,386,room-8,26,LIT,HORIZONTAL_ALIGNMENT_CENTER)
		spots.append({"rect":Rect2(x,355,room,42),"key":item[0]})
		x += room


func labels() -> void:
	var x := 27
	if not Front.touch:
		write("Q",x,432,32,24,DIM,HORIZONTAL_ALIGNMENT_CENTER)
		write("E",637,432,32,24,DIM,HORIZONTAL_ALIGNMENT_CENTER)
		spots.append({"rect":Rect2(x,401,32,43),"key":"Q"})
		spots.append({"rect":Rect2(637,401,32,43),"key":"E"})
		x += 33
	var ratio := (size.x-2*x)/576.
	for i in game.pad.TABS.size():
		var room: float = [132,138,88,98,120][i]*ratio
		var strip := Rect2(x,401,room,43)
		var selected: bool = stamp[0]==i
		if selected:
			draw_rect(strip,INK)
		write(game.pad.TABS[i],x+4,432,room-8,27,DARK if selected else INK,HORIZONTAL_ALIGNMENT_CENTER)
		spots.append({"rect":strip,"tab":i})
		x += room
