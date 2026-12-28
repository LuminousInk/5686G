extends RoadLane

# Road Generator lane spline, streamed as continuous custom pavement ribbons.
var samples := PackedVector3Array()
var mask := ProtonScatterPathShape.new()
var half: float
var terrain_profile
var bins := {}
const BIN := 32.0
var asphalt := StandardMaterial3D.new()


func build(points: Array, width: float, relief = null) -> void:
	terrain_profile = relief
	half = width/2
	curve = Curve3D.new()
	curve.bake_interval = 2
	for pair in points:
		samples.append(Vector3(pair[0],0,pair[1]))
	for i in samples.size():
		var p := samples[i]
		var prev := samples[maxi(0,i-1)]
		var after := samples[mini(i+1,samples.size()-1)]
		var tangent := prev.direction_to(after)
		if i==1 and p.z==prev.z:
			tangent = Vector3.RIGHT
		if (i>0 and prev.x==p.x) or (i+1<samples.size() and p.x==after.x):
			tangent = Vector3.FORWARD if after.z<prev.z else Vector3.BACK
		curve.add_point(p,-tangent*p.distance_to(prev)/3,tangent*p.distance_to(after)/3)
	mask.closed = false
	mask.thickness = width+10
	mask.curve = curve
	asphalt.vertex_color_use_as_albedo = true
	asphalt.vertex_color_is_srgb = true
	asphalt.cull_mode = BaseMaterial3D.CULL_DISABLED
	asphalt.roughness = .93
	samples = curve.get_baked_points()
	if relief:
		for i in samples.size():
			var point := samples[i]
			point = drape(point)
			samples[i] = point
			var key := Vector2i(floori(point.x/BIN),floori(point.z/BIN))
			if not bins.has(key):
				bins[key] = []
			bins[key].append(Vector2(point.x,point.z))


# Reject distant outcrops without projecting every candidate onto the entire spline.
func nearby(point: Vector3, margin: float) -> bool:
	var center := Vector2(point.x,point.z)
	var radius := half+margin+2.0 # one full spline sample of padding
	for x in range(floori((point.x-radius)/BIN),floori((point.x+radius)/BIN)+1):
		for z in range(floori((point.z-radius)/BIN),floori((point.z+radius)/BIN)+1):
			var key := Vector2i(x,z)
			if bins.has(key):
				for sample: Vector2 in bins[key]:
					if center.distance_squared_to(sample)<=radius*radius:
						return true
	return false


# Sample by longitudinal station. Nearest to x=0 drifts on oblique road segments.
func at_north(metres: float) -> Vector3:
	var low := 0
	var high := samples.size()-1
	while high-low>1:
		var mid := (low+high)/2
		if -samples[mid].z<metres:
			low = mid
		else:
			high = mid
	var a := samples[low]
	var b := samples[high]
	return a.lerp(b,clampf(inverse_lerp(a.z,b.z,-metres),0,1)) if a.z!=b.z else a


# The relief owns the terrain. Pavement and ballast sample it in both axes.
func drape(point: Vector3) -> Vector3:
	point.y = terrain_profile.deck(point.x,point.z)
	var delta: Vector3 = point-terrain_profile.depot
	point.y += .18*smoothstep(90,116,maxf(absf(delta.x),absf(delta.z)))
	return point


func quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, paint: Color, faces: PackedVector3Array = PackedVector3Array(), solid := false, inner := 0., outer := 0.) -> void:
	var normal := (c-a).cross(b-a).normalized()
	if normal.y<0:
		normal = -normal
	st.set_color(paint)
	st.set_normal(normal)
	# UV.y is the distance from the centreline in metres, including bends.
	for i in [0,1,2,2,1,3]:
		var v: Vector3 = [a,b,c,d][i]
		st.set_uv(Vector2(0.,inner if i<2 else outer))
		st.add_vertex(v)
		if solid:
			faces.append(v)


func apron(st: SurfaceTool, a: Vector3, b: Vector3) -> void:
	quad(st,a,b,a-Vector3.UP*.65,b-Vector3.UP*.65,Color("584b41"),PackedVector3Array(),false,half,half)


func shoulder(st: SurfaceTool,a: Vector3,b: Vector3,c: Vector3,d: Vector3) -> void:
	st.set_normal(Vector3.UP)
	for i in [0,1,2,2,1,3]:
		var weight := 0. if i<2 else 1.
		st.set_color(Color(.32,.30,.29,weight))
		st.set_uv(Vector2(weight,half+2.9*weight))
		st.add_vertex([a,b,c,d][i])


func section(parent: Node3D, cell: int, span: float) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var faces := PackedVector3Array()
	var right := samples[0].direction_to(samples[1]).cross(Vector3.UP).normalized()
	var level := .032 if half>6 else .024
	# Paint shares the pavement vertices and therefore the wheel collision surface.
	var cuts := [0.0,.11,.25,2.0,3.61,3.79,5.5,7.11,7.29,8.0] if half>6 else [0.0,.11,.25,2.0,4.11,4.29,5.0]
	for i in range(samples.size()-1):
		var a := samples[i]
		var b := samples[i+1]
		var next := a.direction_to(samples[mini(i+2,samples.size()-1)]).cross(Vector3.UP).normalized()
		if floori(-a.z/span)==cell:
			# A single median strip avoids four coincident Jolt edges at chunk seams.
			var lift := Vector3.UP*level
			var left_a := drape(a-right*.11)+lift
			var left_b := drape(b-next*.11)+lift
			var right_a := drape(a+right*.11)+lift
			var right_b := drape(b+next*.11)+lift
			quad(st,left_a,left_b,right_a,right_b,Color("514d49"),faces,true,.11,.11)
			for side in [-1,1]:
				var u := left_a if side<0 else right_a
				var v := left_b if side<0 else right_b
				for j in range(2,cuts.size()):
					var offset: float = cuts[j]*side
					var r := drape(a+right*offset)+Vector3.UP*level
					var t := drape(b+next*offset)+Vector3.UP*level
					var tint := Color("514d49")
					if j==2:
						tint = Color("d9a53c")
					elif j==cuts.size()-2 or (half>6 and j==5 and i%6<2):
						tint = Color("ded4af")
					if side<0:
						quad(st,r,t,u,v,tint,faces,true,cuts[j],cuts[j-1])
					else:
						quad(st,u,v,r,t,tint,faces,true,cuts[j-1],cuts[j])
					u = r
					v = t
				var x := drape(a+right*(half+2.9)*side)-Vector3.UP*.235
				var y := drape(b+next*(half+2.9)*side)-Vector3.UP*.235
				if side<0:
					shoulder(st,v,u,y,x)
				else:
					shoulder(st,u,v,x,y)
				apron(st,u,v)
		right = next
	if faces.is_empty():
		return
	var surface := StaticBody3D.new()
	surface.name = name+"Pavement"
	parent.add_child(surface)
	var strip := MeshInstance3D.new()
	strip.mesh = st.commit()
	var pavement := road_finish(half)
	if name in ["chalk","se","sw","nw"]:
		var tail: Vector3 = samples[-1]-terrain_profile.depot
		pavement.set_shader_parameter("terminus",Vector2(tail.x,tail.z))
	strip.material_override = pavement
	surface.add_child(strip)
	var collider := CollisionShape3D.new()
	var collision := ConcavePolygonShape3D.new()
	collision.backface_collision = true
	collision.set_faces(faces)
	collider.shape = collision
	surface.add_child(collider)
	if name=="i35":
		preload("res://world/verge.gd").new().section(self,parent,cell,span)


static func road_finish(width: float) -> ShaderMaterial:
	var pavement := ShaderMaterial.new()
	pavement.shader = preload("res://world/pavement.gdshader")
	pavement.set_shader_parameter("wear",preload("res://world/materials/wash.png"))
	pavement.set_shader_parameter("road_width",width)
	pavement.set_shader_parameter("aggregate",preload("res://world/materials/tarred_gravel_height.webp"))
	pavement.set_shader_parameter("normal_tex",preload("res://world/materials/tarred_gravel_normal.webp"))
	for scan in ["aerial_asphalt_01","dry_ground_rocks","rocky_trail_02"]:
		var path: String = "res://world/materials/"+scan
		pavement.set_shader_parameter(scan,load(path+"_height.webp"))
		pavement.set_shader_parameter(scan+"_n",load(path+"_normal.webp"))
	return pavement
