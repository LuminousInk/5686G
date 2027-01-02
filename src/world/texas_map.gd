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
		# Nothing is picked until a finger picks it.
		pointer = Vector2(-9999,-9999) if Front.touch else get_local_mouse_position()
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
	if event is InputEventJoypadButton:
		if visible and event.pressed and event.button_index in [JOY_BUTTON_B,JOY_BUTTON_START]:
			toggle()
		return
	if event is InputEventKey and event.pressed:
		if event.physical_keycode in [KEY_N,KEY_ESCAPE] and not event.echo:
			toggle()
		elif event.physical_keycode==KEY_P and not event.echo:
			printed = not printed
			set_sheet()
		elif event.physical_keycode==KEY_HOME:
			zoom = 1
			center = VIEW.get_center()
		elif event.physical_keycode==KEY_EQUAL:
			magnify(1.5,size*.5)
		elif event.physical_keycode==KEY_MINUS:
			magnify(1/1.5,size*.5)
		elif event.physical_keycode==KEY_T and Front.touch and ready_to_go():
			go(nearest_beacon(pointer))
			return
	elif event is InputEventMouse:
		pointer = event.position
		if event is InputEventMouseButton:
			if event.pressed and event.button_index==MOUSE_BUTTON_RIGHT:
				var id := nearest_beacon(pointer)
				if not id.is_empty():
					go(id)
					return
			if event.button_index==MOUSE_BUTTON_LEFT:
				drag = event.pressed
			if event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
				magnify(1.5 if event.button_index==MOUSE_BUTTON_WHEEL_UP else 1/1.5,pointer)
		elif drag and event is InputEventMouseMotion:
			if (event.button_mask & MOUSE_BUTTON_MASK_LEFT)!=0:
				center -= event.relative/ratio()
			else:
				drag = false
		center = center.clamp(VIEW.position,VIEW.end)
	queue_redraw()


func go(id: String) -> void:
	var reason: String = world.travel_block_reason(id)
	if not reason.is_empty():
		selected = [world.sectors.catalog[id].title,reason]
		queue_redraw()
		return
	toggle()
	if not world.travel(id):
		world.game.notify("Travel unavailable")


# Keep whatever is under this point where it is.
func magnify(by: float, at: Vector2) -> void:
	var chosen := center+(pointer-size*.5)/ratio()
	var anchor := center+(at-size*.5)/ratio()
	zoom = clampf(zoom*by,1,96)
	center = (anchor-(at-size*.5)/ratio()).clamp(VIEW.position,VIEW.end)
	if Front.touch:
		pointer = project(chosen)
	queue_redraw()


# Fingers: a touch names what is under it, and dragging takes the map along.
func point(at: Vector2) -> void:
	pointer = at
	queue_redraw()


func pan(by: Vector2) -> void:
	var chosen := center+(pointer-size*.5)/ratio()
	center = (center-by/ratio()).clamp(VIEW.position,VIEW.end)
	pointer = project(chosen)
	queue_redraw()


func ready_to_go() -> bool:
	var id := nearest_beacon(pointer)
	return not id.is_empty() and world.travel_block_reason(id).is_empty()


func label(point: Vector2, text: String, tint := CREAM, height := 16, outline := 5) -> void:
	draw_string_outline(ThemeDB.fallback_font,point,text,HORIZONTAL_ALIGNMENT_LEFT,-1,height,outline,INK)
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
	# Named campaign discoveries have priority over ordinary geographical labels.
	labels = discovered_labels()+labels
	for item in label_layout(labels):
		label(item[0],item[1],item[2],14)
	for id in world.game.progress.beacons:
		var pt := marker(id)
		draw_circle(pt,9,INK)
		draw_arc(pt,7,0,TAU,20,GOLD,2,true)
		draw_circle(pt,2,GOLD)
	var beacon := nearest_beacon(pointer)
	if beacon!="":
		var reason: String = world.travel_block_reason(beacon)
		selected = [world.sectors.catalog[beacon].title,("Press TRAVEL to go" if Front.touch else "Right click to travel") if reason.is_empty() else reason]
	var player: Vector3 = world.game.player.position-world.position
	var here := project(Vector2(player.x,player.z))
	draw_circle(here,10,INK)
	draw_circle(here,7,Color("ff6446"))
	for entry in legend_layout():
		label(entry[1],entry[0],entry[2],entry[3],3 if size.x<=760 else 5)
	if selected:
		draw_tooltip(selected[0]+"   •   "+selected[1])


# Compact copy keeps the same controls and map keys inside the actual viewport.
func legend_layout() -> Array:
	var rows := mouse_legend()
	if not Front.touch:
		return rows
	var touch := {"Gold rings   /   Right click to travel":"Gold rings   /   Tap one, then TRAVEL","P   Switch map style":"",
		"Scroll to zoom   /   Drag to pan   /   Hover for names":"Pinch to zoom   /   Drag to pan   /   Tap for names",
		"Home   Reset       N   Close       •       True north points upper left":"True north points upper left",
		"Gold rings · Right click travel":"Gold rings · Tap, then TRAVEL","Scroll: zoom · Drag: pan":"Pinch: zoom · Drag: pan",
		"P: style · Home: reset":"","N / Esc: close · True north ↖":"True north ↖"}
	for row in rows:
		row[0] = touch.get(row[0],row[0])
	return rows.filter(func(row): return row[0]!="")


func mouse_legend() -> Array:
	if size.x>760:
		return [
			["LONE STAR   /   ROAD GUIDE" if printed else "TEXAS   /   RELIEF",Vector2(24,40),GOLD,23],
			["I-35   •   SH-130 in teal",Vector2(24,69),CREAM,16],
			["Cities and towns",Vector2(24,95),CREAM,16],
			["Points of interest",Vector2(24,120),MINT,16],
			["Temple rail lines",Vector2(24,145),Color("ff9fa1"),16],
			["Your location",Vector2(24,170),Color("ff8069"),16],
			["Gold rings   /   Right click to travel",Vector2(24,195),GOLD,16],
			["P   Switch map style",Vector2(24,223),CREAM,16],
			["Red squares   /   Red Rocket",Vector2(24,248),Color("ff855c"),16],
			["Zoom for markets, rest stops and signs",Vector2(24,273),CREAM,16],
			["Scroll to zoom   /   Drag to pan   /   Hover for names",Vector2(24,size.y-51),CREAM,16],
			["Home   Reset       N   Close       •       True north points upper left",Vector2(24,size.y-25),CREAM,16]]
	var face := ThemeDB.fallback_font
	var rows := []
	var top := [["TEXAS / I-35",GOLD,20],["I-35 · SH-130 in teal",CREAM,14],
		["Cities / towns",CREAM,14],["Points of interest",MINT,14],["Temple rail lines",Color("ff9fa1"),14],
		["Your location",Color("ff8069"),14],["Gold rings · Right click travel",GOLD,14]]
	var y := 12.0
	for row in top:
		var points: int = row[2]
		rows.append([row[0],Vector2(16,y+face.get_ascent(points)),row[1],points])
		y += face.get_height(points)+6.0
	var bottom := ["Scroll: zoom · Drag: pan","P: style · Home: reset","N / Esc: close · True north ↖"]
	y = size.y-12.0
	for i in range(bottom.size()-1,-1,-1):
		y -= face.get_height(14)
		rows.append([bottom[i],Vector2(16,y+face.get_ascent(14)),CREAM,14])
		y -= 6.0
	return rows

# Measure and wrap the actual source title/reason, not a fixed 320 px guess.
func tooltip_rect(text: String, anchor: Vector2) -> Rect2:
	var face := ThemeDB.fallback_font
	var width := minf(maxf(1.0,size.x-36.0),ceilf(face.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x)+2.0)
	var height := ceilf(face.get_multiline_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,width,16).y)
	var at := Vector2(clampf(anchor.x+12.0,12.0,maxf(12.0,size.x-width-12.0)),
		clampf(anchor.y-height-16.0,12.0,maxf(12.0,size.y-height-12.0)))
	return Rect2(at,Vector2(width,height))


func draw_tooltip(text: String) -> void:
	var face := ThemeDB.fallback_font
	var box := tooltip_rect(text,pointer)
	draw_rect(box.grow(6),Color(INK,.94))
	draw_multiline_string(face,box.position+Vector2(0,face.get_ascent(16)),text,HORIZONTAL_ALIGNMENT_LEFT,box.size.x,16,-1,GOLD)


# Use the same fallback font, size and outline as label() so actual ink and
# its outline stay inside the viewport. Campaign titles keep priority over
# ordinary geography; geography retains its original right-side order.
func label_layout(labels: Array) -> Array:
	var used: Array[Rect2] = []
	var result := []
	var face := ThemeDB.fallback_font
	var ascent := face.get_ascent(14)
	var descent := face.get_descent(14)
	const OUTLINE: float = 5.
	const MARKER_GAP: float = 15.
	var screen := Rect2(Vector2.ZERO,size)
	for item in labels:
		var text: String = item[1]
		var point: Vector2 = item[0]
		var width := ceilf(face.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,14).x)
		var discovered: bool = item.size()>3 and item[3]==true
		var positions: Array[Vector2] = []
		if discovered:
			if width+2.*OUTLINE>size.x or ascent+descent+2.*OUTLINE>size.y:
				continue
			var baseline := clampf(point.y+5.,ascent+OUTLINE,size.y-descent-OUTLINE)
			# Try right then left. Near a corner, try above/below the marker.
			positions.append(Vector2(point.x+MARKER_GAP,baseline))
			positions.append(Vector2(point.x-MARKER_GAP-width,baseline))
			var centered := clampf(point.x-width*.5,OUTLINE,size.x-width-OUTLINE)
			positions.append(Vector2(centered,point.y-MARKER_GAP-descent))
			positions.append(Vector2(centered,point.y+MARKER_GAP+ascent))
		else:
			positions.append(point+Vector2(8,5))
		for baseline: Vector2 in positions:
			var rect := Rect2(baseline-Vector2(OUTLINE,ascent+OUTLINE),Vector2(width+2.*OUTLINE,ascent+descent+2.*OUTLINE))
			if not screen.encloses(rect) or used.any(func(other): return other.intersects(rect)):
				continue
			result.append([baseline,text,item[2],rect])
			used.append(rect)
			break
	return result


# Discovered game locations are named even without pointer hover. Keep the
# exploration reveal: no unvisited sector titles appear in this layer.
func discovered_labels() -> Array:
	var rows := []
	if zoom<8.:
		return rows
	for id in world.game.progress.beacons:
		if not world.sectors.catalog.has(id):
			continue
		var point := marker(id)
		if Rect2(Vector2.ZERO,size).has_point(point):
			rows.append([point,world.sectors.catalog[id].title,GOLD,true])
	return rows


func marker(id: String) -> Vector2:
	var xy: Array = world.sectors.catalog[id].xz
	return project(Vector2(xy[0]-world.position.x,xy[1]-world.position.z))


func nearest_beacon(pt: Vector2) -> String:
	# A fingertip is wider than a mouse pointer.
	var best := 13.0 if not Front.touch else maxf(26.0,size.y*.045)
	var choice := ""
	for id in world.game.progress.beacons:
		var gap := pt.distance_to(marker(id))
		if gap<best:
			choice = id
			best = gap
	return choice
