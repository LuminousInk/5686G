class_name HudArt
extends Control

# Amber ink on the bare world: fading brackets, fine ticks, compass and reticle. Red means hostile. No panels.
const INK := Color("ffb642")
const GAUGE := Color("ffd98a")
const SHADOW := Color("140c02b8")
const ALARM := Color("ec3a22")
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
var mark := ""
var foe := -1.0
var foe_top := 0.0
static var shade: GradientTexture2D
var unit := 1.0
var threats := []
# Boost left, boosting, gun heat, gun locked and how ready the bomb is. Empty on foot.
var drive := []
var heat := -1.0
# Where recent blows came from: world bearing and how fresh.
var wounds := []


static func font() -> Font:
	if not face:
		face = load(FONT) if ResourceLoader.exists(FONT,"Font") else (load("res://ui/themes/lone_star_amber.tres") as Theme).default_font if ResourceLoader.exists("res://ui/themes/lone_star_amber.tres","Theme") else ThemeDB.fallback_font
	return face


static func write(on: CanvasItem, at: Vector2, text: String, points: int, fade := 1.0, width := -1.0, side := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	on.draw_string_outline(font(),at,text,side,width,points,4,Color(SHADOW,SHADOW.a*fade))
	on.draw_string(font(),at,text,side,width,points,Color(INK,fade))


static func line(on: CanvasItem, box: Rect2, fade := 1.0) -> void:
	on.draw_rect(box.grow(1),Color(SHADOW,SHADOW.a*fade*.7))
	on.draw_rect(box,Color(INK,fade))


# A rule that dies away toward one end, as every bracket on the glass does.
func fade_line(from: Vector2, to: Vector2, thick: float, ink := INK, start := 1.0, finish := 0.0) -> void:
	var side := (to-from).normalized().orthogonal()*thick*.5
	var dark := side+side.normalized()*unit
	var ends := [from.lerp(to,.72) if finish<start else from.lerp(to,.28)]
	var mid: Vector2 = ends[0]
	var solid := maxf(start,finish)
	for part in [[from,mid,start,solid],[mid,to,solid,finish]]:
		if part[0].distance_squared_to(part[1])<1:
			continue
		for coat in [[dark,SHADOW,SHADOW.a*.75],[side,ink,ink.a]]:
			var one := Color(coat[1],coat[2]*part[2])
			var two := Color(coat[1],coat[2]*part[3])
			draw_polygon(PackedVector2Array([part[0]-coat[0],part[1]-coat[0],part[1]+coat[0],part[0]+coat[0]]),PackedColorArray([one,two,two,one]))


# Fine upright ticks, brighter at the foot, standing on the rule.
func ticks(box: Rect2, value: float, mirrored := false, ink := INK) -> void:
	var step := box.size.x/roundf(box.size.x/(6*unit))
	var total := roundi(box.size.x/step)
	var lit := ceili(clampf(value,0,1)*total)
	for i in lit:
		var x := box.end.x-(i+1)*step if mirrored else box.position.x+i*step
		x += step*.14
		var wide := step*.68
		for coat in [[unit,SHADOW,SHADOW.a*.55,.1],[0.0,ink,ink.a,.34]]:
			var g: float = coat[0]
			var foot := Color(coat[1],coat[2])
			var head := Color(coat[1],coat[2]*coat[3])
			draw_polygon(PackedVector2Array([Vector2(x-g,box.position.y-g),Vector2(x+wide+g,box.position.y-g),Vector2(x+wide+g,box.end.y+g),Vector2(x-g,box.end.y+g)]),PackedColorArray([head,head,foot,foot]))


func wedge(points: Array, ink := INK) -> void:
	var shape := PackedVector2Array(points)
	var edge := shape.duplicate()
	edge.append(shape[0])
	draw_polyline(edge,SHADOW,2*unit)
	draw_colored_polygon(shape,ink)


# One post, a double rule running away from it, and the gauge standing on top.
func bracket(box: Rect2, value: float, mirrored: bool) -> void:
	var near := box.end.x if mirrored else box.position.x
	var far := box.position.x if mirrored else box.end.x
	var way := -1.0 if mirrored else 1.0
	var rule := box.position.y+34*unit
	fade_line(Vector2(near,rule),Vector2(near,box.position.y),1.7*unit)
	fade_line(Vector2(near,rule),Vector2(near,box.position.y+72*unit),1.7*unit)
	fade_line(Vector2(near,rule),Vector2(far,rule),1.7*unit)
	fade_line(Vector2(near,rule+4*unit),Vector2(far,rule+4*unit),1.7*unit)
	var length := box.size.x*.86
	ticks(Rect2(near+5*unit if way>0 else near-5*unit-length,rule-17*unit,length,14*unit),value,mirrored)
	var tip := near+way*(length+8*unit)
	wedge([Vector2(tip,rule-1*unit),Vector2(tip,rule-8*unit),Vector2(tip+way*8*unit,rule-1*unit)])


# A soft smudge under the readouts, too faint to read as a panel, so amber holds on sand and steel.
func smudge(box: Rect2, deep: float) -> void:
	if not shade:
		shade = GradientTexture2D.new()
		shade.fill = GradientTexture2D.FILL_RADIAL
		shade.fill_from = Vector2(.5,.5)
		shade.fill_to = Vector2(1,.5)
		shade.gradient = Gradient.new()
		shade.gradient.offsets = PackedFloat32Array([0,.45,1])
		shade.gradient.colors = PackedColorArray([Color.WHITE,Color(1,1,1,.72),Color(1,1,1,0)])
	draw_texture_rect(shade,box.grow_individual(box.size.x*.2,box.size.y*.55,box.size.x*.2,box.size.y*.45),false,Color(.05,.035,.015,deep))


func _draw() -> void:
	smudge(left,.28)
	if right.size.x>0:
		smudge(right,.45)
	bracket(left,health,false)
	draw_compass()
	if right.size.x>0:
		bracket(right,energy,true)
		if drive:
			draw_drive()
	if foe>=0:
		var wide := 236*unit
		var from := Vector2(roundf(size.x*.5)-wide*.5,foe_top+34*unit)
		var mid := from+Vector2(wide*.5,0)
		fade_line(mid,from,1.7*unit,ALARM)
		fade_line(mid,from+Vector2(wide,0),1.7*unit,ALARM)
		var bar := Rect2(from.x+30*unit,from.y-14*unit,wide-60*unit,11*unit)
		ticks(bar,foe,false,ALARM)
		for way in [-1,1]:
			var tip: float = mid.x+way*(bar.size.x*.5+3*unit)
			wedge([Vector2(tip,from.y-1*unit),Vector2(tip,from.y-7*unit),Vector2(tip+way*7*unit,from.y-1*unit)],ALARM)
	if sight:
		draw_sight()
	for wound: Vector2 in wounds:
		draw_wound(wrapf(wound.x-heading,-PI,PI)-PI/2,wound.y)


# Two thin gauges under the hull: boost, then heat. A square lights when a bomb is ready.
func draw_drive() -> void:
	var wide := right.size.x*.86
	var from := Vector2(right.end.x-5*unit-wide,right.position.y+74*unit)
	for row in [[drive[0],INK,1.0 if drive[1] or drive[0]>=TruckBoost.START else .4,"BOOST"],[drive[2],ALARM if drive[3] or drive[2]>.8 else INK,1.0,"HEAT"]]:
		var bar := Rect2(from+Vector2(46*unit,0),Vector2(wide-46*unit,5*unit))
		draw_rect(bar.grow(unit),Color(SHADOW,.5))
		draw_rect(bar,Color(INK,.2))
		draw_rect(Rect2(bar.position,Vector2(bar.size.x*clampf(row[0],0,1),bar.size.y)),Color(row[1],row[2]))
		write(self,from+Vector2(0,6*unit),row[3],roundi(12*unit),.85)
		from.y += 12*unit
	var pip := Rect2(right.end.x-5*unit-wide,right.position.y+50*unit,11*unit,11*unit)
	draw_rect(pip.grow(unit),Color(SHADOW,.5))
	draw_rect(pip,Color(INK,.2))
	draw_rect(Rect2(pip.position+Vector2(0,pip.size.y*(1-clampf(drive[4],0,1))),Vector2(pip.size.x,pip.size.y*clampf(drive[4],0,1))),Color(INK,1.0 if drive[4]>=1 else .55))
	write(self,pip.position+Vector2(17*unit,10*unit),"BOMB",roundi(12*unit),1.0 if drive[4]>=1 else .55)


func draw_compass() -> void:
	var rule := left.position.y+34*unit
	var base := rule+24*unit
	var span := left.size.x*.94
	var from := left.position.x+7*unit
	var reach := deg_to_rad(70 if span>180*unit else 50)
	var words := []
	for i in 24:
		var away := wrapf(i*TAU/24-heading,-PI,PI)
		if absf(away)>reach*.985:
			continue
		var share := (away/reach+1)*.5
		var x := from+share*span
		var fade := 1-smoothstep(.80,1.0,share)
		if i%3==0:
			var wide := font().get_string_size(POINTS[i/3],HORIZONTAL_ALIGNMENT_LEFT,-1,roundi(16*unit)).x
			if x-wide*.5<from-2*unit:
				continue
			words.append([x-wide*.5-3*unit,x+wide*.5+3*unit])
			write(self,Vector2(x-wide*.5,base+5.5*unit).round(),POINTS[i/3],roundi(16*unit),fade)
		else:
			draw_rect(Rect2(x-.7*unit,base-4*unit,1.5*unit,3*unit),Color(INK,fade))
	# The scale runs between the letters.
	var at := from
	words.append([from+span,from+span])
	for word in words:
		if word[0]-at>2:
			var a := 1-smoothstep(.80,1.0,(at-from)/span)
			var b := 1-smoothstep(.80,1.0,(word[0]-from)/span)
			draw_polygon(PackedVector2Array([Vector2(at,base-.8*unit),Vector2(word[0],base-.8*unit),Vector2(word[0],base+.8*unit),Vector2(at,base+.8*unit)]),PackedColorArray([Color(INK,a),Color(INK,b),Color(INK,b),Color(INK,a)]))
		at = maxf(at,word[1])
	var mid := from+span*.5
	wedge([Vector2(mid-6*unit,rule+5*unit),Vector2(mid+6*unit,rule+5*unit),Vector2(mid,rule+12*unit)])
	for way in threats:
		var away := wrapf(way-heading,-PI,PI)
		if absf(away)<reach:
			draw_rect(Rect2(from+(away/reach+1)*.5*span-1.5*unit,rule+6*unit,3*unit,13*unit),ALARM)
	if goal!=null:
		var away := clampf(wrapf(float(goal)-heading,-PI,PI),-reach*.94,reach*.94)
		var tip := Vector2(from+(away/reach+1)*.5*span,base+10*unit)
		wedge([tip,tip+Vector2(5,6)*unit,tip+Vector2(5,20)*unit,tip+Vector2(0,17)*unit,tip+Vector2(-5,20)*unit,tip+Vector2(-5,6)*unit])


# A short red arc on the side the blow came from, thickest in its middle.
func draw_wound(way: float, fresh: float) -> void:
	var mid := (size*.5).floor()
	var reach := minf(size.x,size.y)*.23
	for i in 9:
		var from := way+(i-4.5)*.075
		var thick := (1-absf(i-4)/5.0)*7*unit
		draw_arc(mid,reach,from,from+.08,3,Color(SHADOW,fresh*.4),thick+2*unit)
		draw_arc(mid,reach,from,from+.08,3,Color(ALARM,fresh*.85),thick)


func draw_sight() -> void:
	var c := (size*.5).floor()+Vector2(0,-roundf(climb))
	var gap := roundf(4+spread)
	for box: Rect2 in [Rect2(c.x-gap-7,c.y-1,7,2),Rect2(c.x+gap,c.y-1,7,2),Rect2(c.x-1,c.y-gap-7,2,7),Rect2(c.x-1,c.y+gap,2,7)]:
		line(self,box)
	if pulse>0:
		# Longer strokes for the head, red for a kill.
		var far: int = {"head":15,"kill":14}.get(mark,11)
		var ink := ALARM if mark=="kill" else INK
		for way: Vector2 in [Vector2(1,1),Vector2(-1,1),Vector2(1,-1),Vector2(-1,-1)]:
			draw_line(c+way*5,c+way*far,Color(SHADOW,minf(.6,pulse)),4)
			draw_line(c+way*5,c+way*far,Color(ink,minf(1,.3+pulse)),2)
