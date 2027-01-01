extends RoadLane

# Road Generator lane spline, streamed as continuous custom pavement ribbons.
var samples := PackedVector3Array()
var mask := ProtonScatterPathShape.new()
var half: float
var terrain_profile
var bins := {}
const BIN := 32.0
const CREST_WIDTH := .42
const VERGE_WIDTH := 1.28
const FASCIA_WIDTH := .018
const FORWARD_QUAD := [0,1,2,3,4,5]
const MIRRORED_QUAD := [0,2,1,4,3,5]
var asphalt := StandardMaterial3D.new()
var pavement: ShaderMaterial
var stations := PackedFloat32Array()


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
		stations.resize(samples.size())
		for i in samples.size():
			var point := samples[i]
			point = drape(point)
			samples[i] = point
			if i>0:
				stations[i] = stations[i-1]+samples[i-1].distance_to(point)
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


func quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, paint: Color, faces: PackedVector3Array = PackedVector3Array(), solid := false, lane := Vector4.ZERO, end_widths := Vector2.INF) -> void:
	var normal := (c-a).cross(b-a).normalized()
	if normal.y<0:
		normal = -normal
	st.set_color(paint)
	st.set_normal(normal)
	var vertices := [a,b,c,c,b,d]
	var widths := Vector2(lane.x,lane.y)
	if end_widths==Vector2.INF:
		end_widths = widths
	# Mirror winding on the left gravel and fascia. With culling disabled
	# Forward+ flips back-face normals, even if we supply an upward normal.
	# Keep the same diagonal, UVs and wheel triangles on both sides.
	for k: int in MIRRORED_QUAD if lane.y<lane.x and not solid else FORWARD_QUAD:
		var v: Vector3 = vertices[k]
		if lane!=Vector4.ZERO:
			var start := k==0 or k==2 or k==3
			var across := widths if start else end_widths
			st.set_uv(Vector2(across.x if (k<2 or k==4) else across.y,lane.z if start else lane.w))
		st.add_vertex(v)
		if solid:
			faces.append(v)


func apron(st: SurfaceTool, a: Vector3, b: Vector3) -> void:
	quad(st,a,b,a-Vector3.UP*.65,b-Vector3.UP*.65,Color("584b41"))


# The first strip is compacted gravel, the second a battered earth slope.
# Fold them into a narrow fascia over a bridge. Both are outside the Jolt
# deck. Each section depends only on its station, including at cell seams.
func shoulder(edge: Vector3, outward: Vector3) -> PackedVector3Array:
	var ground: float = terrain_profile.grade(edge.x,edge.z)
	var lift := edge.y-ground
	var bridge := smoothstep(.26,.65,lift)
	# Keep a slight outward batter on both fascia strips so their normals
	# face away from the deck even on the mirrored side of a straight bridge.
	var crest := edge+outward*lerpf(CREST_WIDTH,FASCIA_WIDTH*.48/.65,bridge)
	var toe := edge+outward*lerpf(VERGE_WIDTH,FASCIA_WIDTH,bridge)
	var floor_y: float = terrain_profile.verge_floor(toe.x,toe.z)
	# The straight toe between two stations can bridge a low lattice
	# corner by up to .20 m on the surveyed routes. Bury one deck depth.
	# Fold the shoulder in before releasing the toe from the bank. The
	# concrete return stays buried through the last sloping interval, then
	# tapers to the free span's 65 cm fascia above the river.
	toe.y = lerpf(floor_y-.22,edge.y-.65,smoothstep(.65,1.,lift))
	# Follow crossfall without building a sharp ridge above either end.
	var rise := minf(.21,lift)
	var crown := lerpf(edge.y,floor_y,CREST_WIDTH/VERGE_WIDTH)+rise*.14
	crest.y = lerpf(clampf(crown,minf(edge.y,floor_y),maxf(edge.y,floor_y)),edge.y-.48,bridge)
	return PackedVector3Array([crest,toe])


func shoulder_uv(edge: Vector3, section: PackedVector3Array, side: int) -> Vector2:
	var a := section[0]-edge
	var b := section[1]-edge
	return side*(Vector2.ONE*half+Vector2(Vector2(a.x,a.z).length(),Vector2(b.x,b.z).length()))


func road_finish() -> ShaderMaterial:
	if not pavement:
		pavement = ShaderMaterial.new()
		pavement.shader = preload("res://world/pavement.gdshader")
		pavement.set_shader_parameter("road_radius",half)
		pavement.set_shader_parameter("graded_verge",true)
		pavement.set_shader_parameter("wear",preload("res://world/materials/wash.png"))
		pavement.set_shader_parameter("normal_tex",preload("res://rendering/materials/soil_normal.png"))
		pavement.set_shader_parameter("flint",preload("res://rendering/materials/concrete_color.png"))
		pavement.set_shader_parameter("chippings",preload("res://rendering/materials/concrete_normal.png"))
		pavement.set_shader_parameter("earth",preload("res://rendering/materials/soil_color.png"))
		preload("res://world/south/roads.gd").bind_deck(pavement,name,half)
	return pavement


func section(parent: Node3D, cell: int, span: float) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var faces := PackedVector3Array()
	var right := samples[0].direction_to(samples[1]).cross(Vector3.UP).normalized()
	var level := .032 if half>6 else .024
	# Paint shares the pavement vertices and therefore the wheel collision surface.
	var cuts := [0.0,.11,.25,2.0,3.61,3.79,5.5,7.11,7.29,8.0] if half>6 else [0.0,.11,.25,2.0,4.11,4.29,5.0]
	var last := -1
	var verges := {}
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
			var s := stations[i]
			var end := stations[i+1]
			quad(st,left_a,left_b,right_a,right_b,Color("514d49"),faces,true,Vector4(-.11,.11,s,end))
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
					var inner: float = cuts[j-1]*side
					if side<0:
						quad(st,r,t,u,v,tint,faces,true,Vector4(offset,inner,s,end))
					else:
						quad(st,u,v,r,t,tint,faces,true,Vector4(inner,offset,s,end))
					u = r
					v = t
				var lip := half*float(side)
				var from: PackedVector3Array = verges[side] if last==i else shoulder(u,right*side)
				var to := shoulder(v,next*side)
				verges[side] = to
				var start_uv := shoulder_uv(u,from,side)
				var end_uv := shoulder_uv(v,to,side)
				quad(st,u,v,from[0],to[0],Color("584b41"),faces,false,
					Vector4(lip,start_uv.x,s,end),Vector2(lip,end_uv.x))
				quad(st,from[0],to[0],from[1],to[1],Color("584b41"),faces,false,
					Vector4(start_uv.x,start_uv.y,s,end),end_uv)
			last = i+1
		right = next
	if faces.is_empty():
		return
	var surface := StaticBody3D.new()
	surface.name = name+"Pavement"
	parent.add_child(surface)
	var strip := MeshInstance3D.new()
	strip.mesh = st.commit()
	strip.material_override = road_finish()
	surface.add_child(strip)
	var collider := CollisionShape3D.new()
	var collision := ConcavePolygonShape3D.new()
	collision.backface_collision = true
	collision.set_faces(faces)
	collider.shape = collision
	surface.add_child(collider)
