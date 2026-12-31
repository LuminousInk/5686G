class_name BuildBar
extends Control

# Amber category bar for build mode: categories, a sliding row of pieces, and the facts of the chosen one.
var yard
var slide := 0.0
var box := Rect2()
var strip := Rect2()
var tabs := []
var from := Vector2.INF
var pull := 0.0
var origin_piece := ""
var origin_tool := ""
var origin_carry := Vector3.INF
var moved := false
var icons := {}
var facts: BuildFacts
var column := Rect2()


func setup(owner) -> void:
	yard = owner
	facts = BuildFacts.new(self)
	name = "BuildBar"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	resized.connect(cancel)
	hide()


# Existing narrow layout is taller than a 480x320 landscape viewport.
# Restrict the compact reflow to the short touch-landscape range we can bound.
func short_landscape() -> bool:
	return Front.touch and size.x>=480. and size.x<=760. and size.y>=320. and size.y<430. and size.x>=size.y


func unit() -> float:
	if short_landscape():
		return clampf(size.y/580.,.55,.72)
	return clampf(size.y/720,.8,3) if size.x>760 else 1.0


func _process(delta: float) -> void:
	var game = yard.game
	visible = yard.selected>=0 and game.modal.is_empty() and not get_tree().paused and game.pad.tab<0
	if not visible:
		if from.is_finite():cancel()
		return
	if from.is_finite() and not same_choice():
		cancel()
	place()
	var list: Array = BuildBook.GROUPS[group()][1]
	var goal := float(list.find(yard.hand.current()))
	slide = goal if absf(goal-slide)>4 else lerpf(slide,goal,1-exp(-16*delta))
	queue_redraw()


func group() -> int:
	return BuildBook.group_of(yard.hand.current())


func cell() -> float:
	return clampf(strip.size.x/3,100*unit(),140*unit()) if Front.touch else 104*unit()


# Between the health readout and the right edge; above both on a narrow screen.
# When the facts would be squeezed, the groups take the whole width and the facts sit under them.
func place() -> void:
	if short_landscape():
		place_short_landscape()
		return
	var u := unit()
	var narrow := size.x<=760
	var big := Front.touch and not narrow
	var placing: bool = yard.hand.tool=="place"
	var left := 14.0 if narrow else (52+256+34)*u
	var wide := size.x-left-14 if narrow else minf((1180 if big else 1060)*u,size.x-left-40*u)
	var share := 1.0 if narrow else .5 if big else .58
	var stacked := not narrow and wide*(1-share)-26*u<(400 if big else 330)*u
	if stacked:
		share = .42
	if not placing and not narrow:
		wide = minf(wide,620*u)
	var tall := (250 if narrow else (218 if placing else 168) if big else 200 if stacked and placing else 170)*u
	box = Rect2(left,size.y-(374*u if narrow else tall+12*u),wide,tall)
	var head := (56 if big else 24)*u
	strip = Rect2(box.position+Vector2(0,head+6*u),Vector2(wide*share,(100 if big else 70)*u))
	column = Rect2(box.position,Vector2(wide,box.size.y-46*u))
	if narrow:
		column = Rect2(Vector2(left,strip.end.y+2*u),Vector2(wide,box.end.y-strip.end.y-50*u))
	elif placing:
		var down := head+8*u if stacked else 0.0
		column = Rect2(strip.end.x+26*u,box.position.y+down,box.end.x-strip.end.x-26*u,box.size.y-down-34*u)
	tabs.clear()
	if not placing and not narrow:
		return
	var x := left
	for i in BuildBook.GROUPS.size():
		var span := (wide if stacked else strip.size.x)/BuildBook.GROUPS.size() if big else BuildFacts.wide(title(i),lettering())
		tabs.append(Rect2(x,box.position.y,span,head))
		x += span+(0 if big else 14 if narrow else 30)*u


# The short screen keeps the existing upper button row, right action
# cluster and default movement circle clear. These are the matching
# BuildPads/Thumbs dimensions including the real 1.18 hit radius.
func place_short_landscape() -> void:
	var u := unit()
	var s := size.y/720.
	var clearance := 12*u+3.
	var left := 8.
	var right := size.x-(312.+42.*1.18)*s-clearance
	var top := maxf(58.,(62.+40.*1.18)*s+clearance)
	var bottom := size.y-(265.+78.)*s-clearance
	box = Rect2(left,top,right-left,bottom-top)
	var head := 32.
	var wide := box.size.x
	var sw := clampf(wide*.43,112.,wide*.48)
	var strip_y := top+head+10*u+1.
	var body_end := bottom-28*u
	strip = Rect2(left,strip_y,sw,body_end-strip_y)
	var facts_y := top+head+2*u
	column = Rect2(strip.end.x+12*u,facts_y,right-strip.end.x-12*u,body_end-facts_y)
	tabs.clear()
	for i in BuildBook.GROUPS.size():
		var span := wide/BuildBook.GROUPS.size()
		tabs.append(Rect2(left+i*span,top,span,head))


# The upper-left hint must end before the leftmost of the top touch pads.
func short_prompt_width() -> float:
	return minf(box.size.x,size.x-(505.+38.*1.18)*size.y/720.-4.-box.position.x)


static func title(i: int) -> String:
	return BuildBook.GROUPS[i][0].to_upper()


func tab_title(i: int) -> String:
	return String(["STRUCT","DEF","POWER","COMFORT","KITS"][i]) if short_landscape() else title(i)


func lettering() -> int:
	return 12 if short_landscape() else roundi((20 if Front.touch and size.x>760 else 17)*unit())


func _draw() -> void:
	var u := unit()
	var narrow := size.x<=760
	draw_rect(box.grow(10*u),Color(.05,.035,.015,.74))
	var here := group()
	for i in tabs.size():
		var tab: Rect2 = tabs[i]
		var label := tab_title(i)
		var tab_points := lettering()
		if short_landscape():
			tab_points = maxi(9,roundi(tab_points*minf(1.,(tab.size.x-8.)/BuildFacts.wide(label,tab_points))))
			HudArt.write(self,Vector2(tab.position.x,tab.end.y-(tab.size.y-tab_points*.72)*.5),label,tab_points,1.0 if i==here else .6,tab.size.x,HORIZONTAL_ALIGNMENT_CENTER)
			if i==here:
				HudArt.line(self,Rect2(tab.position.x+3.,tab.end.y,tab.size.x-6.,2*u))
		else:
			HudArt.write(self,Vector2(tab.position.x,tab.end.y-(tab.size.y-tab_points*.72)*.5),label,tab_points,1.0 if i==here else .6)
			if i==here:
				HudArt.line(self,Rect2(tab.position.x,tab.end.y,BuildFacts.wide(label,tab_points),2*u))
	if tabs:
		pieces(u)
	facts.draw(column)
	# How the settlement is doing, along the foot of the bar.
	var points := roundi(BuildFacts.type()[2]*u)
	var parts := BuildFacts.status(yard)
	var gap := 22*u
	var span := -gap
	for part in parts:
		span += BuildFacts.wide(part[0],points)+gap
	points = roundi(points*minf(1,box.size.x/span))
	var x := box.position.x
	HudArt.line(self,Rect2(x,box.end.y-(27 if Front.touch else 22)*u,box.size.x,u),.3)
	for part in parts:
		HudArt.write(self,Vector2(x,box.end.y-3*u),part[0],points,1.0 if part[1] else .8)
		if part[1]:
			HudArt.line(self,Rect2(x,box.end.y,BuildFacts.wide(part[0],points),2*u))
		x += BuildFacts.wide(part[0],points)+gap*minf(1,box.size.x/span)


func pieces(u: float) -> void:
	var list: Array = BuildBook.GROUPS[group()][1]
	var wide := cell()
	var small := roundi(BuildFacts.type()[2]*u)
	var art := strip.size.y-(28 if Front.touch else 18)*u
	var middle := strip.get_center().x
	var idle: bool = yard.hand.tool!="place"
	for i in list.size():
		var x := middle+(i-slide)*wide+pull
		var fade := 1-smoothstep(strip.size.x*.36,strip.size.x*.5,absf(x-middle))
		if fade<=.02:
			continue
		var chosen: bool = list[i]==yard.hand.current()
		var ink := (1.0 if chosen else .72)*fade*(.45 if idle else 1.0)
		picture(list[i],Vector2(x,strip.position.y+art*.5),art,ink)
		var short: Dictionary = missing(list[i])
		var kept: int = yard.edit.stock.get(list[i],[]).size()
		if kept:
			HudArt.write(self,Vector2(x+art*.4,strip.position.y+18*u),"x%d" % kept,small,ink)
		# A name only shows whole, never hanging off the panel.
		if absf(x-middle)>(strip.size.x-wide)*.5+wide*.12:
			continue
		var label: String = yard.specs[list[i]].name
		HudArt.write(self,Vector2(x-wide*.5,strip.end.y-3*u),label,roundi(small*minf(1,(wide-4*u)/BuildFacts.wide(label,small))),ink*(.55 if short and not kept else 1.0),wide,HORIZONTAL_ALIGNMENT_CENTER)
		if chosen and not idle:
			for way in [-1,1]:
				HudArt.line(self,Rect2(x+way*(wide*.5-3*u)-u,strip.position.y+8*u,2*u,strip.size.y-10*u),fade)


# The traced icon when the local art is there, otherwise the plain glyph below.
func picture(id: String, middle: Vector2, wide: float, fade: float) -> void:
	if not icons.has(id):
		var path := "res://archive/build/icons/%s.png" % id
		icons[id] = load(path) if ResourceLoader.exists(path,"Texture2D") else null
	if icons[id]:
		draw_texture_rect(icons[id],Rect2(middle-Vector2.ONE*wide*.5,Vector2.ONE*wide),false,Color(1,1,1,fade))
	else:
		glyph(id,middle+Vector2(0,wide*.38),wide*.78,fade)


# Drawn from the piece's own boxes, seen slightly from above, so every icon matches its model.
func glyph(id: String, foot: Vector2, tall: float, fade: float) -> void:
	var span: Vector3 = BuildBook.SIZE[id]
	var k := tall/maxf(maxf(span.y+span.z*.3,span.x+span.z*.35),1.3)
	var start := foot-Vector2(span.z*.35*.5*k,0)
	if id=="gate_door":
		start.x -= span.x*.5*k
	for part in looks(id):
		var c: Vector3 = part[0]
		var h: Vector3 = part[1]*.5
		var at := func(x: float,y: float,z: float) -> Vector2: return start+Vector2(c.x+x*h.x-(c.z+z*h.z)*.35,-(c.y+y*h.y)+(c.z+z*h.z)*.3)*k
		var front := PackedVector2Array([at.call(-1,-1,1),at.call(1,-1,1),at.call(1,1,1),at.call(-1,1,1)])
		var over := PackedVector2Array([at.call(-1,1,1),at.call(1,1,1),at.call(1,1,-1),at.call(-1,1,-1)])
		var side := PackedVector2Array([at.call(1,-1,1),at.call(1,-1,-1),at.call(1,1,-1),at.call(1,1,1)])
		for face in [[front,.34],[over,.75],[side,.18]]:
			var points: PackedVector2Array = face[0]
			if absf((points[2]-points[0]).cross(points[3]-points[1]))>1:
				draw_colored_polygon(points,Color(HudArt.INK,face[1]*fade))
			points.append(points[0])
			draw_polyline(points,Color(HudArt.INK,.8*fade),maxf(1,1.1*unit()))


# A plan shows all its pieces, the farthest first.
func looks(id: String) -> Array:
	if not BuildKits.has(id):
		return BuildBook.parts(id)
	var list := []
	for row in BuildKits.rows(id,Vector3.ZERO,0):
		for part in BuildBook.parts(row[0]):
			var basis := Basis(Vector3.UP,deg_to_rad(row[2]))
			list.append([row[1]+basis*part[0],(basis*part[1]).abs()])
	list.sort_custom(func(a,b): return a[0].z-a[0].x*.2+a[0].y*.1<b[0].z-b[0].x*.2+b[0].y*.1)
	return list


func missing(id: String) -> Dictionary:
	var short := {}
	for key in yard.specs[id].cost:
		if yard.game.bag.count(key)<yard.specs[id].cost[key]:
			short[key] = true
	return short


# The carousel is only a preview until its owning touch releases.
func hit_bar(at: Vector2) -> bool:
	return is_visible_in_tree() and box.grow(12*unit()).has_point(at)


func same_choice() -> bool:
	return is_visible_in_tree() and yard.selected>=0 and yard.hand.current()==origin_piece and yard.hand.tool==origin_tool and yard.hand.carry==origin_carry


func press(at: Vector2) -> bool:
	if not hit_bar(at) or from.is_finite():
		return false
	from = at
	origin_piece = yard.hand.current()
	origin_tool = yard.hand.tool
	origin_carry = yard.hand.carry
	moved = false
	pull = 0
	return true


func drag(at: Vector2) -> void:
	if not from.is_finite():
		return
	if not same_choice():
		cancel()
		return
	moved = moved or from.distance_to(at)>=14.*(1.0 if short_landscape() else unit())
	if not tabs:
		return
	var list: Array = BuildBook.GROUPS[group()][1]
	var i := list.find(origin_piece)
	var wide := cell()
	pull = clampf(at.x-from.x,-(list.size()-1-i)*wide,i*wide)


func lift(at: Vector2) -> void:
	if not from.is_finite() or not same_choice() or not hit_bar(at):
		cancel()
		return
	drag(at)
	var id := ""
	var u := unit()
	if moved:
		var list: Array = BuildBook.GROUPS[group()][1]
		if tabs and absf(pull)>cell()*.55:
			var step := -int(signf(pull))*floori(absf(pull)/cell()+.45)
			id = list[clampi(list.find(origin_piece)+step,0,list.size()-1)]
	else:
		for i in tabs.size():
			if tabs[i].grow_individual(0 if Front.touch else 8*u,14*u,0 if Front.touch else 8*u,10*u if Front.touch else 4*u).has_point(at):
				id = BuildBook.GROUPS[i][1][0]
				break
		if id.is_empty() and tabs and strip.has_point(at):
			var list: Array = BuildBook.GROUPS[group()][1]
			var i := roundi((at.x-strip.get_center().x)/cell()+slide)
			if i>=0 and i<list.size():
				id = list[i]
	cancel()
	if not id.is_empty():
		yard.hand.choose(id)


func cancel() -> void:
	from = Vector2.INF
	pull = 0
	origin_piece = ""
	origin_tool = ""
	origin_carry = Vector3.INF
	moved = false
