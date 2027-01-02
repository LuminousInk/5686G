extends RefCounted

# Each streamed section owns a single static mesh and a matching collision shell.
# Ring profiles are pairs of relative height and radius across a limestone bench.
const BLUFF := [[-.5,1.04],[.39,.96],[.49,.89],[.53,.94],[.8,.91],[.94,.78],[1.0,.63]]
const BLOCK := [[-.45,1.0],[.4,.94],[.85,.78],[1.0,.56]]
const LAYERS := ["888070","aca492","716c60","c2bba9","d2c9ae","bdb79d"]
var rng := RandomNumberGenerator.new()
var mesh := SurfaceTool.new()
var faces := PackedVector3Array()
var rubble := preload("res://world/static_batch.gd").new()
var chips := PackedVector3Array()
var landscape
const Regional = preload("res://world/regional_relief.gd")


# Keep the historic bluff bearings and random stream outside the surveyed
# windows. Only the four nearby lattice nodes can influence a bearing.
func bearing_grade(profile, x: float, z: float) -> float:
	var step: int = profile.STEP
	var base := Vector2i(floori(x/step),floori(z/step))*step
	var lattice := {}
	for corner in [Vector2i.ZERO,Vector2i.RIGHT,Vector2i.DOWN,Vector2i.ONE]:
		var node: Vector2i = base+corner*step
		if profile.regional.has(node):
			lattice[node] = profile.ground(node.x,node.y)-profile.regional[node]
	return profile.grade(x,z,lattice)


func build(site, parent: Node3D, cell: int, span: float) -> void:
	landscape = site
	rng.seed = 183600+cell
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Thin resistant beds break through the hillsides. Prairie has fewer exposures.
	for i in (7 if cell<14 else 2):
		var north := (cell+rng.randf_range(.08,.92))*span
		var origin: Vector3 = site.roads[0].at_north(north)
		var side := -1 if rng.randf()<.72 else 1
		origin.x += rng.randf_range(55,345)*side
		var profile = site.zone.relief
		var dx: float = bearing_grade(profile,origin.x+8,origin.z)-bearing_grade(profile,origin.x-8,origin.z)
		var dz: float = bearing_grade(profile,origin.x,origin.z+8)-bearing_grade(profile,origin.x,origin.z-8)
		if absf(dx)+absf(dz)<1.2:
			continue
		var axis := Vector3(-dz,0,dx).normalized()
		var width := rng.randf_range(10,23)
		for j in range(-3,4):
			var p := origin+axis*width*j*.9
			var taper := 1.0-.16*absi(j)
			stone(p,width*taper,rng.randf_range(1.4,4.3)*taper,true)
	# Exposed creek shelves stop short of the bridge piers.
	for river in site.zone.relief.crossings:
		if floori(-river.z/span)!=cell:
			continue
		for j in 145:
			var x: float = river.x+rng.randf_range(-315,315)
			var z: float = site.zone.relief.channel(x,river)+rng.randf_range(-32,32)
			var size := rng.randf_range(.24,1.54)
			for pebble in 5:
				stone(Vector3(x,0,z),size,size*.34,false)
				x += rng.randf_range(-2.3,2.3)
				z += rng.randf_range(-2.3,2.3)
				size *= .7
		for j in 38:
			var x: float = river.x+rng.randf_range(-300,300)
			var z: float = site.zone.relief.channel(x,river)+(1 if j%2 else -1)*rng.randf_range(32,45)
			stone(Vector3(x,0,z),rng.randf_range(4,12),rng.randf_range(.4,1.6),true)
	# Smaller talus clusters frame the highway, bypass and both rail branches.
	for road in site.roads:
		var candidates: Array[Vector3] = []
		for p in road.samples:
			if floori(-p.z/span)==cell:
				candidates.append(p)
		if candidates.is_empty():
			continue
		for j in (19 if road==site.roads[0] else 7):
			var p := candidates[rng.randi_range(0,candidates.size()-1)]
			p.x += (1 if j%2 else -1)*rng.randf_range(16,85)
			var r := rng.randf_range(1.0,4.2)
			for k in 5:
				stone(p,r,r*rng.randf_range(.25,.59),false)
				p += Vector3(rng.randf_range(-r,r),0,rng.randf_range(-r,r))*1.7
				r *= .59
	preload("res://world/regional_scrub.gd").talus(self,cell,span)
	if faces.is_empty():
		return
	var body := StaticBody3D.new()
	body.name = "Escarpments"
	parent.add_child(body)
	var crags := MeshInstance3D.new()
	crags.mesh = mesh.commit()
	var rock := StandardMaterial3D.new()
	rock.albedo_texture = preload("res://world/materials/rock023_alb_ht.webp")
	rock.normal_enabled = true
	rock.normal_texture = preload("res://world/materials/rock023_nrm_rgh.webp")
	rock.uv1_triplanar = true
	rock.uv1_scale = Vector3.ONE*.12
	rock.albedo_color = Color(1.7,1.42,1.11)
	rock.vertex_color_use_as_albedo = true
	rock.roughness = .96
	rock.cull_mode = BaseMaterial3D.CULL_DISABLED
	crags.material_override = rock
	body.add_child(crags)
	rubble.publish(body,"Scree",rock)
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(faces)
	var hit := CollisionShape3D.new()
	hit.shape = shape
	body.add_child(hit)


func stone(p: Vector3, radius: float, rise: float, cliff: bool) -> void:
	var relief = landscape.zone.relief
	var local: Vector3 = p-relief.depot
	var extent := radius*1.65
	if landscape.reserved(p,extent):
		return
	if maxf(absf(local.x),absf(local.z))<extent+122 or absf(p.x)+extent>2500:
		return
	for river in relief.crossings:
		if radius>2 and absf(p.x-river.x)<440+extent and absf(p.z-relief.channel(p.x,river))<29:
			return
	p.y = 0
	for lane in landscape.roads:
		if lane.nearby(p,extent+4) and p.distance_to(lane.curve.get_closest_point(p))<extent+lane.half+4:
			return
	p.y = relief.grade(p.x,p.z)
	# Full-height older benches form stacked discs when the ground rises
	# beneath them. Break those outcrops into small, low limestone blocks
	# without rerolling any downstream rock or detaching its collision.
	if cliff:
		for row in Regional.WINDOWS:
			if not relief.regional.has(Vector2i(row[0])):
				continue
			var edge: Vector2 = row[1]-(Vector2(p.x,p.z)-row[0]).abs()
			var blend := smoothstep(0.,32.,minf(edge.x,edge.y))
			if blend>0.:
				radius = lerpf(radius,minf(1.8,radius*.14),blend)
				rise = lerpf(rise,minf(.8,rise*.22),blend)
				break
	# Reuse a small chip with matching transformed faces for Jolt.
	if not cliff and radius<.65:
		if not rubble.template:
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			var ring := [Vector3(-.85,0,.55),Vector3(.4,0,.9),Vector3(.86,0,-.56),Vector3(-.32,0,-.94)]
			for i in 4:
				for tip in [Vector3(.17,1,.04),Vector3(0,-1,0)]:
					for vertex in [ring[i],ring[(i+1)%4],tip]:
						st.set_color(Color.WHITE)
						st.add_vertex(vertex)
						chips.append(vertex)
			st.generate_normals()
			rubble.template = st.commit()
		var basis := Basis(Vector3.UP,rng.randf_range(0,TAU)).scaled(Vector3(radius,rise,radius))
		var pose := Transform3D(basis,p)
		rubble.add(pose,Color(LAYERS[rng.randi_range(0,5)]))
		faces.append_array(pose*chips)
		return
	var profile := BLUFF if cliff else BLOCK
	var count := 11 if cliff else 6
	var rotation := rng.randf_range(0,TAU)
	var tilt := Vector3(rng.randf_range(-.032,.032),0,rng.randf_range(-.032,.032))
	var shade := rng.randf_range(.72,1.08)
	var spokes := PackedVector3Array()
	for i in count:
		var angle := rotation+(i+rng.randf_range(-.19,.19))*TAU/count
		spokes.append(Vector3(cos(angle),0,sin(angle))*radius*rng.randf_range(.75,1.16))
	var previous := PackedVector3Array()
	var tint := Color("c1baa7")
	for level in profile.size():
		var ring := PackedVector3Array()
		var ratio: float = profile[level][0]
		for spoke in spokes:
			var v: Vector3 = p+spoke*profile[level][1]*rng.randf_range(.95,1.05)
			v.y += rise*ratio+tilt.dot(spoke)
			if level==0:
				v.y -= radius*.65
			ring.append(v)
		if level>0:
			tint = Color(LAYERS[level-1] if cliff else LAYERS[level*2-1])*shade
			tint.a = 1
			for i in count:
				var j := (i+1)%count
				face(previous[i],previous[j],ring[i],tint)
				face(ring[i],previous[j],ring[j],tint)
		previous = ring
	for i in count:
		face(previous[i],previous[(i+1)%count],p+Vector3.UP*rise,tint)


func face(a: Vector3, b: Vector3, c: Vector3, tint: Color) -> void:
	var normal := (c-a).cross(b-a).normalized()
	mesh.set_normal(normal)
	mesh.set_color(tint)
	for vertex in [a,b,c]:
		mesh.add_vertex(vertex)
		faces.append(vertex)
