class_name HudArt
extends Control

# Amber ink on the bare world: gauges, compass tape, reticle and marks. Red means hostile. No panels.
const INK := Color("ffb642")
# Values read a step brighter than their labels.
const GAUGE := Color("ffd98a")
const SHADOW := Color("140c02b8")
const ALARM := Color("ec3a22")
const POINTS := ["N","NE","E","SE","S","SW","W","NW"]
const FONT := "res://archive/ui/terminal.woff2"
static var face: Font
static var shade: GradientTexture2D
var unit := 1.0
var health := 1.0
var energy := 1.0
var heading := 0.0
# Compass marks: bearing, kind (goal, place, unknown, truck, foe) and distance in metres.
var marks := []
var sight := false
var driving := false
var spread := 0.0
var climb := 0.0
# Where the turret really points, in screen pixels.
var barrel := Vector2.INF
var mark := ""
var mark_left := 0.0
var foe := -1.0
var heat := -1.0
var jammed := false


static func font() -> Font:
	if not face:
		face = load(FONT) if ResourceLoader.exists(FONT,"Font") else (load("res://ui/themes/lone_star_amber.tres") as Theme).default_font
	return face


static func write(on: CanvasItem, at: Vector2, text: String, points: int, fade := 1.0, width := -1.0, side := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	on.draw_string_outline(font(),at,text,side,width,points,4,Color(SHADOW,SHADOW.a*fade))
	on.draw_string(font(),at,text,side,width,points,Color(INK,fade))


static func line(on: CanvasItem, box: Rect2, fade := 1.0) -> void:
	on.draw_rect(box.grow(1),Color(SHADOW,SHADOW.a*fade*.7))
	on.draw_rect(box,Color(INK,fade))


# Upright ticks on a thin rule. The gauge drains toward its post.
func gauge(box: Rect2, value: float, mirrored := false, ink := GAUGE) -> void:
	var total := roundi(box.size.x/(5*unit))
	var step := box.size.x/total
	draw_rect(box.grow(2*unit),Color(SHADOW,.5))
	for i in ceili(clampf(value,0,1)*total):
		var x := box.end.x-(i+1)*step if mirrored else box.position.x+i*step
		draw_rect(Rect2(x,box.position.y,maxf(1,step-unit),box.size.y),ink)
	var rule := box.end.y+4*unit
	line(self,Rect2(box.position.x,rule,box.size.x,maxf(1,unit)),.7)
	var post := box.end.x-2*unit if mirrored else box.position.x
	line(self,Rect2(post,box.position.y-5*unit,2*unit,box.size.y+10*unit),.9)


# A soft smudge, too faint to read as a panel, so amber holds on sand and steel.
func smudge(box: Rect2, deep: float) -> void:
	if not shade:
		shade = GradientTexture2D.new()
		shade.fill = GradientTexture2D.FILL_RADIAL
		shade.fill_from = Vector2(.5,.5)
		shade.fill_to = Vector2(1,.5)
		shade.gradient = Gradient.new()
		shade.gradient.offsets = PackedFloat32Array([0,.45,1])
		shade.gradient.colors = PackedColorArray([Color.WHITE,Color(1,1,1,.72),Color(1,1,1,0)])
	draw_texture_rect(shade,box.grow_individual(box.size.x*.25,box.size.y*.6,box.size.x*.25,box.size.y*.6),false,Color(.04,.045,.035,deep))


func wedge(points: Array, ink := INK) -> void:
	var shape := PackedVector2Array(points)
	var edge := shape.duplicate()
	edge.append(shape[0])
	draw_polyline(edge,SHADOW,2*unit)
	draw_colored_polygon(shape,ink)


func _draw() -> void:
	var low := size.y-57*unit
	var wide := minf(200*unit,(size.x-60*unit)*.5)
	var left := Rect2(20*unit,low,wide,7*unit)
	var right := Rect2(size.x-20*unit-wide,low,wide,7*unit)
	smudge(left.grow_individual(0,8*unit,0,24*unit),.2)
	smudge(right.grow_individual(0,(34 if heat>=0 else 8)*unit,0,24*unit),.2)
	gauge(left,health,false,ALARM if health<.25 else GAUGE)
	gauge(right,energy,true,ALARM if driving and energy<.25 else GAUGE)
	if heat>=0:
		var strip := Rect2(right.position.x,low-31*unit,wide,3*unit)
		draw_rect(strip.grow(unit),Color(SHADOW,.6))
		draw_rect(Rect2(strip.end.x-strip.size.x*heat,strip.position.y,strip.size.x*heat,strip.size.y),ALARM if jammed or heat>.8 else INK)
	draw_compass()
	if foe>=0:
		var span := 220*unit
		gauge(Rect2(roundf((size.x-span)*.5),102*unit,span,5*unit),foe,false,ALARM)
	if sight:
		draw_sight()
	draw_mark()


func draw_compass() -> void:
	var span := minf(440*unit,size.x-24*unit)
	var mid := roundf(size.x*.5)
	var from := mid-span*.5
	var rule := 40*unit
	var reach := deg_to_rad(95)
	smudge(Rect2(from+span*.1,14*unit,span*.8,28*unit),.2)
	for i in 72:
		var away := wrapf(i*TAU/72-heading,-PI,PI)
		if absf(away)>reach:
			continue
		var x := roundf(mid+away/reach*span*.5)
		var fade := 1-smoothstep(.6,.86,absf(away)/reach)
		if i%9==0:
			var word: String = POINTS[i/9]
			var points := roundi((17 if i%18==0 else 13)*unit)
			var half := font().get_string_size(word,HORIZONTAL_ALIGNMENT_LEFT,-1,points).x*.5
			write(self,Vector2(x-half,rule-7*unit).round(),word,points,fade)
		draw_rect(Rect2(x,rule-(6 if i%9==0 else 3)*unit,maxf(1,unit),(6 if i%9==0 else 3)*unit),Color(INK,fade*(1.0 if i%9==0 else .6)))
	line(self,Rect2(from+span*.1,rule,span*.8,maxf(1,unit)),.8)
	wedge([Vector2(mid-5*unit,rule+9*unit),Vector2(mid+5*unit,rule+9*unit),Vector2(mid,rule+3*unit)])
	for row in marks:
		var kind: String = row[1]
		var away := wrapf(row[0]-heading,-PI,PI)
		if absf(away)>reach and kind!="goal":
			continue
		var x := mid+clampf(away/reach,-.97,.97)*span*.5
		var at := Vector2(x,rule+7*unit)
		match kind:
			"foe": draw_rect(Rect2(x-1.5*unit,rule-9*unit,3*unit,12*unit),ALARM)
			"goal":
				wedge([at+Vector2(0,-6)*unit,at+Vector2(6,0)*unit,at+Vector2(0,6)*unit,at+Vector2(-6,0)*unit],GAUGE)
				if absf(away)>.06:
					write(self,at+Vector2(-40,21)*unit,"%d m" % row[2] if row[2]<1000 else "%.1f km" % (row[2]/1000.0),roundi(13*unit),1,80*unit,HORIZONTAL_ALIGNMENT_CENTER)
			"place": draw_rect(Rect2(at-Vector2(3.5,3.5)*unit,Vector2.ONE*7*unit),Color(INK,.9))
			"unknown": draw_rect(Rect2(at-Vector2(3,3)*unit,Vector2.ONE*6*unit),Color(INK,.65),false,maxf(1,unit*1.3))
			"truck": wedge([at+Vector2(-5,3)*unit,at+Vector2(-5,-1)*unit,at+Vector2(-1,-4)*unit,at+Vector2(5,-1)*unit,at+Vector2(5,3)*unit])


# Four ticks that open with the real shot cone. In the truck, a ring for the view and a dot for the barrel.
func draw_sight() -> void:
	var c := (size*.5).floor()+Vector2(0,-roundf(climb))
	var ink := ALARM if jammed else GAUGE
	if driving:
		for i in 4:
			draw_arc(c,15*unit,i*PI/2+.3,(i+1)*PI/2-.3,10,SHADOW,4*unit,true)
			draw_arc(c,15*unit,i*PI/2+.3,(i+1)*PI/2-.3,10,ink,2*unit,true)
		if barrel.is_finite():
			draw_circle(barrel,3.6*unit,SHADOW)
			draw_circle(barrel,2.4*unit,ink)
		return
	var gap := roundf(maxf(3,spread))
	var arm := roundf(7*unit)
	var thick := maxf(2,roundf(1.6*unit))
	for box: Rect2 in [Rect2(c.x-gap-arm,c.y-1,arm,thick),Rect2(c.x+gap,c.y-1,arm,thick),Rect2(c.x-1,c.y-gap-arm,thick,arm),Rect2(c.x-1,c.y+gap,thick,arm)]:
		draw_rect(box.grow(1),SHADOW)
		draw_rect(box,ink)


# White ticks confirm a hit. A head hit doubles them in amber, a kill doubles them in red.
func draw_mark() -> void:
	if mark_left<=0:
		return
	var c := size*.5
	var hot := clampf(mark_left/.16,0,1)
	var push := (1-hot)*3*unit
	var ink: Color = {"body":Color.WHITE,"head":INK,"kill":ALARM}[mark]
	for way: Vector2 in [Vector2(1,1),Vector2(-1,1),Vector2(1,-1),Vector2(-1,-1)]:
		var out: Vector2 = way.normalized()
		for ring in ([0.0] if mark=="body" else [0.0,9.0]):
			var a: Vector2 = c+out*((9+ring)*unit+push)
			var b: Vector2 = a+out*(8 if ring==0 else 6)*unit
			draw_line(a,b,Color(SHADOW,SHADOW.a*hot),4.5*unit,true)
			draw_line(a,b,Color(ink,hot),2.2*unit,true)
