extends RefCounted

# The travel poster and punched ticket share a restricted set of printing inks.
const TITLE := preload("res://beta/type/BarlowCondensed-Bold.ttf")
const MONO := preload("res://addons/limbo_console/res/fonts/monaspace_argon_medium.otf")
const BOOK := preload("res://addons/phantom_camera/fonts/Nunito-Regular.ttf")
const BOLD := preload("res://addons/phantom_camera/fonts/Nunito-Black.ttf")
const DARK := Color("10242a")
const DEEP := Color("0c191e")
const SECOND := Color("afc3bb")
const MILK := Color("faeac4")
const GOLD := Color("ffc368")
const RED := Color("963720")
const STOCK := Color("f1d49b")
const RULE := Color("35484a")
const ACT := Rect2(35,143,357,68)
const ART := Rect2(429,0,851,487)
const CARD := Rect2(429,487,851,170)
const STOPS := 254
const STEP := 49


static func fibers() -> Texture2D:
	# Small repeatable paper tile. No per-frame noise or full-screen post effect.
	var rng := RandomNumberGenerator.new()
	rng.seed=1939
	var pixels := PackedByteArray()
	pixels.resize(128*128*4)
	for i in 128*128:
		var ink := DEEP if rng.randi()%2 else MILK
		pixels.encode_u32(i*4,ink.to_abgr32())
		pixels[i*4+3] = rng.randi_range(24,48) if rng.randf()<.055 else rng.randi_range(0,14)
	return ImageTexture.create_from_image(Image.create_from_data(128,128,false,Image.FORMAT_RGBA8,pixels))


static func picture(canvas: Control, image: Texture2D, rect: Rect2) -> void:
	# A package photo, a portrait atlas and a wide print have different bounds.
	var tex := image.get_size()
	var crop := rect.size*minf(tex.x/rect.size.x,tex.y/rect.size.y)
	canvas.draw_texture_rect_region(image,rect,Rect2((tex-crop)*.5,crop))


static func label(canvas: CanvasItem, face: Font, text: String, x: float, y: float, points: int, ink: Color,
		width := -1.0, side := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	canvas.draw_string(face,Vector2(x,y),text,side,width,points,ink)


static func star(canvas: CanvasItem, center: Vector2, radius: float, ink: Color) -> void:
	var points := PackedVector2Array()
	for i in 10:
		points.append(center+Vector2.UP.rotated(i*PI/5)*radius*(1 if i%2==0 else .43))
	canvas.draw_colored_polygon(points,ink)


static func wings(canvas: CanvasItem, center: Vector2, radius: float, ink: Color) -> void:
	star(canvas,center,radius,ink)
	for side in [-1,1]:
		for i in 3:
			var offset := center+Vector2(side*radius*(1.03-i*.06),radius*(i*.32-.32))
			canvas.draw_line(offset,offset+Vector2(radius*side*(1.8-i*.39),0),ink,radius*.14)


static func title(menu) -> void:
	menu.draw_line(Vector2(36,34),Vector2(105,34),GOLD,2)
	menu.draw_line(Vector2(323,34),Vector2(391,34),GOLD,2)
	star(menu,Vector2(123,34),10,GOLD)
	star(menu,Vector2(305,34),10,GOLD)
	label(menu,MONO,"F A L L O U T",135,41,18,GOLD,158,HORIZONTAL_ALIGNMENT_CENTER)
	var points := 91
	while TITLE.get_string_size("LONE STAR",HORIZONTAL_ALIGNMENT_LEFT,-1,points).x>355:
		points-=1
	label(menu,TITLE,"LONE STAR",35,123,points,RED,357,HORIZONTAL_ALIGNMENT_CENTER)
	label(menu,TITLE,"LONE STAR",35,119,points,MILK,357,HORIZONTAL_ALIGNMENT_CENTER)


static func story_ticket(menu) -> void:
	var live: bool = menu.running
	var on: bool = menu.hover==-3
	var paper := Color("ffe8ac") if on else STOCK
	menu.draw_rect(ACT,paper)
	menu.draw_rect(Rect2(ACT.position,Vector2(7,ACT.size.y)),RED)
	for y in [ACT.position.y,ACT.end.y]:
		menu.draw_circle(Vector2(108,y),5,DARK)
	menu.draw_dashed_line(Vector2(108,150),Vector2(108,204),Color("977744"),1,4)
	menu.draw_rect(Rect2(53,158,42,38),RED)
	label(menu,MONO,"ESC" if live else "C",53,184 if live else 186,18 if live else 25,MILK,42,HORIZONTAL_ALIGNMENT_CENTER)
	var text := "Resume" if live else ("Continue Act One" if menu.saved else "Begin Act One")
	var under := ("Act One" if menu.campaign else "Free travel") if live else "Dead Man’s Throttle"
	label(menu,TITLE,text,125,174,28,DARK)
	label(menu,BOOK,under,126,197,17,DARK)
	menu.draw_polyline(PackedVector2Array([Vector2(359,170),Vector2(367,177),Vector2(359,184)]),RED,3,true)


static func board(menu) -> void:
	label(menu,MONO,"TRAVEL" if menu.running else "FREE TRAVEL",37,241,16,GOLD)
	var found: String = "MAIL  %d/5"%menu.mail.count() if menu.mail else "06 STOPS"
	label(menu,MONO,found,230,241,16,SECOND,157,HORIZONTAL_ALIGNMENT_RIGHT)
	for i in menu.STOPS.size():
		var y: int = STOPS+STEP*i
		var active: bool = menu.selected==i
		if active:
			menu.draw_rect(Rect2(35,y,357,46),GOLD)
		elif i!=menu.selected+1:
			menu.draw_line(Vector2(38,y-2),Vector2(389,y-2),RULE)
		label(menu,MONO,"%02d" % (i+1),48,y+29,16,DARK if active else SECOND)
		label(menu,TITLE,menu.STOPS[i][1],91,y+32,26,DARK if active else MILK)
		if i>0 and menu.mail and menu.mail.recovered("river_walk" if i==3 else menu.STOPS[i][0]):
			star(menu,Vector2(328,y+23),9,DARK if active else GOLD)
		if active:
			menu.draw_line(Vector2(352,y+23),Vector2(374,y+23),DARK,2)
			menu.draw_polyline(PackedVector2Array([Vector2(366,y+16),Vector2(374,y+23),Vector2(366,y+30)]),DARK,2,true)
	menu.draw_line(Vector2(38,562),Vector2(389,562),RULE)
	if menu.running:
		label(menu,MONO,"Title now?" if menu.title_confirm else "T  Title screen",45,610,17,GOLD if menu.hover==-1 else MILK)
	elif menu.saved:
		label(menu,MONO,"Shift + C   New run",185,610,15,SECOND)
	label(menu,MONO,"Quit now?" if menu.confirming else "Quit",281 if menu.running else 46,610,17,GOLD if menu.hover==-2 else SECOND)


static func route(menu) -> void:
	var stop = menu.STOPS[menu.selected]
	var job: bool = menu.running and menu.selected==0 and not menu.job.is_empty()
	menu.draw_rect(CARD,STOCK)
	menu.draw_rect(Rect2(429,487,851,6),RED)
	label(menu,MONO,"ACT ONE   /   TEMPLE" if job else stop[2]+"   /   TEXAS",463,526,16,RED)
	if job:
		label(menu,MONO,"Tab  Pad    F3  Mail    L  Optional line test",692,525,15,RED,428,HORIZONTAL_ALIGNMENT_RIGHT)
	label(menu,TITLE,menu.job if job else stop[3],461,573,45,DARK)
	if menu.hint:
		menu.draw_multiline_string(BOLD,Vector2(464,609),menu.hint,HORIZONTAL_ALIGNMENT_LEFT,650,18,2,RED)
	elif job:
		menu.draw_multiline_string(BOOK,Vector2(464,604),menu.objective,HORIZONTAL_ALIGNMENT_LEFT,654,18,2,DARK)
	elif menu.running:
		label(menu,BOOK,"F2   Tracker      F3   Night Mail      Tab   Field Pad      N   Atlas",464,605,18,DARK)
		label(menu,BOOK,"E   Use      H   Eat      R   Reload      B   Build      V   Raid      L   Call the storm",464,631,17,DARK)
	else:
		label(menu,BOOK,stop[4],464,605,20,DARK)
		label(menu,BOOK,stop[5] if menu.selected==0 else "Find the amber courier lamp. Press E to read.",464,633,20,DARK)
	menu.draw_dashed_line(Vector2(1145,497),Vector2(1145,653),Color("95643e"),1.5,6)
	for y in [491,657]:
		menu.draw_circle(Vector2(1145,y),7,DARK)
	wings(menu,Vector2(1213,526),14,RED)
	label(menu,TITLE,"%02d"%(menu.selected+1),1148,600,70,RED,128,HORIZONTAL_ALIGNMENT_CENTER)
	label(menu,MONO,"STOP",1148,627,15,RED,128,HORIZONTAL_ALIGNMENT_CENTER)


static func footer(menu) -> void:
	menu.draw_rect(Rect2(0,657,1280,63),DEEP)
	menu.draw_line(Vector2(0,657),Vector2(1280,657),RULE)
	var keys := [["W / S","Browse"],["ENTER","Travel"],["F4","Sound "+("off" if menu.muted else "on")],["F11","Fullscreen"],["F5","Save"],["F9","Load"]]
	var start := [41,238,451,688,947,1102]
	for i in keys.size():
		var item: Array = keys[i]
		var at: int = start[i]
		var wide := int(MONO.get_string_size(item[0],HORIZONTAL_ALIGNMENT_LEFT,-1,16).x)+17
		menu.draw_rect(Rect2(at,675,wide,28),RULE)
		label(menu,MONO,item[0],at,695,16,MILK,wide,HORIZONTAL_ALIGNMENT_CENTER)
		label(menu,BOOK,item[1],at+wide+11,695,18,SECOND if i<4 else GOLD)


static func paint(menu) -> void:
	picture(menu,menu.images[menu.selected],ART)
	menu.draw_rect(Rect2(0,0,429,657),DARK)
	menu.draw_rect(Rect2(425,0,4,657),GOLD)
	title(menu)
	story_ticket(menu)
	board(menu)
	route(menu)
	menu.draw_texture_rect(menu.paper,Rect2(429,0,851,657),true)
	footer(menu)
	if menu.loading:
		menu.draw_transit(menu.STOPS[menu.selected])
