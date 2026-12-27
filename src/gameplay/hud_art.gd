class_name HudArt
extends Control

# One amber ink on the bare world: tick bars, thin brackets, compass and reticle. No panels.
const INK := Color("ffb642")
const SHADOW := Color("140c02b8")
const POINTS := ["N","NE","E","SE","S","SW","W","NW"]
const FONT := "res://archive/ui/terminal.woff2"
static var face: Font
var left := Rect2()
var right := Rect2()
var health := 1.0
var energy := 1.0
var heading := 0.0
var goal = null
var sight := false
var spread := 0.0
var climb := 0.0
var pulse := 0.0
var foe := -1.0
var tag := 30.0
var stats_visible := true


static func font() -> Font:
	if not face:
		face = load(FONT) if ResourceLoader.exists(FONT,"Font") else ThemeDB.fallback_font
	return face


static func write(on: CanvasItem, at: Vector2, text: String, points: int, fade := 1.0, width := -1.0, side := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	on.draw_string_outline(font(),at,text,side,width,points,4,Color(SHADOW,SHADOW.a*fade))
	on.draw_string(font(),at,text,side,width,points,Color(INK,fade))


static func line(on: CanvasItem, box: Rect2, fade := 1.0) -> void:
	on.draw_rect(box.grow(1),Color(SHADOW,SHADOW.a*fade*.7))
	on.draw_rect(box,Color(INK,fade))


# Three pixel ticks with one pixel gaps. The right bar drains toward its label.
static func ticks(on: CanvasItem, box: Rect2, value: float, mirrored := false) -> void:
	var total := int(box.size.x/4)
	var lit := ceili(clampf(value,0,1)*total)
	on.draw_rect(box.grow(1),Color(SHADOW,SHADOW.a*.6))
	for i in lit:
		var x := box.end.x-3-i*4 if mirrored else box.position.x+i*4
		on.draw_rect(Rect2(x,box.position.y,3,box.size.y),INK)


func _draw() -> void:
	if not stats_visible: return
	var gap := 30.0
	ticks(self,Rect2(left.position.x+gap,left.position.y,left.size.x-gap,11),health)
	line(self,Rect2(left.position.x,left.position.y+17,left.size.x,2))
	line(self,Rect2(left.position.x,left.position.y+17,2,12))
	line(self,Rect2(left.end.x-2,left.position.y+17,2,12))
	draw_compass()
	if right.size.x>0:
		ticks(self,Rect2(right.position.x,right.position.y,right.size.x-tag,11),energy,true)
		line(self,Rect2(right.position.x,right.position.y+17,right.size.x,2))
		line(self,Rect2(right.end.x-2,right.position.y+17,2,12))
	if foe>=0:
		ticks(self,Rect2(roundf(size.x*.5)-60,58,120,7),foe)
	if sight:
		draw_sight()


func draw_compass() -> void:
	var mid := roundf(left.get_center().x)
	var half := left.size.x*.5-14
	var base := left.position.y+42
	var reach := deg_to_rad(70 if half>90 else 50)
	for i in 24:
		var away := wrapf(i*TAU/24-heading,-PI,PI)
		if absf(away)>reach:
			continue
		var x := roundf(mid+away/reach*half)
		if i%3==0:
			write(self,Vector2(x-20,base),POINTS[i/3],15,1,40,HORIZONTAL_ALIGNMENT_CENTER)
		else:
			line(self,Rect2(x,base-9,1,5),.8)
	if goal!=null:
		var away := clampf(wrapf(float(goal)-heading,-PI,PI),-reach,reach)
		var at := Vector2(mid+away/reach*half,left.position.y+21)
		draw_colored_polygon(PackedVector2Array([at+Vector2(-5,0),at+Vector2(5,0),at+Vector2(0,8)]),INK)


func draw_sight() -> void:
	var c := (size*.5).floor()+Vector2(0,-roundf(climb))
	var gap := roundf(4+spread)
	for box: Rect2 in [Rect2(c.x-gap-7,c.y-1,7,2),Rect2(c.x+gap,c.y-1,7,2),Rect2(c.x-1,c.y-gap-7,2,7),Rect2(c.x-1,c.y+gap,2,7)]:
		line(self,box)
	if pulse>0:
		for way: Vector2 in [Vector2(1,1),Vector2(-1,1),Vector2(1,-1),Vector2(-1,-1)]:
			draw_line(c+way*5,c+way*11,Color(SHADOW,0.9),5)
			draw_line(c+way*5,c+way*11,Color(INK,minf(1,.3+pulse)),3)
