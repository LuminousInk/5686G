extends RefCounted
# The first page: a name, a picture and three or four words. The travel desk is behind "Explore Texas".
const PICTURE := "res://archive/title/yard.jpg"
const SLOT := "user://relief.v1.json"
const INK := Color("0d0a06")
const LIT := Color("ffb642")
const PLAIN := Color("e9dcc0")
var desk
var at := 0
var picture: Texture2D
var sure := false
# Page of the credits on show, or -1.
var leaf := -1
# The finished yard was chosen, which keeps a save of its own.
var built := false


func _init(owner_desk) -> void:
	desk = owner_desk
	if ResourceLoader.exists(PICTURE):
		picture = load(PICTURE)
	# Somebody coming back wants the yard they left.
	at = 0


func rows() -> Array:
	var list := []
	if FileAccess.file_exists(SLOT):
		list.append(["Continue","continue"])
	list.append(["New story","new"])
	list.append(["Built-up Boneyard","built"])
	list.append(["Explore Texas","explore"])
	list.append(["Credits","credits"])
	list.append(["Quit","quit"])
	return list


func unit() -> float:
	return clampf(minf(desk.size.x/1280,desk.size.y/720),.4,4)


# The existing desk's measured canvas-to-window scale is authoritative.
func compact_frame() -> Dictionary:
	var frame: Dictionary = desk.TOUCH_GEOMETRY.window_metrics(desk)
	if not frame.valid:
		return {}
	var pixels: Vector2 = frame.pixels
	var portrait: bool = pixels.x>=320 and pixels.x<=600 and pixels.y>=480 and pixels.y>pixels.x
	if not frame.compact and not portrait:
		return {}
	return frame


# One physical-pixel rectangle for both drawing and hit testing. Landscape
# uses two columns, reserving the header; portrait uses one full-width list.
func physical_box(i: int, pixels: Vector2, count: int) -> Rect2:
	var columns := 2 if pixels.x>=pixels.y else 1
	var rows_count := ceili(float(count)/columns)
	var top := 74.0 if columns==2 else 104.0
	var margin := 12.0
	var gap := 6.0
	var row_height := minf(54.0,floorf((pixels.y-top-32.0-gap*(rows_count-1))/rows_count))
	var width := floorf((pixels.x-margin*2-gap*(columns-1))/columns)
	return Rect2(margin+(i%columns)*(width+gap),top+floorf(float(i)/columns)*(row_height+gap),width,row_height)


func box(i: int) -> Rect2:
	var frame := compact_frame()
	if not frame.is_empty():
		var pixels: Vector2 = frame.pixels
		var scale: Vector2 = frame.scale
		var rect := physical_box(i,pixels,rows().size())
		return Rect2(rect.position/scale,rect.size/scale)
	var u := unit()
	return Rect2(84*u,desk.size.y*.5+(4+50*i)*u,420*u,48*u)


func draw_compact(frame: Dictionary) -> void:
	var pixels: Vector2 = frame.pixels
	var scale: Vector2 = frame.scale
	desk.draw_set_transform(Vector2.ZERO,0,Vector2.ONE/scale)
	var face := HudArt.font()
	desk.draw_string(face,Vector2(12,27),"FALLOUT",HORIZONTAL_ALIGNMENT_LEFT,-1,17,LIT)
	desk.draw_string(face,Vector2(12,60),"LONE STAR",HORIZONTAL_ALIGNMENT_LEFT,-1,30,PLAIN)
	var list := rows()
	for i in list.size():
		var rect := physical_box(i,pixels,list.size())
		var on := i==at
		desk.draw_rect(rect,Color(INK,.88))
		desk.draw_rect(rect,LIT if on else Color(PLAIN,.45),false,2 if on else 1)
		var ink := LIT if on else PLAIN
		if on and sure:
			desk.draw_string(face,rect.position+Vector2(12,17),"Start over?",HORIZONTAL_ALIGNMENT_LEFT,rect.size.x-24,14,ink)
			desk.draw_string(face,rect.position+Vector2(12,35),"This replaces your saved yard",HORIZONTAL_ALIGNMENT_LEFT,rect.size.x-24,12,ink)
		else:
			desk.draw_string(face,rect.position+Vector2(12,rect.size.y*.5+6),list[i][0],HORIZONTAL_ALIGNMENT_LEFT,rect.size.x-24,17,ink)
	if desk.hint:
		desk.draw_multiline_string(face,Vector2(12,pixels.y-18),desk.hint,HORIZONTAL_ALIGNMENT_LEFT,pixels.x-24,12,2,LIT)
	desk.draw_set_transform(Vector2.ZERO,0,Vector2.ONE)


func draw() -> void:
	var u := unit()
	desk.draw_rect(Rect2(Vector2.ZERO,desk.size),INK)
	if leaf>=0:
		var words: Array = FrontWords.pages()[leaf]
		for i in words.size():
			desk.draw_string(HudArt.font(),Vector2(84*u,(90+34*i)*u),words[i],HORIZONTAL_ALIGNMENT_LEFT,desk.size.x-168*u,roundi(20*u),LIT if String(words[i]).begins_with("Enter)") else PLAIN)
		return
	if picture:
		var tex := picture.get_size()
		var crop := Vector2(minf(tex.x,tex.y*desk.size.x/desk.size.y),minf(tex.y,tex.x*desk.size.y/desk.size.x))
		desk.draw_texture_rect_region(picture,Rect2(Vector2.ZERO,desk.size),Rect2((tex-crop)*.5,crop))
		# Dark enough on the left to read on, nothing over the rest.
		var dark := Color(INK,.86)
		var none := Color(INK,0)
		desk.draw_polygon(PackedVector2Array([Vector2.ZERO,Vector2(desk.size.x*.62,0),Vector2(desk.size.x*.62,desk.size.y),Vector2(0,desk.size.y)]),PackedColorArray([dark,none,none,dark]))
	var frame := compact_frame()
	if not frame.is_empty():
		draw_compact(frame)
		return
	var face := HudArt.font()
	desk.draw_string(face,Vector2(88*u,desk.size.y*.5-96*u),"FALLOUT",HORIZONTAL_ALIGNMENT_LEFT,-1,roundi(26*u),LIT)
	desk.draw_string(face,Vector2(84*u,desk.size.y*.5-28*u),"LONE STAR",HORIZONTAL_ALIGNMENT_LEFT,-1,roundi(74*u),PLAIN)
	var list := rows()
	for i in list.size():
		var place := box(i)
		var on := i==at
		if on:
			desk.draw_rect(Rect2(place.position+Vector2(0,10*u),Vector2(4*u,30*u)),LIT)
		var words: String = "Start over? This replaces your saved yard" if on and sure else list[i][0]
		desk.draw_string(face,place.position+Vector2(20*u,36*u),words,HORIZONTAL_ALIGNMENT_LEFT,-1,roundi((20 if on and sure else 30)*u),LIT if on else Color(PLAIN,.8))
	if desk.hint:
		desk.draw_string(face,Vector2(88*u,desk.size.y-44*u),desk.hint,HORIZONTAL_ALIGNMENT_LEFT,-1,roundi(20*u),LIT)


func choose(i: int) -> void:
	if i!=at:
		at = i
		sure = false
		desk.sound.emit()
		desk.queue_redraw()


func act() -> void:
	match String(rows()[at][1]):
		"continue":
			built = false
			desk.resumed.emit()
		"new":
			if FileAccess.file_exists(SLOT) and not sure:
				sure = true
				desk.queue_redraw()
				return
			sure = false
			desk.picked.emit(0)
		"built":
			built = true
			desk.resumed.emit()
		"explore":
			desk.exploring = true
			desk.selected = 1
			desk.queue_redraw()
		"credits":
			leaf = 0
			desk.queue_redraw()
		"quit": desk.quit_requested.emit()


# What to do on arrival with a yard that already exists, and what to say.
func welcome(game) -> String:
	if built:
		return YardShow.raise(game)
	return "Welcome back" if game.saves.load_game() else "That save would not open"


func turn_page(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_ESCAPE:
		leaf = -1
	elif (event is InputEventMouseButton and event.pressed) or (event is InputEventKey and event.pressed and not event.echo):
		leaf = leaf+1 if leaf+1<FrontWords.pages().size() else -1
	desk.queue_redraw()


func handle(event: InputEvent) -> void:
	if leaf>=0:
		turn_page(event)
		return
	if event is InputEventMouse:
		var point: Vector2 = event.position
		if not compact_frame().is_empty():
			point = desk.get_global_transform_with_canvas().affine_inverse()*point
		for i in rows().size():
			if box(i).has_point(point):
				choose(i)
				if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
					act()
				return
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_UP,KEY_W: choose(posmod(at-1,rows().size()))
			KEY_DOWN,KEY_S: choose((at+1)%rows().size())
			KEY_ENTER,KEY_KP_ENTER,KEY_SPACE: act()
