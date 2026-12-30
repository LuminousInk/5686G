extends Control

signal picked(index: int)
signal play_act(restart: bool)
signal to_title
signal back
signal quit_requested
signal sound

const STOPS = [
	["yard_overview","Brazos Boneyard","TEMPLE","Hold the line","Loot the depot and fortify three approaches.","V starts a raid. Press L to call the storm."],
	["capitol","New Austin","CAPITOL","Capitol steps","Follow the avenue to the star on the facade.","Use F for your headlamp in the shadows."],
	["mission","Mission San José","SAN ANTONE","Sanctuary","Cross the courtyard to the old bell tower.","Look for the enclosed cloister beyond the arch."],
	["walk","River Walk","SAN ANTONE","Below the streets","Take the lower path beside the water.","Look up for the footbridges across the channel."],
	["stockyards","Fort Worth","STOCKYARDS","Cattle country","Head north beneath the Stock Yards sign.","The truck is parked along the approach."],
	["dealey","Dallas","DEALEY","Ground zero","Look up through the storm for Reunion Tower.","Explore the blast zone on foot."]
]
const TOUCH_GEOMETRY = preload("res://beta/desk_touch_geometry.gd")
const PRESS = preload("res://beta/letterpress.gd")
const GOLD = PRESS.GOLD
const MILK = PRESS.MILK
const INK = PRESS.DARK
const DIM = PRESS.SECOND
const HEAVY = PRESS.TITLE
const NORMAL = PRESS.BOOK
var paper: Texture2D
var images := []
var mail
var selected := 0
var opened := true
var running := false
var campaign := false
var job := ""
var objective := ""
var saved := false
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
var title_confirm := false
var new_confirm := false


func _ready():
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_repeat = TEXTURE_REPEAT_ENABLED
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	paper = PRESS.fibers()
	saved = preload("res://beta/campaign.gd").saved()
	images.resize(STOPS.size())
	resized.connect(queue_redraw)
	get_window().size_changed.connect(queue_redraw)


func label(x, y, value, px := 16, color := MILK, font := HEAVY):
	PRESS.label(self,font,value,x,y,px,color)


func ratio() -> float:
	return minf(size.x/1280,size.y/720)


func present(game) -> void:
	campaign = game.director.campaign
	job = ""
	objective = ""
	if not campaign:
		return
	var story: Story = game.story
	if story.tracked and story.live(story.tracked):
		var id := story.guide(story.tracked)
		job = String(story.specs[id].title).get_slice(" — ",0)
		objective = story.objective(id)


func _draw():
	if not opened:
		# Artwork is only needed while the desk is visible.
		images.fill(null)
		return
	if not images[selected]:
		var id: String = STOPS[selected][0]
		var photo := preload("res://beta/media.gd").preview(id)
		# A staged city photograph takes precedence over the local print.
		if photo.resource_path=="res://world/texas.png":
			photo = load("res://beta/print/"+id+".svg")
		images[selected] = photo
	draw_rect(Rect2(Vector2.ZERO,size),INK)
	var frame := TOUCH_GEOMETRY.window_metrics(self)
	if not loading and frame.compact:
		draw_compact(frame.pixels,1.0/frame.scale.x)
		return
	draw_set_transform((size-Vector2(1280,720)*ratio())*.5,0,Vector2.ONE*ratio())
	PRESS.paint(self)


func begin_travel():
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
	if not returning and not cancelled:
		label(524,514,"[ ESC ]   Cancel travel",17,GOLD)


func reset_choice():
	if confirming or title_confirm or new_confirm:
		hint=""
	confirming=false
	title_confirm=false
	new_confirm=false
	queue_redraw()


func confirm_title():
	if title_confirm:
		to_title.emit()
		return
	reset_choice()
	title_confirm=true
	hint="Unsaved progress will be lost. Select Title again to leave."


func play(restart := false):
	if running:
		reset_choice()
		back.emit()
	elif restart and saved and not new_confirm:
		reset_choice()
		new_confirm=true
		hint="Shift + C again starts a new run. A backup of this run will be kept."
	else:
		reset_choice()
		play_act.emit(restart)


func hit(pos: Vector2) -> int:
	if TOUCH_GEOMETRY.window_metrics(self).compact:
		return TOUCH_GEOMETRY.pointer_row(self,pos,running)
	pos=(pos-(size-Vector2(1280,720)*ratio())*.5)/ratio()
	if PRESS.ACT.has_point(pos):
		return -3
	if pos.x>=35 and pos.x<392:
		if pos.y>=254 and pos.y<548:
			return int((pos.y-254)/49)
		if pos.y>=583 and pos.y<623:
			if running and pos.x<206:
				return -1
			var left := 281 if running else 46
			if pos.x>=left-8 and pos.x<left+(101 if confirming else 53):
				return -2
			if saved and not running and pos.x>=185:
				return -4
	return -10


func handle(event):
	if loading:
		if event is InputEventKey and event.pressed and event.keycode==KEY_ESCAPE and not returning:
			cancelled = true
			queue_redraw()
		return
	if event is InputEventMouse:
		var row := hit(event.position)
		if row!=hover:
			reset_choice()
			hover = row
			if row>=0:
				choose(row)
		if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
			if row>=0:
				picked.emit(row)
			elif row==-3 or row==-4:
				play(row==-4)
			elif row==-1:
				confirm_title() if running else back.emit()
			elif row==-2:
				if running and not confirming:
					confirming=true
					hint="Unsaved progress will be lost. Click again to quit."
					queue_redraw()
				else:
					quit_requested.emit()
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode==KEY_T and running:
			confirm_title()
			return
		if event.keycode==KEY_C and not running:
			play(event.shift_pressed)
			return
		reset_choice()
		match event.keycode:
			KEY_F5,KEY_F9:
				hint="Resume on foot to save or load." if running else "Enter a destination first, then press F9 to load."
			KEY_UP,KEY_W: choose(posmod(selected-1,STOPS.size()))
			KEY_DOWN,KEY_S: choose((selected+1)%STOPS.size())
			KEY_ENTER,KEY_KP_ENTER,KEY_SPACE: picked.emit(selected)
			KEY_ESCAPE,KEY_F1: back.emit()


func choose(i):
	if selected!=i:
		selected=i
		hint=""
		sound.emit()
		queue_redraw()


# Keep geometry in physical pixels for touch, then draw type at the canvas
# resolution. Scaling a tiny cached glyph with draw_set_transform blurs it.
func logical(box: Rect2, unit: float) -> Rect2:
	return Rect2(box.position*unit,box.size*unit)


func draw_compact(pixels: Vector2, unit: float) -> void:
	var g := TOUCH_GEOMETRY.layout(pixels)
	var pane := logical(g.right,unit)
	var stop = STOPS[selected]
	var picture := Rect2(pane.position,Vector2(pane.size.x,pane.size.y-142*unit))
	PRESS.picture(self,images[selected],picture)
	draw_rect(Rect2(pane.position,Vector2(110,30)*unit),INK)
	label(pane.position.x+10*unit,23*unit,"LONE STAR",roundi(22*unit),GOLD)
	var y := picture.end.y+23*unit
	var mission := running and selected==0 and not job.is_empty()
	var copy: String = hint if hint else (objective if mission else stop[4])
	var width := pane.size.x-18*unit
	PRESS.label(self,HEAVY,job if mission else stop[3],pane.position.x+9*unit,y,roundi((18 if mission else 21)*unit),MILK,width)
	var body := roundi(14*unit)
	while body>roundi(11*unit) and NORMAL.get_multiline_string_size(copy,HORIZONTAL_ALIGNMENT_LEFT,width,body).y>65*unit:
		body-=1
	draw_multiline_string(NORMAL,Vector2(pane.position.x+9*unit,y+18*unit),copy,
		HORIZONTAL_ALIGNMENT_LEFT,width,body,4,GOLD if hint else MILK)
	for i in STOPS.size():
		var rect := logical(g.rows[i],unit)
		var active := selected==i
		draw_rect(rect,GOLD if active else PRESS.DEEP)
		draw_rect(rect,PRESS.RULE,false,unit)
		var mid := rect.get_center().y+6*unit
		label(rect.position.x+9*unit,mid,"%02d"%(i+1),roundi(13*unit),INK if active else DIM,PRESS.MONO)
		label(rect.position.x+35*unit,mid,STOPS[i][1],roundi(19*unit),INK if active else MILK)
		if i>0 and mail and mail.recovered("river_walk" if i==3 else STOPS[i][0]):
			PRESS.star(self,Vector2(rect.end.x-17*unit,rect.get_center().y),7*unit,INK if active else GOLD)
	if running:
		draw_compact_button(g.resume,"Resume",hover==-3,unit)
	var quit_rect: Rect2 = g.quit_running if running else g.quit_initial
	draw_compact_button(quit_rect,"Quit now?" if confirming else "Quit",hover==-2,unit)
	if running:
		draw_compact_button(g.action,"Title now?" if title_confirm else "Title screen",hover==-1,unit)
	else:
		draw_compact_button(g.action,"Continue Act One" if saved else "Begin Act One",true,unit)


func draw_compact_button(box: Rect2, caption: String, active: bool, unit: float) -> void:
	var rect := logical(box,unit)
	draw_rect(rect,PRESS.STOCK if active else PRESS.RULE)
	PRESS.label(self,HEAVY,caption,rect.position.x,rect.get_center().y+7*unit,roundi(21*unit),
		INK if active else MILK,rect.size.x,HORIZONTAL_ALIGNMENT_CENTER)
