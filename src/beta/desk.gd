extends Control

signal picked(index: int)
signal back
signal quit_requested
signal sound
signal resumed

const STOPS = [
	["yard_overview","Brazos Boneyard","TEMPLE","Hold the line","Loot the depot and fortify three approaches.","Press V to start a raid when you're ready."],
	["capitol","New Austin","CAPITOL","Capitol steps","Follow the avenue to the star on the facade.","Use F for your headlamp in the shadows."],
	["mission","Mission San José","SAN ANTONE","Sanctuary","Cross the courtyard to the old bell tower.","Look for the enclosed cloister beyond the arch."],
	["walk","River Walk","SAN ANTONE","Below the streets","Take the lower path beside the water.","Look up for the footbridges across the channel."],
	["stockyards","Fort Worth","STOCKYARDS","Cattle country","Head north beneath the Stock Yards sign.","The truck is parked along the approach."],
	["dealey","Dallas","DEALEY","Ground zero","Look up through the storm for Reunion Tower.","Explore the blast zone on foot."]
]
const TOUCH_GEOMETRY = preload("res://beta/desk_touch_geometry.gd")
const COMPACT = preload("res://beta/desk_compact.gd")
const LOADING = preload("res://beta/desk_loading.gd")
const GOLD = Color("ffca72")
const MILK = Color("f8efd8")
const INK = Color("10191b")
const DIM = Color("a7b5ac")
const HEAVY = preload("res://addons/phantom_camera/fonts/Nunito-Black.ttf")
const NORMAL = preload("res://addons/phantom_camera/fonts/Nunito-Regular.ttf")
var images := []
var mail
var selected := 0
var opened := true
var running := false
var in_story := false
var exploring := false
var front_page := preload("res://beta/title_page.gd").new(self)
var loading := false
var cancelled := false
var returning := false
var sector_count := Vector2i.ZERO
var block_count := Vector2i.ZERO
var planning := false
var entries := 0
var stage := ""
var muted := false
var hint := ""
var hover := -10
var confirming := false
var touch_owner := -1
var touch_pressed_row := -10
var shade := GradientTexture2D.new()


func _ready():
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	for row in STOPS:
		images.append(preload("res://beta/media.gd").preview(row[0]))
	shade.gradient = Gradient.new()
	shade.gradient.colors = PackedColorArray([Color("10191b00"),Color("091013ff")])
	shade.fill_to = Vector2.DOWN
	resized.connect(queue_redraw)
	get_window().size_changed.connect(queue_redraw)

func label(x, y, value, px := 16, color := MILK, font := HEAVY):
	draw_string(font,Vector2(x,y),value,HORIZONTAL_ALIGNMENT_LEFT,-1,px,color)

func star(center: Vector2, radius: float, color: Color):
	var points := PackedVector2Array()
	for i in 10:
		points.append(center+Vector2.UP.rotated(i*PI/5)*radius*(1 if i%2==0 else .43))
	draw_colored_polygon(points,color)

func ratio() -> float:
	return minf(size.x/1280,size.y/720)


func campaign_entry() -> bool:
	return not running and not loading


# From the title a phone has no Escape key, so the desk needs its own way back.
func can_leave() -> bool:
	return running or (exploring and LOADING.touch_loading())


func leave_caption() -> String:
	var words := "Resume" if running else "Back to title"
	return words if LOADING.touch_loading() else "[ ESC ]   "+words


# What to look for at the chosen stop, naming only controls this player has.
func tip() -> String:
	var touch: bool = LOADING.touch_loading()
	if selected==0:
		return "Tap BELL to start a raid when you're ready." if touch and not campaign_entry() else display_stop(0)[5]
	return "Look for the amber courier lamp." if touch else "Look for the amber courier lamp. Press E to read."


func display_stop(i: int) -> Array:
	return LOADING.display_stop(STOPS,i,campaign_entry())


func _draw():
	if not opened:
		if Front.touch or in_story:
			return
		draw_rect(Rect2(20,16,376,28),Color("0d171acc"))
		label(31,36,"F1   /   TRAVEL       F2   /   TRACK       F3   /   MAIL",14,GOLD)
		return
	if campaign_entry() and not exploring:
		front_page.draw()
		return
	# A0 owns loading, rollback and cancel UI; leave its transit draw intact.
	var frame := TOUCH_GEOMETRY.window_metrics(self)
	if not loading and frame.compact:
		var pixel_to_canvas: Vector2 = Vector2.ONE/frame.scale
		draw_set_transform(Vector2.ZERO,0,pixel_to_canvas)
		COMPACT.draw_compact(self,frame.pixels)
		return
	draw_rect(Rect2(Vector2.ZERO,size),INK)
	draw_set_transform((size-Vector2(1280,720)*ratio())*.5,0,Vector2.ONE*ratio())
	var stop = display_stop(selected)
	var image_rect := Rect2(427,0,853,660)
	var tex: Vector2 = images[selected].get_size()
	if tex.x >= 1105.0 and tex.y >= 720.0:
		draw_texture_rect_region(images[selected], image_rect, Rect2(175,0,930,720))
	else:
		var crop := Vector2(minf(tex.x,tex.y*image_rect.size.x/image_rect.size.y),
			minf(tex.y,tex.x*image_rect.size.y/image_rect.size.x))
		draw_texture_rect_region(images[selected],image_rect,Rect2((tex-crop)*.5,crop))
	draw_texture_rect(shade,Rect2(427,334,853,326),false)
	draw_rect(Rect2(423,0,4,660),GOLD)
	star(Vector2(61,53),17,GOLD)
	label(91,60,"F  A  L  L  O  U  T",19,GOLD)
	label(38,141,"LONE STAR",65)
	label(46,179,"TEXAS    /    FIELD EDITION     +     BETA",15,DIM)
	draw_line(Vector2(46,203),Vector2(378,203),Color("415051"))
	label(46,237,"NIGHT MAIL     /     %d OF 5 FOUND"%mail.count() if mail else ("CAMPAIGN  /  FREE EXPLORE" if campaign_entry() else "SELECT A DESTINATION"),15,GOLD)
	for i in STOPS.size():
		var y := 254+49*i
		if selected == i:
			draw_rect(Rect2(35,y,352,45),GOLD)
		label(48,y+29,"0%d" % (i+1),15,INK if selected==i else DIM)
		label(93,y+30,display_stop(i)[1],21,INK if selected==i else MILK)
		if i>0 and mail and mail.recovered("river_walk" if i==3 else STOPS[i][0]):
			star(Vector2(321,y+22),9,INK if selected==i else GOLD)
		if selected == i:
			label(353,y+29,">",20,INK)
	if loading:
		draw_transit(stop)
		# Keep the authored transit art and meters unchanged; add a separate touch action.
		if LOADING.touch_loading() and not returning and not cancelled:
			draw_set_transform(Vector2.ZERO)
			LOADING.draw_cancel_target(self)
		return
	if can_leave():
		label(46,610,leave_caption(),18,GOLD if hover==-1 else MILK)
	label(281 if can_leave() else 46,610,"Quit now?" if confirming else "Quit",18,GOLD if hover==-2 else DIM)
	draw_rect(Rect2(471,465,40,3),GOLD)
	label(472,499,"0%d    /    %s" % [selected+1,stop[2]],17,GOLD)
	label(470,555,stop[3],46)
	label(473,592,stop[4],21,MILK,NORMAL)
	label(473,620,tip(),21,MILK,NORMAL)
	draw_rect(Rect2(0,660,1280,60),Color("091013"))
	if LOADING.touch_loading():
		label(45,697,"Tap a destination to travel",17)
	else:
		label(45,697,"ENTER   Travel        W / S   Browse        F11   Fullscreen        F4   Sound "+("off" if muted else "on"),17)
		label(849,697,"ON FOOT     /     F5   Save      F9   Load",17,GOLD)
	if hint:
		draw_rect(Rect2(427,0,853,72),INK)
		label(471,44,hint,20,GOLD)


func begin_travel():
	_clear_touch()
	loading = true
	returning = false
	cancelled = false
	confirming = false
	sector_count = Vector2i.ZERO
	block_count = Vector2i.ZERO
	entries = 0
	planning = true
	stage = "Preparing route"
	queue_redraw()


func meter(y: int, title: String, counts: Vector2i, waiting := false):
	label(524,y,title,17,DIM)
	label(928,y,"PLANNING" if waiting else "%d  /  %d"%[counts.x,counts.y],17,GOLD)
	draw_rect(Rect2(524,y+16,520,6),Color("415051"))
	if not waiting:
		var part := float(counts.x)/counts.y if counts.y else 1.
		draw_rect(Rect2(524,y+16,520*part,6),GOLD)


func draw_transit(stop):
	draw_rect(Rect2(0,0,1280,720),Color("08141797"))
	draw_rect(Rect2(475,170,655,370),INK)
	draw_rect(Rect2(475,170,4,370),GOLD)
	label(524,220,"RETURNING" if returning else "IN TRANSIT",16,GOLD)
	label(522,268,stop[1],36)
	meter(320,"SECTORS     /     %d objects queued"%entries,sector_count,stage=="Preparing route")
	meter(390,"CITY BLOCKS",block_count,planning)
	label(524,470,"Cancelling travel" if cancelled else stage,21,MILK,NORMAL)
	if not returning and not cancelled and not LOADING.touch_loading():
		label(524,514,"[ ESC ]   Cancel travel",17,GOLD)


func cancel_target() -> Rect2:
	return LOADING.cancel_target(self)


# Shared exact row geometry and activation for existing mouse and new
# explicitly owned touch. No destination/game state outside existing signals.
func pointer_row(point: Vector2) -> int:
	var row := -10
	if TOUCH_GEOMETRY.window_metrics(self).compact:
		row=TOUCH_GEOMETRY.pointer_row(self,point,can_leave())
	else:
		var pos: Vector2 = (point-(size-Vector2(1280,720)*ratio())*.5)/ratio()
		if pos.x>=35 and pos.x<387:
			if pos.y>=254 and pos.y<548:
				row = int((pos.y-254)/49)
			elif pos.y>=583 and pos.y<623:
				if can_leave() and pos.x<206:
					row=-1
				var left := 281 if can_leave() else 46
				if pos.x>=left-8 and pos.x<left+(101 if confirming else 53):
					row=-2
	return row


func pointer_hover(row: int) -> void:
	if row!=hover:
		if confirming and row!=-2:
			confirming=false
		hint=""
		hover = row
		if row>=0:
			choose(row)
		queue_redraw()


func pointer_activate(row: int) -> void:
	if row>=0:
		picked.emit(row)
	elif row==-1:
		exploring = false
		back.emit()
	elif row==-2:
		if running and not confirming:
			confirming=true
			hint="Unsaved progress will be lost. Click again to quit."
			queue_redraw()
		else:
			quit_requested.emit()


func _clear_touch() -> void:
	touch_owner = -1
	touch_pressed_row = -10


func _touch(event: InputEvent) -> void:
	# Emulated mouse already owns this route when enabled. Do not send
	# duplicate signals on legacy configurations which use that adapter.
	if Input.emulate_mouse_from_touch:
		return
	if event is InputEventScreenTouch:
		if event.canceled:
			if event.index==touch_owner:
				_clear_touch()
			return
		if event.pressed:
			if touch_owner>=0:
				return
			touch_owner = event.index
			touch_pressed_row = pointer_row(event.position)
			return
		if event.index!=touch_owner:
			return
		var pressed_row := touch_pressed_row
		var release_row := pointer_row(event.position)
		_clear_touch()
		if pressed_row==-10 or release_row!=pressed_row:
			return
		# Selection and existing activation occur only on a successful
		# same-owner/same-target release, never on a canceled/foreign finger.
		pointer_hover(release_row)
		pointer_activate(release_row)
	elif event is InputEventScreenDrag and event.index==touch_owner:
		if pointer_row(event.position)!=touch_pressed_row:
			touch_pressed_row = -10


func handle(event):
	if loading:
		_clear_touch()
		if returning or cancelled:
			return
		if LOADING.cancel_pressed(self,event):
			cancelled = true
			queue_redraw()
		return
	if campaign_entry() and not exploring:
		_clear_touch()
		front_page.handle(event)
		return
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		_touch(event)
		return
	if event is InputEventMouse:
		var row := pointer_row(event.position)
		pointer_hover(row)
		if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
			_clear_touch()
			pointer_activate(row)
	if event is InputEventKey and event.pressed and not event.echo:
		_clear_touch()
		confirming=false
		match event.keycode:
			KEY_F5,KEY_F9:
				hint="Resume on foot to save or load." if running else "Enter a destination first, then press F9 to load."
				queue_redraw()
			KEY_UP,KEY_W: choose(posmod(selected-1,STOPS.size()))
			KEY_DOWN,KEY_S: choose((selected+1)%STOPS.size())
			KEY_ENTER,KEY_KP_ENTER,KEY_SPACE: picked.emit(selected)
			KEY_ESCAPE,KEY_F1:
				exploring = false
				queue_redraw()
				back.emit()


func choose(i):
	if selected!=i:
		selected=i
		hint=""
		sound.emit()
		queue_redraw()
