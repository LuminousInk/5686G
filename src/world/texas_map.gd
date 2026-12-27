extends Control

# The corridor runs along the San Antonio–Dallas axis, about 23 degrees east of grid north.
const INK := Color("102328")
const CREAM := Color("ffefcf")
const GOLD := Color("ffbd48")
const MINT := Color("63ffe1")
const VIEW := Rect2(-2500,-14190,5000,14589)
const HUBS := ["San Antone","New Austin","Waco","Dallas","Fort Worth","Brazos Boneyard","San Marcos","New Braunfels"]
var catalog: Dictionary
var world
var center := VIEW.get_center()
var zoom := 1.0
var drag := false
var selected: Array = []
var routes: Array[PackedVector2Array]
var relief: Texture2D
var printed := true
var previous_mouse: int
var pointer := Vector2.ZERO


func setup(owner_world) -> void:
	world = owner_world
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	hide()
	catalog = JSON.parse_string(FileAccess.get_file_as_string("res://world/texas.json"))
	for town in catalog.places:
		town[0] = {"San Antonio":"San Antone","Austin":"New Austin","Temple":"Brazos Boneyard"}.get(town[0],town[0])
	for lane in world.roads:
		var route := PackedVector2Array()
		for sample in lane.samples:
			route.append(Vector2(sample.x,sample.z))
		routes.append(route)


func set_sheet() -> void:
	relief = load("res://world/roadbook.webp" if printed else "res://world/texas.png")


func toggle() -> void:
	if not visible:
		set_sheet()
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


func ratio() -> float:
	return (size.y-50) / VIEW.size.y * zoom


func project(point: Vector2) -> Vector2:
	return size*.5+(point-center)*ratio()


func handle(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed:
		if event.physical_keycode in [KEY_N,KEY_ESCAPE]:
			toggle()
		elif event.physical_keycode==KEY_P and not event.echo:
			printed = not printed
			set_sheet()
		elif event.physical_keycode==KEY_HOME:
			zoom = 1
			center = VIEW.get_center()
	elif event is InputEventMouse:
		pointer = event.position
		if event is InputEventMouseButton:
			if event.pressed and event.button_index==MOUSE_BUTTON_RIGHT:
				var id := nearest_beacon(pointer)
				if not id.is_empty():
					toggle()
					if not world.travel(id):
						world.game.notify("Travel unavailable during combat")
					return
			if event.button_index==MOUSE_BUTTON_LEFT:
				drag = event.pressed
			if event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
				var delta := pointer-size*.5
				var anchor := center+delta/ratio()
				zoom = clampf(zoom*(1.5 if event.button_index==MOUSE_BUTTON_WHEEL_UP else 1/1.5),1,96)
				center = anchor-delta/ratio()
		elif drag and event is InputEventMouseMotion:
			center -= event.relative/ratio()
		center = center.clamp(VIEW.position,VIEW.end)
	queue_redraw()


func label(point: Vector2, text: String, tint := CREAM, height := 16) -> void:
	draw_string_outline(ThemeDB.fallback_font,point,text,HORIZONTAL_ALIGNMENT_LEFT,-1,height,5,INK)
	draw_string(ThemeDB.fallback_font,point,text,HORIZONTAL_ALIGNMENT_LEFT,-1,height,tint)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),INK)
	draw_texture_rect(relief,Rect2(project(VIEW.position),VIEW.size*ratio()),false)
	for i in (0 if printed and zoom<4 else routes.size()):
		draw_set_transform(project(Vector2.ZERO),0,Vector2.ONE*ratio())
		draw_polyline(routes[i],INK,5/ratio(),true)
		draw_polyline(routes[i],[GOLD,MINT,GOLD,Color("ff9fa1"),Color("ff9fa1")][i] if i<5 else GOLD,2.6/ratio(),true)
	draw_set_transform(Vector2.ZERO)
	var closest := 18.0
	selected = []
	var labels := []
	for group in ["places","poi"]:
		for row in catalog[group]:
			var pos := project(Vector2(row[2],-row[3]))
			if not Rect2(Vector2.ZERO,size).has_point(pos):
				continue
			var major: bool = row[0] in HUBS
			var landmark: bool = group=="poi"
			if printed and zoom<5 and not major and not landmark:
				continue
			var radius: float = 5 if major else (4 if landmark else 1.7)
			var tint := MINT if landmark else CREAM
			draw_circle(pos,radius+1.4,INK)
			draw_circle(pos,radius,tint)
			if pos.distance_to(pointer)<closest:
				selected = row
				closest = pos.distance_to(pointer)
			if major or zoom>=18 or (landmark and zoom>=7):
				labels.append([pos,row[0],tint])
	for site in world.stops:
		var pt := project(Vector2(site.x,site.z))
		if not Rect2(Vector2.ZERO,size).has_point(pt):
			continue
		var title: String = world.wayside.name_of(site)
		var color: Color = {"board":CREAM,"rest":MINT,"rocket":Color("ff643d"),"market":GOLD}[site.kind]
		if zoom>=3 or site.kind=="rocket":
			draw_rect(Rect2(pt-Vector2(5,5),Vector2(10,10)),INK)
			draw_rect(Rect2(pt-Vector2(3,3),Vector2(6,6)),color)
			if pt.distance_to(pointer)<closest:
				selected = [title,world.wayside.NAMES[site.kind]]
				closest = pt.distance_to(pointer)
			if zoom>=8:
				labels.push_front([pt,title,color])
	var used: Array[Rect2] = []
	for item in labels:
		var rect := Rect2(item[0]+Vector2(8,-14),Vector2(item[1].length()*9+10,20))
		if not used.any(func(r): return r.intersects(rect)):
			label(item[0]+Vector2(8,5),item[1],item[2],14)
			used.append(rect)
	for id in world.game.progress.beacons:
		var pt := marker(id)
		draw_circle(pt,9,INK)
		draw_arc(pt,7,0,TAU,20,GOLD,2,true)
		draw_circle(pt,2,GOLD)
	var beacon := nearest_beacon(pointer)
	if beacon!="":
		selected = [world.sectors.catalog[beacon].title,"Right click to travel"]
	var player: Vector3 = world.game.player.position-world.position
	var here := project(Vector2(player.x,player.z))
	draw_circle(here,10,INK)
	draw_circle(here,7,Color("ff6446"))
	label(Vector2(24,40),"LONE STAR   /   ROAD GUIDE" if printed else "TEXAS   /   RELIEF",GOLD,23)
	label(Vector2(24,69),"I-35   •   SH-130 in teal")
	label(Vector2(24,95),"Cities and towns",CREAM)
	label(Vector2(24,120),"Points of interest",MINT)
	label(Vector2(24,145),"Temple rail lines",Color("ff9fa1"))
	label(Vector2(24,223),"P   Switch map style")
	label(Vector2(24,248),"Red squares   /   Red Rocket",Color("ff855c"))
	label(Vector2(24,273),"Zoom for markets, rest stops and signs")
	label(Vector2(24,170),"Your location",Color("ff8069"))
	label(Vector2(24,195),"Gold rings   /   Right click to travel",GOLD)
	label(Vector2(24,size.y-51),"Scroll to zoom   /   Drag to pan   /   Hover for names")
	label(Vector2(24,size.y-25),"Home   Reset       N   Close       •       True north points upper left")
	if selected:
		label(pointer.clamp(Vector2(12,90),size-Vector2(320,45))+Vector2(12,-30),
			selected[0]+"   •   "+selected[1],GOLD)

func marker(id: String) -> Vector2:
	var xy: Array = world.sectors.catalog[id].xz
	return project(Vector2(xy[0]-world.position.x,xy[1]-world.position.z))


func nearest_beacon(pt: Vector2) -> String:
	var best := 13.0
	var choice := ""
	for id in world.game.progress.beacons:
		var gap := pt.distance_to(marker(id))
		if gap<best:
			choice = id
			best = gap
	return choice
