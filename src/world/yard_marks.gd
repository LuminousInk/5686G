class_name YardMarks
extends SubViewport

# Paints where the ballast lies, where wheels and boots go, and where engines dripped.
# Drawn once from the yard's own track plan; the ground shaders read it. Red ballast, green traffic, blue oil.
const SPAN := 128.0
const SIDE := 1024
const TRACK := [[4.3,.22],[3.5,.30],[2.9,.48]]
const RUT := [[.95,.16],[.62,.30],[.36,.42]]
const BOOTS := [[1.7,.10],[1.0,.16],[.55,.18]]
var routes: Array = []
var roads: Array = []
var paths: Array = []
var stains: Array = []


func _init(plan: Dictionary, zone: Dictionary) -> void:
	size = Vector2i(SIDE,SIDE)
	disable_3d = true
	transparent_bg = false
	msaa_2d = Viewport.MSAA_4X
	render_target_update_mode = SubViewport.UPDATE_ONCE
	var dice := RandomNumberGenerator.new()
	dice.seed = 77
	for route in zone.yard.routes.values()+plan.yard.tracks:
		routes.append(line(route))
	for degrees in zone.yard.angles:
		var out := Vector2.UP.rotated(deg_to_rad(degrees))
		routes.append(PackedVector2Array([out*7.9,out*31.4]))
		# Engines stood on the bay roads for years.
		for i in 5:
			stains.append([out*dice.randf_range(10,30)+out.orthogonal()*dice.randf_range(-.7,.7),dice.randf_range(.25,.85),dice.randf_range(.35,.9)])
	# Trucks come in by the three gates and swing round the turntable; people cut straight across.
	var ring := PackedVector2Array()
	for i in 49:
		var a := TAU*i/48.0
		ring.append(Vector2(cos(a),sin(a))*(11.6+.7*sin(a*3.0+1.0)))
	roads.append(ring)
	for i in zone.yard.lanes.size():
		var gate: Dictionary = plan.yard.entries[i]
		if gate.has("end"):
			var turns := line(gate.path+[gate.end])
			for leg in turns.size()-1:
				roads.append(bend(turns[leg],turns[leg+1],dice))
			continue
		var lane: Dictionary = zone.yard.lanes[i]
		var from := Vector2(lane.entry[0],lane.entry[1])
		var to := Vector2(lane.end[0],lane.end[1]).normalized()*11.4
		roads.append(bend(from.normalized()*72,to,dice))
		roads.append(bend(from.normalized()*72+from.orthogonal().normalized()*2.0,to.rotated(.35),dice))
	for plot in plan.plots:
		var spot := Vector2(plot.position[0],plot.position[1])
		if spot.length()<48:
			paths.append(bend(spot,spot.normalized()*11.0,dice))
			paths.append(bend(spot,Vector2(-8,-16),dice))
	for i in 26:
		stains.append([Vector2(dice.randf_range(-40,48),dice.randf_range(-14,32)),dice.randf_range(.15,.6),dice.randf_range(.2,.6)])
	for i in 6:
		stains.append([Vector2(8,14)+Vector2(dice.randfn(0,1.3),dice.randfn(0,1.3)),dice.randf_range(.2,.6),.7])
	var canvas := Node2D.new()
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	canvas.material = add
	canvas.draw.connect(paint.bind(canvas))
	var black := ColorRect.new()
	black.color = Color.BLACK
	black.size = Vector2(SIDE,SIDE)
	add_child(black)
	add_child(canvas)


static func line(route: Array) -> PackedVector2Array:
	var points := PackedVector2Array()
	for p in route:
		points.append(Vector2(p[0],p[1]))
	return points


static func bend(from: Vector2, to: Vector2, dice: RandomNumberGenerator) -> PackedVector2Array:
	var side := (to-from).orthogonal()*dice.randf_range(-.10,.10)
	var points := PackedVector2Array()
	for i in 25:
		var t := i/24.0
		points.append(from.lerp(to,t)+side*sin(t*PI)+side*.25*sin(t*PI*3))
	return points


static func beside(points: PackedVector2Array, reach: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in points.size():
		var way := points[mini(i+1,points.size()-1)]-points[maxi(i-1,0)]
		out.append(points[i]+way.orthogonal().normalized()*reach)
	return out


func paint(canvas: Node2D) -> void:
	var scale_to := SIDE/SPAN
	canvas.draw_set_transform(Vector2.ONE*SIDE*.5,0,Vector2.ONE*scale_to)
	for points in routes:
		for band in TRACK:
			canvas.draw_polyline(points,Color(band[1],0,0),band[0],true)
	for points in roads:
		for side in [-.82,.82]:
			var rut := beside(points,side)
			for band in RUT:
				canvas.draw_polyline(rut,Color(0,band[1]*.9,0),band[0],true)
	for points in paths:
		for band in BOOTS:
			canvas.draw_polyline(points,Color(0,band[1],0),band[0],true)
	for spot in stains:
		for i in 4:
			canvas.draw_circle(spot[0],spot[1]*(1-.22*i),Color(0,0,spot[2]*.3))
