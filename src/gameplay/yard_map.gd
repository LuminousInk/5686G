extends Control

const INK := Color("141612e0")
const PAPER := Color("ffd98a")
const AMBER := Color("ffb642")
const ATTACK := Color("ec3a22")
const ALLY := Color("fff0cf")
var game
var camera := Camera3D.new()
var rig
var previous: Dictionary
var board := PlotBoard.new()


func _ready() -> void:
	game = get_parent().get_parent()
	rig = game.get_parent().lighting
	hide()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.position = Vector3(0,105,48)
	camera.rotation.x = -atan2(105.0,43.0)
	camera.size = 90
	add_child(camera)
	board.setup(self,game)


func toggle() -> void:
	if visible:
		hide()
		rig.sun.directional_shadow_max_distance = previous.shadows
		rig.env.fog_enabled = previous.fog
		rig.env.volumetric_fog_enabled = previous.dust
		rig.exposure.auto_exposure_min_exposure_value = previous.low
		rig.exposure.auto_exposure_max_exposure_value = previous.high
		game.player.camera.make_current()
		game.hud.show()
	else:
		game.yard.select(-1)
		game.player.move(Vector2.ZERO)
		previous = {"shadows":rig.sun.directional_shadow_max_distance,"fog":rig.env.fog_enabled,
			"dust":rig.env.volumetric_fog_enabled,"low":rig.exposure.auto_exposure_min_exposure_value,
			"high":rig.exposure.auto_exposure_max_exposure_value}
		rig.sun.directional_shadow_max_distance = 205
		# Phones build every surface again when fog goes off, a freeze of seconds. Thin it to nothing instead.
		camera.environment = clear_air() if RenderingServer.get_current_rendering_method()=="gl_compatibility" else null
		rig.env.fog_enabled = camera.environment!=null and previous.fog
		rig.env.volumetric_fog_enabled = false
		rig.exposure.auto_exposure_min_exposure_value = 4.0
		rig.exposure.auto_exposure_max_exposure_value = 4.0
		game.hud.hide()
		camera.make_current()
		show()


# The yard's own light with nothing in the air.
func clear_air() -> Environment:
	var air: Environment = rig.env.duplicate()
	air.fog_density = 0
	air.fog_height_density = 0
	air.fog_sky_affect = 0
	return air


func _process(_delta: float) -> void:
	if visible:
		if camera.environment:
			for key in ["ambient_light_color","ambient_light_energy","ambient_light_sky_contribution"]:
				camera.environment.set(key,rig.env.get(key))
		var view := get_viewport_rect().size
		camera.size = maxf(82,128*view.y/view.x)
		queue_redraw()


func project(point: Vector3) -> Vector2:
	return camera.unproject_position(point)


func caption(at: Vector2, text: String, color: Color, font_size := 15) -> void:
	var font := HudArt.font()
	var width := font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x
	at = at.round()
	var box := Rect2(at-Vector2(width/2+11,15),Vector2(width+22,30)).abs()
	draw_rect(box,INK)
	draw_rect(box,Color(AMBER,.7),false,1)
	draw_string(font,at+Vector2(-width/2,5),text,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size,color)


func marker(at: Vector2, color: Color, radius: float) -> void:
	draw_circle(at,radius+2,INK)
	draw_circle(at,radius,color)


func _draw() -> void:
	if not game or not camera.is_current():
		return
	var view := get_viewport_rect().size
	var wave = game.yard.defense
	var counts: Array = wave.counts()
	var scale_m := view.y/camera.size
	draw_rect(Rect2(Vector2.ZERO,view),Color(0.03,0.05,0.06,.17))
	board.draw()
	for i in wave.lanes.size():
		var lane: Dictionary = wave.lanes[i]
		var points: Array = wave.way(lane).map(func(point): return project(point))
		var end: Vector2 = points[-1]
		var start: Vector2 = points[-2]
		var gate: Vector2 = points[0]
		for n in points.size()-2:
			draw_line(points[n],points[n+1],INK,7,true)
			draw_line(points[n],points[n+1],ATTACK,4,true)
		var axis := start.direction_to(end)
		var side := axis.orthogonal()
		# Highlight the open fire corridor between the choke and the apron.
		var center := end-axis*scale_m*8
		var length := scale_m*5.7
		var width := scale_m*(4.2 if i==2 else 2.0)
		var area := PackedVector2Array([center-axis*length-side*width,center+axis*length-side*width,
			center+axis*length+side*width,center-axis*length+side*width])
		draw_colored_polygon(area,Color(1,.52,.07,.32))
		area.append(area[0])
		draw_polyline(area,AMBER,2,true)
		var tip := center-axis*length
		draw_line(start,tip,INK,7,true)
		draw_line(start,tip,ATTACK,4,true)
		for t in [.31,.63,.96]:
			var a := start.lerp(tip,t)
			var arrow := PackedVector2Array([a-axis*9-side*7,a,a-axis*9+side*7])
			draw_polyline(arrow,INK,7,true)
			draw_polyline(arrow,ATTACK,4,true)
		marker(gate,ATTACK,6)
		var tag: String = lane.name.to_upper()
		if wave.active:
			tag += "   /   %d" % counts[i]
		# The front runs off the bottom of the map, so its name stands beside the road.
		gate.y = minf(gate.y,view.y-60)
		var offset := Vector2(100,0) if i==2 else Vector2(0,-60)
		draw_line(gate,gate+offset.normalized()*48,INK,2)
		caption(gate+offset,tag,PAPER)
		var pad := project(wave.ground(lane.pad))
		marker(pad,INK,9)
		draw_arc(pad,7,0,TAU,32,ALLY,2,true)
		draw_line(pad-Vector2(4,0),pad+Vector2(4,0),ALLY,2)
		draw_line(pad-Vector2(0,4),pad+Vector2(0,4),ALLY,2)
	for point in game.yard.placed:
		marker(project(point),ALLY,5)
	for enemy in wave.attackers:
		if is_instance_valid(enemy) and enemy.visible:
			marker(project(enemy.position),ATTACK,5)
	marker(project(game.player.position),PAPER,4)
	var gate: Array = game.plots.plan.yard.through
	caption(project(Vector3(gate[0]+6,0,gate[1]+9.5)),"BOXCAR GATE",PAPER,14)
	caption(project(Vector3(66,0,13)),"DALLAS   →",PAPER,14)
	caption(project(Vector3(-60,0,20)),"SAN ANTONE   ↙",PAPER,14)
	var power = game.plots.power
	var power_ink := AMBER if power.dark.is_empty() else ATTACK
	if Front.touch and view.x>=480. and view.x<=760. and view.y>=320. and view.y<=429. and view.x>=view.y:
		_compact_header(view,power.used(),power.supply,power_ink)
	else:
		caption(Vector2(144,33),"TAP A PLOT TO BUILD" if Front.touch else "BRAZOS BONEYARD",AMBER,17)
		caption(Vector2(view.x*.5,33),"POWER   %d used of %d" % [power.used(),power.supply],power_ink,17)
	if not Front.touch:
		caption(Vector2(view.x-305,view.y-32),"Arrows, Enter   Plot     B   Build by hand     V   Start wave     M   Return",PAPER)
	caption(Vector2(92,view.y-32),"→   Approach",ATTACK)
	caption(Vector2(228,view.y-32),"□   Fire zone",AMBER)
	caption(Vector2(363,view.y-32),"+   Turret site",ALLY)



# Keep both actual map captions left of the largest possible top touch target
# (map BELL: x=290, radius=44, hit radius=1.18 * radius). No input changes.
func _compact_header(view: Vector2, used: int, supply: int, ink: Color) -> void:
	var face := HudArt.font()
	var title := "TAP A PLOT TO BUILD"
	var reading := "POWER %d/%d USED" % [used,supply]
	var left := 8.
	var gap := 6.
	var limit := view.x-(290.+44.*1.18)*view.y/720.-gap
	var points := 17
	var a := face.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,points).x+22.
	var b := face.get_string_size(reading,HORIZONTAL_ALIGNMENT_LEFT,-1,points).x+22.
	while points>12 and left+a+gap+b>limit:
		points -= 1
		a = face.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,points).x+22.
		b = face.get_string_size(reading,HORIZONTAL_ALIGNMENT_LEFT,-1,points).x+22.
	if left+a+gap+b<=limit:
		caption(Vector2(left+a*.5,33.),title,AMBER,points)
		caption(Vector2(left+a+gap+b*.5,33.),reading,ink,points)
	else:
		# A narrow square-ish landscape can need two rows; each remains readable.
		caption(Vector2(left+a*.5,25.),title,AMBER,points)
		caption(Vector2(left+b*.5,57.),reading,ink,points)
