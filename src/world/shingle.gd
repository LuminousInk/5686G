extends RefCounted

# Low deposits sit on the same triangular 8 m terrain surface as the road.
# Keep small, independently seeded patches around the viewer, including on
# foot between the road spline and the backcountry's larger rock clusters.
const Batch = preload("res://world/static_batch.gd")
const Plants = preload("res://world/dry_scrub.gd")
const District = preload("res://world/cities/plan.gd")
const WIDTH := 40
const TONES := [Color(.185,.134,.096),Color(.111,.076,.053),Color(.22,.175,.13),
	Color(.086,.062,.055),Color(.23,.116,.069),Color(.18,.164,.146)]
var rng := RandomNumberGenerator.new()
var focus := Vector2i(9999,9999)
var patches := {}
var bank := {}
var shapes := {}
var rock: ShaderMaterial


func request(owner,at: Vector3) -> void:
	var next := Vector2i(floori(at.x/WIDTH),floori(at.z/WIDTH))
	if next==focus:
		return
	focus = next
	for key: Vector2i in patches.keys():
		if (key-next).length_squared()>8:
			patches[key].queue_free()
			patches.erase(key)
	if maxf(absf(at.x),absf(at.z))<135.:
		return
	for z in range(-2,3):
		for x in range(-2,3):
			var key := next+Vector2i(x,z)
			if x*x+z*z>5 or patches.has(key):
				continue
			sow(owner,key)


func material() -> ShaderMaterial:
	if not rock:
		rock = ShaderMaterial.new()
		rock.shader = preload("res://world/shingle.gdshader")
		rock.set_shader_parameter("grain",preload("res://world/materials/rock_face_03_height.webp"))
	return rock


func face(out: SurfaceTool,a: Vector3,b: Vector3,c: Vector3) -> void:
	var normal := (c-a).cross(b-a).normalized()
	out.set_normal(normal)
	for point: Vector3 in [a,b,c]:
		out.set_color(Color.WHITE*(.65+clampf(point.y,0.,1.)*.35))
		out.add_vertex(point)


func flake(id: int) -> Mesh:
	if shapes.has(id):
		return shapes[id]
	var rand := RandomNumberGenerator.new()
	rand.seed = id*17643+511
	var count := 5+id%3
	var bottom := PackedVector3Array()
	var top := PackedVector3Array()
	var tip := Vector3(.23,.91,-.16)
	var tilt := Vector3(.27,.14,-.23)
	var out := SurfaceTool.new()
	out.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in count:
		var angle := TAU*(i+rand.randf_range(-.14,.14))/count
		var edge := Vector3(cos(angle),0,sin(angle))*rand.randf_range(.74,1.04)
		bottom.append(edge-Vector3.UP*.61)
		var lip := edge*rand.randf_range(.52,.92)+Vector3.UP*rand.randf_range(.29,.67)
		top.append(lip+Vector3.UP*tilt.dot(lip))
	for i in count:
		var j := (i+1)%count
		face(out,bottom[i],bottom[j],top[i])
		face(out,top[i],bottom[j],top[j])
		face(out,top[i],top[j],tip)
	var result := out.commit()
	shapes[id] = result
	return result


func add(owner,id: int,location: Vector3,scale_by: Vector3,tint: Color) -> void:
	if not bank.has(id):
		var batch := Batch.new()
		batch.template = flake(id) if id<5 else owner.plants.mesh(id)
		bank[id] = batch
	var pose := Basis(Vector3.UP,rng.randf()*TAU).scaled_local(scale_by)
	bank[id].add(Transform3D(pose,location),tint)


func sow(owner,key: Vector2i) -> void:
	var node := Node3D.new()
	node.name = "Shingle_%d_%d"%[key.x,key.y]
	owner.add_child(node)
	patches[key] = node
	var origin := Vector3(key.x*WIDTH,0,key.y*WIDTH)
	node.position = origin
	rng.seed = (key.x*116117+key.y*73517)^39051
	var city := false
	for area: Rect2 in District.AREAS.values():
		if area.has_point(Vector2(origin.x+20.,origin.z+20.)):
			city = true
			break
	bank.clear()
	var lattice := {}
	var world = owner.world
	for i in 82:
		var p := origin+Vector3(rng.randf()*WIDTH,0,rng.randf()*WIDTH)
		if maxf(absf(p.x),absf(p.z))<161. or preload("res://world/relief.gd").on_circuit(p,2.4):
			continue
		var soil: float = owner.patch.get_noise_2d(p.x*1.43,p.z*1.43)
		var often := clampf(.74+soil,.17,.98)
		if rng.randf()>often:
			continue
		var local: Vector3 = p-world.position
		var close := false
		var road := false
		for lane in world.roads:
			if lane.nearby(local,4.1):
				close = true
				if lane.nearby(local,-1.45):
					road = true
					break
		if road:
			continue
		var wash := false
		for crossing: Vector3 in world.relief.crossings:
			if absf(local.x-crossing.x)<389. and absf(local.z-world.relief.channel(local.x,crossing))<63.:
				wash = true
		var tint: Color = TONES[rng.randi_range(0,3)]
		if city:
			tint = TONES[4] if rng.randf()<.29 else TONES[5]
		elif p.x< -1650. and p.z< -2900. and rng.randf()<.46:
			tint = TONES[4]
		var wind := Vector3.RIGHT.rotated(Vector3.UP,soil*2.+.74)
		var count := rng.randi_range(6,14) if close or wash else rng.randi_range(3,10)
		var radius := rng.randf_range(.43,1.4)
		for j in count:
			var q := local+wind*rng.randfn(.0,1.12)*radius+Vector3.BACK*rng.randfn(.0,.54)*radius
			if close:
				var in_lane := false
				for lane in world.roads:
					if lane.nearby(q,-1.84):
						in_lane = true
						break
				if in_lane:
					continue
			q.y = world.relief.grade(q.x,q.z,lattice)
			var a: Vector3 = q+world.position-origin
			if j==0 and not wash and rng.randf()<(.12 if city else .5):
				var leaf := 7 if rng.randf()<.26 else 8
				if not close and absf(soil)>.21 and rng.randf()<.19:
					leaf = 9
				var size := rng.randf_range(.14,.52)
				if not preload("res://world/population/wheel_roads.gd").swept(a+origin):
					add(owner,leaf,a,Vector3.ONE*size,Color(.73,.66,.54))
			else:
				var w := .027+pow(rng.randf(),3.17)*(.188 if wash else .127)
				var h := w*rng.randf_range(.31,.84)
				var stone := tint.lerp(TONES[rng.randi_range(0,5)],rng.randf_range(.0,.38))
				var dims := Vector3(w,h,w*rng.randf_range(.44,.87))
				add(owner,j%5,a,dims,stone)
	for id: int in bank:
		bank[id].publish(node,"Flakes%d"%id,material() if id<5 else Plants.material(),78. if id<5 else 96.)
