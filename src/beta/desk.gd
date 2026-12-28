extends Control

signal picked(index: int)
signal back
signal sound

const STOPS = [
	["yard_overview","Brazos Boneyard","TEMPLE","Hold the line","Loot the depot and fortify three approaches.","Press V to start a raid when you're ready."],
	["capitol","New Austin","CAPITOL","Capitol steps","Follow the avenue to the star on the facade.","Use F for your headlamp in the shadows."],
	["mission","Mission San José","SAN ANTONE","Sanctuary","Keep the stone well on your right.","At the tonics stall, face the amber lamp and press E."],
	["walk","River Walk","SAN ANTONE","Below the streets","Take the lower path beside the water.","Look up for the footbridges across the channel."],
	["stockyards","Fort Worth","STOCKYARDS","Cattle country","Head north beneath the Stock Yards sign.","The truck is parked along the approach."],
	["dealey","Dallas","DEALEY","Ground zero","Look up through the storm for Reunion Tower.","Explore the blast zone on foot."]
]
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
var loading := false
var muted := false
var hint := ""
var hover := -10
var confirming := false
var shade := GradientTexture2D.new()


func _ready():
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	for row in STOPS:
		var path: String = "res://beta/"+row[0]+".jpg"
		images.append(load(path) if ResourceLoader.exists(path) else preload("res://beta/yard_overview.jpg"))
	shade.gradient = Gradient.new()
	shade.gradient.colors = PackedColorArray([Color("10191b00"),Color("091013ff")])
	shade.fill_to = Vector2.DOWN
	resized.connect(queue_redraw)


func label(x, y, value, px := 16, color := MILK, font := HEAVY):
	draw_string(font,Vector2(x,y),value,HORIZONTAL_ALIGNMENT_LEFT,-1,px,color)


func star(center: Vector2, radius: float, color: Color):
	var points := PackedVector2Array()
	for i in 10:
		points.append(center+Vector2.UP.rotated(i*PI/5)*radius*(1 if i%2==0 else .43))
	draw_colored_polygon(points,color)


func ratio() -> float:
	return minf(size.x/1280,size.y/720)


func _draw():
	if not opened:
		draw_rect(Rect2(20,16,376,28),Color("0d171acc"))
		label(31,36,"F1   /   TRAVEL       F2   /   TRACK       F3   /   MAIL",14,GOLD)
		return
	draw_rect(Rect2(Vector2.ZERO,size),INK)
	draw_set_transform((size-Vector2(1280,720)*ratio())*.5,0,Vector2.ONE*ratio())
	var stop = STOPS[selected]
	var image_rect := Rect2(427,0,853,660)
	draw_texture_rect_region(images[selected], image_rect, Rect2(175,0,930,720))
	draw_texture_rect(shade,Rect2(427,334,853,326),false)
	draw_rect(Rect2(423,0,4,660),GOLD)
	star(Vector2(61,53),17,GOLD)
	label(91,60,"F  A  L  L  O  U  T",19,GOLD)
	label(38,141,"LONE STAR",65)
	label(46,179,"TEXAS    /    FIELD EDITION     +     BETA",15,DIM)
	draw_line(Vector2(46,203),Vector2(378,203),Color("415051"))
	label(46,237,"NIGHT MAIL     /     %d OF 5 FOUND"%mail.count() if mail else "SELECT A DESTINATION",15,GOLD)
	for i in STOPS.size():
		var y := 254+49*i
		if selected == i:
			draw_rect(Rect2(35,y,352,45),GOLD)
		label(48,y+29,"0%d" % (i+1),15,INK if selected==i else DIM)
		label(93,y+30,STOPS[i][1],21,INK if selected==i else MILK)
		if i>0 and mail and mail.recovered("river_walk" if i==3 else STOPS[i][0]):
			star(Vector2(321,y+22),9,INK if selected==i else GOLD)
		if selected == i:
			label(353,y+29,">",20,INK)
	if running:
		label(46,610,"[ ESC ]   Resume",18,GOLD if hover==-1 else MILK)
	label(281 if running else 46,610,"Quit now?" if confirming else "Quit",18,GOLD if hover==-2 else DIM)
	draw_rect(Rect2(471,465,40,3),GOLD)
	label(472,499,"0%d    /    %s" % [selected+1,stop[2]],17,GOLD)
	label(470,555,stop[3],46)
	label(473,592,stop[4],21,MILK,NORMAL)
	label(473,620,stop[5] if selected==0 or stop[0]=="mission" else "Look for the amber courier lamp. Press E to read.",21,MILK,NORMAL)
	draw_rect(Rect2(0,660,1280,60),Color("091013"))
	label(45,697,"ENTER   Travel        W / S   Browse        F11   Fullscreen        F4   Sound "+("off" if muted else "on"),17)
	label(849,697,"ON FOOT     /     F5   Save      F9   Load",17,GOLD)
	if loading or hint:
		draw_rect(Rect2(427,0,853,72),INK)
		label(471,44,"ESC  Cancel    /    "+stop[1] if loading else hint,20,GOLD)


func handle(event):
	if loading:
		return
	if event is InputEventMouse:
		var pos: Vector2 = (event.position-(size-Vector2(1280,720)*ratio())*.5)/ratio()
		var row := -10
		if pos.x>=35 and pos.x<387:
			if pos.y>=254 and pos.y<548:
				row = int((pos.y-254)/49)
			elif pos.y>=583 and pos.y<623:
				if running and pos.x<206:
					row=-1
				var left := 281 if running else 46
				if pos.x>=left-8 and pos.x<left+(101 if confirming else 53):
					row=-2
		if row!=hover:
			if confirming and row!=-2:
				confirming=false
				hint=""
			hover = row
			if row>=0:
				choose(row)
			queue_redraw()
		if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
			if row>=0:
				picked.emit(row)
			elif row==-1:
				back.emit()
			elif row==-2:
				if running and not confirming:
					confirming=true
					hint="Unsaved progress will be lost. Click again to quit."
					queue_redraw()
				else:
					get_tree().quit()
	if event is InputEventKey and event.pressed and not event.echo:
		confirming=false
		match event.keycode:
			KEY_F5,KEY_F9:
				hint="Resume on foot to save or load." if running else "Enter a destination first, then press F9 to load."
				queue_redraw()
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
