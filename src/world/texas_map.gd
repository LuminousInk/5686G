extends Control

# The corridor runs along the San Antonio–Dallas axis, about 23 degrees east of grid north.
const INK := Color("101a1c")
const MUTED := Color("b5bfb9")
const RAIL := Color("ecac97")
const SELF := Color("ff6e49")
const CREAM := Color("ffefcf")
const GOLD := Color("ffbd48")
const MINT := Color("63ffe1")
const VIEW := Rect2(-2500,-14190,5000,14589)
# Label positions use depot-relative X/Z. Each region keeps a clear centre at overview scale.
const REGIONS := {
	"CRIMSON HOLLOW":Vector2(-1020,5530),"BRAZOS SCORCH":Vector2(946,6600),
	"BALCONES BLACKTOP":Vector2(-1576,2690),"CENTRAL IRON BELT":Vector2(-1690,-256),
	"CHALK BASIN":Vector2(-2680,-3810),"GLOWING METROPLEX":Vector2(670,-5060)}
const HUBS := ["San Antone","New Austin","Waco","Dallas","Fort Worth","Brazos Boneyard","San Marcos","New Braunfels"]
var catalog: Dictionary
var world
var center := VIEW.get_center()
var zoom := 1.0
var drag := false
var selected: Array = []
var routes: Array[PackedVector2Array]
var sheet := ShaderMaterial.new()
var contour_layer := ColorRect.new()
var surveyed := true
var previous_mouse: int
var pointer := Vector2.ZERO
var observer: Camera3D
var factions := preload("res://world/faction_layer.gd").new()


func setup(owner_world) -> void:
	world = owner_world
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	hide()
	catalog = JSON.parse_string(FileAccess.get_file_as_string("res://world/texas.json"))
	for town in catalog.places:
		town[0] = {"San Antonio":"San Antone","Austin":"New Austin"}.get(town[0],town[0])
	for place in catalog.poi:
		match place[0]:
			"Temple Roundhouse": place[0] = "Brazos Boneyard"
			"Dinosaur Valley State Park": place[0] = "Paluxy Canyon"
	for lane in world.roads:
		var route := PackedVector2Array()
		for sample in lane.samples:
			route.append(Vector2(sample.x,sample.z))
		routes.append(route)


func select_layer() -> void:
	if not sheet.shader:
		sheet.shader = preload("res://world/contours.gdshader")
		var grid := Image.create_from_data(1024,2048,false,Image.FORMAT_RF,world.relief.heights)
		sheet.set_shader_parameter("heights",ImageTexture.create_from_image(grid))
		var rivers := PackedVector3Array()
		for crossing: Vector3 in world.relief.crossings:
			rivers.append(crossing+world.position+Vector3.UP*world.relief.WATER_Y)
		sheet.set_shader_parameter("channels",rivers)
		contour_layer.material = sheet
		contour_layer.show_behind_parent = true
		contour_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(contour_layer)
		contour_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sheet.set_shader_parameter("survey",surveyed)
	sheet.set_shader_parameter("relief",load("res://world/corridor_relief.png" if surveyed else "res://world/texas.png"))


func interval() -> float:
	return 20. if zoom<5. else (10. if zoom<15. else 5.)


# The title-screen tour is already paused. Its camera marker and all-site
# rings are separate from the player's discovered fast-travel beacons.
func observe(eye: Camera3D) -> void:
	observer = eye
	drag = false
	visible = observer!=null
	if visible:
		select_layer()
		pointer = get_local_mouse_position()
		queue_redraw()


func rings() -> Array:
	return world.sectors.catalog.keys() if observer else world.game.progress.beacons


func toggle() -> void:
	if not visible:
		select_layer()
		previous_mouse = Input.mouse_mode
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		world.game.player.move(Vector2.ZERO)
		world.game.armory.aiming = false
		pointer = get_local_mouse_position()
		drag = false
	else:
		Input.mouse_mode = previous_mouse
	visible = not visible
	get_tree().paused = visible
	queue_redraw()


func bearing() -> float:
	# A wide screen holds the entire interstate with San Antone on the left.
	return deg_to_rad(84.) if size.x>size.y*1.25 else 0.


func ratio() -> float:
	var theta := bearing()
	var span := VIEW.size*cos(theta)+Vector2(VIEW.size.y,VIEW.size.x)*sin(theta)
	return minf((size.x-102.)/span.x,(size.y-180.)/span.y)*zoom


func project(point: Vector2) -> Vector2:
	return size*.5+(point-center).rotated(bearing())*ratio()


func survey_at(point: Vector2) -> Vector2:
	return center+(point-size*.5).rotated(-bearing())/ratio()


func in_map(point: Vector2) -> bool:
	return point.y>=76. and point.y<size.y-88. and point.x>=0. and point.x<size.x


func handle(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode in [KEY_N,KEY_ESCAPE]:
			if observer:
				observe(null)
			else:
				toggle()
		elif event.physical_keycode==KEY_F:
			factions.active = not factions.active
			factions.boxes.clear()
		elif event.physical_keycode==KEY_R:
			surveyed = not surveyed
			select_layer()
		elif event.physical_keycode==KEY_HOME:
			zoom = 1
			center = VIEW.get_center()
	elif event is InputEventMouse:
		pointer = event.position
		if event is InputEventMouseButton:
			if event.pressed and event.button_index==MOUSE_BUTTON_LEFT and factions.button(size).has_point(pointer):
				factions.active = not factions.active
				factions.boxes.clear()
				queue_redraw()
				return
			if event.pressed and not in_map(pointer):
				return
			if not observer and event.pressed and event.button_index==MOUSE_BUTTON_RIGHT:
				var id := nearest_beacon(pointer)
				if not id.is_empty():
					toggle()
					if not world.travel(id):
						world.game.notify("Travel unavailable during combat")
					return
			if event.button_index==MOUSE_BUTTON_LEFT:
				drag = event.pressed
			if event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
				var delta := (pointer-size*.5).rotated(-bearing())
				var anchor := center+delta/ratio()
				zoom = clampf(zoom*(1.5 if event.button_index==MOUSE_BUTTON_WHEEL_UP else 1/1.5),1,96)
				center = anchor-delta/ratio()
		elif drag and event is InputEventMouseMotion:
			center -= event.relative.rotated(-bearing())/ratio()
		center = center.clamp(VIEW.position,VIEW.end)
	queue_redraw()


func label(point: Vector2, text: String, tint := CREAM, height := 16) -> void:
	draw_string_outline(ThemeDB.fallback_font,point,text,HORIZONTAL_ALIGNMENT_LEFT,-1,height,5,INK)
	draw_string(ThemeDB.fallback_font,point,text,HORIZONTAL_ALIGNMENT_LEFT,-1,height,tint)


func _draw() -> void:
	sheet.set_shader_parameter("resolution",size)
	sheet.set_shader_parameter("center",center)
	sheet.set_shader_parameter("bearing",Vector2.from_angle(bearing()))
	sheet.set_shader_parameter("pixels",ratio())
	sheet.set_shader_parameter("interval",interval())
	draw_set_transform(project(Vector2.ZERO),bearing(),Vector2.ONE*ratio())
	draw_rect(VIEW,Color("c2a273"),false,1.3/ratio(),true)
	for i in range(routes.size()-1,-1,-1):
		var pen := GOLD if i==0 else (RAIL if i in [3,4] else MINT)
		var width := 2.7 if i==0 else 1.36
		draw_polyline(routes[i],Color("242022cc"),(width+1.7)/ratio(),true)
		draw_polyline(routes[i],pen,width/ratio(),true)
	draw_set_transform(Vector2.ZERO)
	selected = []
	if factions.active:
		factions.paint(self)
	else:
		landmarks()
	var at: Vector3 = world.game.car.position if world.game.car.driving else world.game.player.position
	if observer:
		at = observer.position
	var player: Vector3 = at-world.position
	var here := project(Vector2(player.x,player.z))
	draw_circle(here,10,INK)
	draw_circle(here,6,SELF)
	draw_arc(here,13,0,TAU,36,CREAM,1.6,true)
	if observer:
		var front := -observer.basis.z
		var heading := Vector2(front.x,front.z).normalized().rotated(bearing())
		draw_colored_polygon(PackedVector2Array([here+heading*25.,here+heading*10.+heading.orthogonal()*7.,
			here+heading*10.-heading.orthogonal()*7.]),SELF)
	furniture()
	if selected and not factions.active:
		var title: String = selected[0]+"   •   "+selected[1]
		var w := ThemeDB.fallback_font.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x
		var point := (pointer+Vector2(14,-44)).clamp(Vector2(20,103),size-Vector2(w+26,108))
		draw_rect(Rect2(point-Vector2(10,22),Vector2(w+20,33)),INK)
		label(point,title,GOLD)


func landmarks() -> void:
	if zoom<2.1:
		for region: String in REGIONS:
			var pos := project(REGIONS[region]-Vector2(world.position.x,world.position.z))
			var w := ThemeDB.fallback_font.get_string_size(region,HORIZONTAL_ALIGNMENT_LEFT,-1,13).x
			label(pos-Vector2(w*.5,0.),region,Color("f6dbbada"),13)
	var closest := 18.0
	var labels := []
	for group in ["places","poi"]:
		for row in catalog[group]:
			var pos := project(Vector2(row[2],-row[3]))
			if not in_map(pos):
				continue
			var major: bool = row[0] in HUBS
			var landmark: bool = group=="poi"
			if not major and zoom<(2.1 if landmark else 4.8):
				continue
			var radius: float = 5 if major else (3.8 if landmark else 1.8)
			var tint := MINT if landmark else CREAM
			draw_circle(pos,radius+1.4,INK)
			draw_circle(pos,radius,tint)
			if pos.distance_to(pointer)<closest:
				selected = row
				closest = pos.distance_to(pointer)
			if major or zoom>=18 or (landmark and zoom>=7):
				labels.append([pos,row[0],tint])
	var used: Array[Rect2] = []
	for item in labels:
		var w: float = ThemeDB.fallback_font.get_string_size(item[1],HORIZONTAL_ALIGNMENT_LEFT,-1,15).x
		var rect := Rect2(item[0]+Vector2(12,-15),Vector2(w+7,21))
		if rect.end.x>size.x-20:
			rect.position.x -= w+32
		for lift in [0.,-25.,25.]:
			var test := Rect2(rect.position+Vector2(0,lift),rect.size)
			if not used.any(func(r): return r.intersects(test)):
				label(test.position+Vector2(0,16),item[1],item[2],15)
				used.append(test)
				break
	for id in rings():
		var pt := marker(id)
		draw_circle(pt,9,INK)
		draw_arc(pt,7,0,TAU,20,GOLD,2,true)
		draw_circle(pt,2,GOLD)
	var beacon := nearest_beacon(pointer)
	if beacon!="":
		selected = [world.sectors.catalog[beacon].title,"Right click to fly" if observer else "Right click to travel"]


func furniture() -> void:
	var bottom := size.y-88.
	draw_rect(Rect2(0,0,size.x,76),INK)
	draw_rect(Rect2(0,bottom,size.x,88),INK)
	for y: float in [75.,bottom]:
		draw_line(Vector2(34,y),Vector2(size.x-34,y),Color("796845"))
	label(Vector2(38,36),"TEXAS   /   I-35",GOLD,23)
	var layer := "TERRAIN RELIEF" if surveyed else "REGIONAL MAP"
	label(Vector2(38,59),"FACTION HEADQUARTERS" if factions.active else layer,CREAM,13)
	factions.control(self)
	var at := survey_at(pointer)
	if factions.active:
		var info := "7 alliance bases    ·    Brotherhood    ·    Ironhide Horde"
		if selected:
			info = selected[0]+"    ·    "+selected[1]
		label(Vector2(293,47),info,MUTED,15)
	elif surveyed:
		var h := "%d m contours"%int(interval())
		if in_map(pointer) and VIEW.has_point(at):
			h += "      ·      %+.1f m relative to yard"%world.relief.grade(at.x,at.y)
		label(Vector2(293,47),h,MUTED,15)
	# Graphic scale follows the projection. All distances are simulation metres.
	var scale_m := 1000. if zoom<2. else (200. if zoom<10. else (50. if zoom<28. else 10.))
	var p := Vector2(size.x-286.,54.)
	var q := p+Vector2.RIGHT*ratio()*scale_m
	label(p-Vector2(0,12),"%d m"%int(scale_m),CREAM,14)
	draw_line(p,q,CREAM,2.)
	for e: Vector2 in [p,q]:
		draw_line(e+Vector2.UP*5,e+Vector2.DOWN*2,CREAM,2.)
	var compass := Vector2(size.x-81.,42)
	var up := Vector2.UP.rotated(bearing()-deg_to_rad(23))
	draw_arc(compass,22.,0,TAU,40,Color("827a66"),1.,true)
	draw_colored_polygon(PackedVector2Array([compass+up*19.,compass-up*11.+up.orthogonal()*5.,
		compass,compass-up*11.-up.orthogonal()*5.]),GOLD)
	label(compass+up*32.+Vector2(-6,5),"N",GOLD,12)
	var key := Vector2(38,bottom+32)
	for entry in [["I-35",GOLD,85],["Spurs",MINT,99],["Rail",RAIL,88],["You",SELF,94],["Travel",GOLD,110]]:
		if entry[0]=="You":
			draw_circle(key+Vector2(6,-5),5.,SELF)
		elif entry[0]=="Travel":
			draw_arc(key+Vector2(6,-5),6.,0.,TAU,18,GOLD,2.,true)
		else:
			draw_line(key+Vector2(0,-5),key+Vector2(16,-5),entry[1],2.7)
		var text: String = entry[0]
		if observer:
			text = {"You":"Eye","Travel":"Sites"}.get(text,text)
		label(key+Vector2(25,0),text,CREAM,14)
		key.x += entry[2]
	var hint := "Right click anywhere to fly" if observer else "Right click a gold ring to travel"
	label(Vector2(38,bottom+66),"Scroll to zoom     ·     Drag to pan     ·     "+hint,MUTED,14)
	label(Vector2(size.x-433.,bottom+32),"R    "+("Regional map" if surveyed else "Terrain relief"),GOLD,15)
	label(Vector2(size.x-433.,bottom+66),"Home    Fit map          N    Close",MUTED,14)


func marker(id: String) -> Vector2:
	var xy: Array = world.sectors.catalog[id].xz
	return project(Vector2(xy[0]-world.position.x,xy[1]-world.position.z))


func nearest_beacon(pt: Vector2) -> String:
	if not in_map(pt):
		return ""
	if factions.active:
		var id := factions.hit(pt)
		if id in rings():
			return id
	var best := 13.0
	var choice := ""
	for id in rings():
		var target := marker(id)
		var gap := pt.distance_to(target)
		if in_map(target) and gap<best:
			choice = id
			best = gap
	return choice
