extends Node3D

# Road-independent, two-dimensional streaming. Each patch owns its own seed,
# instance buffers and collision hulls, including off-road flanks of the map.
const Wayside = preload("res://world/cities/wayside.gd")
const Stone = preload("res://world/sediment.gd")
const Plants = preload("res://world/dry_scrub.gd")
const Batch = preload("res://world/static_batch.gd")
const SIZE := 192.
const AREAS = preload("res://world/cities/plan.gd").AREAS
var world
var last := Vector2i(999,999)
var tiles := {}
var queue: Array[Vector2i] = []
var rng := RandomNumberGenerator.new()
var patch := FastNoiseLite.new()
var plants := Plants.new()
var shingle := preload("res://world/shingle.gd").new()
var groups := {}
var faces := PackedVector3Array()
var cache := {}
var origin: Vector3
var ochre := false
var burnt := false
var dead := false


func setup(owner_world) -> void:
	world = owner_world
	patch.seed = 19411
	patch.frequency = .029
	patch.fractal_octaves = 3
	top_level = true
	global_transform = Transform3D.IDENTITY


func request(at: Vector3) -> void:
	shingle.request(self,at)
	var center := Vector2i(floori(at.x/SIZE),floori(at.z/SIZE))
	if center==last:
		return
	last = center
	queue.clear()
	for key: Vector2i in tiles.keys():
		if (key-center).length_squared()>19:
			tiles[key].queue_free()
			tiles.erase(key)
	for i in range(-4,5):
		for j in range(-4,5):
			var key := center+Vector2i(i,j)
			if not tiles.has(key) and i*i+j*j<=17:
				queue.append(key)
	queue.sort_custom(func(a,b): return (a-center).length_squared()>(b-center).length_squared())
	# Ensure collision is present immediately on teleport.
	while queue and (queue.back()-last).length_squared()<=2:
		build(queue.pop_back())


func _process(_dt: float) -> void:
	if queue and not is_queued_for_deletion():
		build(queue.pop_back())


func clear_ground(at: Vector3, radius: float, solid: bool) -> bool:
	if preload("res://world/relief.gd").on_circuit(at,radius):
		return false
	if preload("res://world/rangers/range.gd").reserve(Vector2(at.x,at.z),radius):
		return false
	if maxf(absf(at.x),absf(at.z))<120.+radius:
		return false
	if at.z < -7300.+radius or at.z>8316.-radius:
		return false
	var local: Vector3 = at-world.position
	for river: Vector3 in world.relief.crossings:
		if absf(local.x-river.x)<380.+radius and absf(local.z-world.relief.channel(local.x,river))<20.+radius:
			return false
	for road in world.roads:
		if road.nearby(local,radius):
			return false
	if solid:
		if Wayside.reserve(at,radius):
			return false
		for id in AREAS:
			if AREAS[id].has_point(Vector2(at.x,at.z)):
				return false
		return not world.scenery.reserved(local,radius)
	# Leave the occupied courtyards clear but let dry grass, rock chips and
	# low scrub move back into the vacant lots between city blocks.
	for pad: Vector4 in world.relief.PADS:
		if absf(at.x-pad.x)<pad.z and absf(at.z-pad.y)<pad.w:
			return false
	return true


func grade(at: Vector3) -> float:
	return world.relief.grade(at.x-world.position.x,at.z-world.position.z,cache)


func add(id: int, at: Vector3, dims: Vector3, color: Color, rotation: float, solid := false) -> void:
	if preload("res://world/population/wheel_roads.gd").swept(at):
		return
	if not groups.has(id):
		var batch := Batch.new()
		batch.template = plants.mesh(id-20) if id>=20 else Stone.build(id%7,id>=7)
		groups[id] = batch
	var pose := Transform3D(Basis(Vector3.UP,rotation).scaled_local(dims),at-origin)
	groups[id].add(pose,color)
	if solid:
		var stone: Mesh = groups[id].template
		faces.append_array(pose*stone.get_faces())


func ridge(at: Vector3) -> void:
	at.y = grade(at)
	var dx := grade(at+Vector3.RIGHT*6)-grade(at-Vector3.RIGHT*6)
	var dz := grade(at+Vector3.BACK*6)-grade(at-Vector3.BACK*6)
	var steep := Vector2(dx,dz).length()
	var distance := 5. if steep<3.8 else 12.
	if steep<2.8 and rng.randf()>.16:
		return
	var axis := Vector3(dz,0,-dx).normalized()
	var r := rng.randf_range(distance*.38,distance)
	var height := clampf(.47*steep+rng.randf_range(.46,2.1),1.,18.)
	var yaw := atan2(-axis.z,axis.x)
	for i in range(-2,3):
		var p := at+axis*r*i*.98+Vector3.RIGHT*rng.randf_range(-.27,.27)*r
		var w := r*(1.1-absf(i)*.23)*rng.randf_range(.69,1.22)
		if not clear_ground(p,w*1.47,true):
			continue
		p.y = grade(p)
		var fall := -Vector3(dx,0,dz).normalized()
		var thickness := w*rng.randf_range(.56,.96)
		var size := Vector3(w,height*(1.18-.29*absf(i))*rng.randf_range(.75,1.3),thickness)
		if steep>5.:
			# Follow the exposed seam down to the next bench. Fractures
			# extend with the slope rather than hanging halfway up a wall.
			var toe := p
			for step in 6:
				var lower := toe+fall*4.5
				lower.y = grade(lower)
				if toe.y-lower.y<.64 or not clear_ground(lower,w*1.65,true):
					break
				toe = lower
			var top := p.y+size.y*.53
			p = p.lerp(toe,.62)
			p.y = minf(toe.y,grade(p))-.24
			size.y = clampf(top-p.y,size.y,size.y+17.)
			size.z = maxf(size.z,minf(.86*w,thickness+1.8))
			if p.y+size.y < grade(p)+.3:
				continue
		var foot := p+fall*thickness*1.25
		var low := minf(grade(foot),minf(grade(p-axis*w),grade(p+axis*w)))
		var bury := maxf(0.,p.y-low-size.y*1.56)*.5
		p.y -= bury
		size.y += bury
		var tint := Color(rng.randf_range(.74,1.),rng.randf_range(.06,.49) if ochre else rng.randf_range(.48,.97),1)
		add(rng.randi_range(0,6),p,size,tint,yaw+rng.randf_range(-.24,.24),true)


func scatter(p: Vector3) -> void:
	var value := patch.get_noise_2d(p.x,p.z)
	if value<-.35 or not clear_ground(p,.48,false):
		return
	var rock := value<-.03 or dead
	var extent := rng.randf_range(.45,1.55)
	var count := rng.randi_range(4,11)
	for j in count:
		var q := p+Vector3(rng.randfn(0.,3.4),0,rng.randfn(0.,2.8))
		if not clear_ground(q,.48,false):
			continue
		q.y = grade(q)
		var a := rng.randf()*TAU
		if rock or j<2:
			var w := rng.randf_range(.12,.71)*extent
			add(rng.randi_range(7,9),q,Vector3(w,w*rng.randf_range(.28,.88),w*.79),Color(.71,.48,1.),a)
		else:
			var kind := 25 if j<4 else 21
			if rng.randf()<.13 and not burnt:
				kind = 20
			var size := extent*rng.randf_range(.38,1.08)
			var k := rng.randf_range(.57,1.)
			add(kind,q,Vector3.ONE*size,Color(k,k*(.88 if burnt else 1.),k),a)
	if not dead and value>.08 and rng.randf()<(.55 if burnt else .16) and clear_ground(p,3.,true):
		p.y = grade(p)
		var tree := rng.randf_range(2.4,6.8)
		add(rng.randi_range(22,24),p,Vector3.ONE*tree,Color(.69,.71,.73),rng.randf()*TAU)


func pick() -> Vector3:
	return origin+Vector3(rng.randf()*SIZE,0,rng.randf()*SIZE)


func build(key: Vector2i) -> void:
	var node := Node3D.new()
	node.name = "Backcountry_%d_%d"%[key.x,key.y]
	tiles[key] = node
	origin = Vector3(key.x*SIZE,0,key.y*SIZE)
	add_child(node)
	node.position = origin
	ochre = origin.x< -1240. and origin.z< -2850.
	burnt = origin.x>650 and origin.z>4500
	dead = origin.z< -5200 and not ochre
	rng.seed = (key.x*12119+key.y*21683)^23336
	groups.clear()
	faces.clear()
	cache.clear()
	for i in 17:
		ridge(pick())
	for i in 126:
		scatter(pick())
	Wayside.build(node,self)
	for id: int in groups:
		var mat := Plants.material() if id>=20 else Stone.material()
		var limit := 590. if id<7 else (330. if id in [22,23,24] else 196.)
		groups[id].publish(node,"Upland%d"%id,mat,limit)
	if not faces.is_empty():
		var hull := ConcavePolygonShape3D.new()
		hull.backface_collision = true
		hull.set_faces(faces)
		var body := StaticBody3D.new()
		var hit := CollisionShape3D.new()
		hit.shape = hull
		body.add_child(hit)
		node.add_child(body)
