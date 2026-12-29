extends Node

# Local service roads only. Follow the terrain through both wheel paths.
# Reuse the same lane shader and winding as the intercity road network.
const Lane := preload("res://world/highway.gd")
const WIDTHS := [-4.3,-3.64,-3.53,-1.9,-.07,.07,1.9,3.53,3.64,4.3]
var path := PackedVector2Array()
var crossing := false
var breadth := 1.


# Single service loop between the crew rooms, the hanging line and
# the rampart. The western ends die into the existing I-35 shoulders.
func station_loop() -> void:
	breadth = .64
	line(Vector2(23.5,-135.25),Vector2(120.85,-135.25))
	turn(Vector2(120.85,-119.1),16.15,-PI*.5,0.)
	line(Vector2(137.,-119.1),Vector2(137.,-110.28))
	turn(Vector2(123.,-110.28),14.,0.,PI*.5)
	line(Vector2(123.,-96.28),Vector2(11.,-96.28))


# Take deliveries off the west approach and past the last stock pen.
# The lane ends in the dirt turnaround between the two trades.
func yards() -> void:
	breadth = .71
	line(Vector2(30.,51.5),Vector2(59.,51.5))
	turn(Vector2(59.,36.),15.5,PI*.5,0.)
	line(Vector2(74.5,36.),Vector2(74.5,-.5))
	turn(Vector2(59.5,-.5),15.,0.,-PI*.5)
	line(Vector2(59.5,-15.5),Vector2(11.,-15.5))


func line(a: Vector2, b: Vector2) -> void:
	var count := ceili(a.distance_to(b)/1.5)
	for i in count:
		path.append(a.lerp(b,float(i)/count))


func turn(center: Vector2, radius: float, start: float, end: float) -> void:
	var count := ceili(radius*absf(end-start)/1.42)
	for i in count:
		path.append(center+Vector2.from_angle(lerpf(start,end,float(i)/count))*radius)


func row(site, index: int) -> PackedVector3Array:
	var edge := mini(index,path.size()-1-index)
	var a := path[maxi(0,index-1)]
	var b := path[mini(path.size()-1,index+1)]
	var right := -a.direction_to(b).orthogonal()
	var out := PackedVector3Array()
	for x: float in WIDTHS:
		var at := path[index]+right*x*breadth
		var y: float = site.ground(at.x,at.y)
		var lift := lerpf(-.079,.091,smoothstep(0,4,edge))
		if crossing and at.x>-44.:
			# North rail has a .193 m bed and .142 m rail heads here.
			# Blend the flangeway paving into I-35 and leave the steel proud.
			var top := lerpf(.091,.296,smoothstep(-44.,-36.,at.x))
			lift = lerpf(.151,top,smoothstep(0.,3.15,-at.x-6.5))
		lift = lerpf(lift,-.031,smoothstep(3.64,4.3,absf(x)))
		out.append(Vector3(at.x,y+lift,at.y))
	return out


var lane: Lane
var surface := SurfaceTool.new()
var faces := PackedVector3Array()
var distance := 0.
var index := 1
var edge_row := PackedVector3Array()


func pave(site) -> void:
	site.add_child(self)
	lane = Lane.new()
	lane.name = "Street"
	lane.half = 4.3*breadth
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_material(lane.road_finish())
	edge_row = row(site,0)
	extend(site)


# Carry the previous seam, dash count and UV distance through each slice.
# No partial collider enters the world.
func extend(site) -> void:
	var stop := mini(index+8,path.size())
	for i in range(index,stop):
		var b := row(site,i)
		var next_distance := distance+path[i].distance_to(path[i-1])
		for j in range(1,WIDTHS.size()):
			var color := Color("514d49")
			if i>6 and i<path.size()-6:
				if j in [2,8]:
					color = Color("ded4af")
				if j==5 and i%6<3 and breadth>.85:
					color = Color("d9a53c")
			var uv := Vector4(WIDTHS[j-1]*breadth,WIDTHS[j]*breadth,distance,next_distance)
			lane.quad(surface,edge_row[j-1],b[j-1],edge_row[j],b[j],color,faces,true,uv)
		distance = next_distance
		edge_row = b
	index = stop
	if index<path.size():
		site.stream.steps.push_front(extend.bind(site))
	else:
		site.stream.steps.push_front(publish.bind(site))


func publish(site) -> void:
	var skin := MeshInstance3D.new()
	skin.mesh = surface.commit()
	skin.visibility_range_end = 425.
	skin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	site.add_child(skin)
	var road := ConcavePolygonShape3D.new()
	road.backface_collision = true
	road.set_faces(faces)
	site.add_hit(road,Transform3D.IDENTITY,"street")
	queue_free()


func _exit_tree() -> void:
	# Lane is a detached helper. Also free it on an interrupted stream.
	if is_instance_valid(lane):
		lane.free()



# Flare the bus apron down on three sides. The old square east lip
# stopped the existing street pursuit at x = -50.84.
func layby(site) -> void:
	site.add_child(self)
	lane = Lane.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_material(lane.road_finish())
	var xs := [-49.6,-51.18,-55.,-58.82,-60.4]
	var zs := [-10.265,-8.95,-7.25,-5.34]
	var previous := PackedVector3Array()
	for i in zs.size():
		var strip := PackedVector3Array()
		for j in xs.size():
			var soil: float = site.ground(xs[j],zs[i])
			var y: float = lerpf(-24.81,soil-.018,inverse_lerp(zs[0],zs.back(),zs[i]))
			if j==0 or j==xs.size()-1:
				y = soil-.027
			strip.append(Vector3(xs[j],y,zs[i]))
			if i and j:
				var uv := Vector4(xs[j-1],xs[j],zs[i-1],zs[i])
				lane.quad(surface,previous[j-1],strip[j-1],previous[j],strip[j],Color("685e55"),faces,true,uv)
		previous = strip
	publish(site)
