extends RefCounted

# Wind-shaped live oaks, juniper thickets and dry prairie bunchgrass.
const Verge = preload("res://world/north/verge.gd")
const Batch = preload("res://world/static_batch.gd")
const PATCH := 80.0
const REACH := 105.0
const CLUMP_RADIUS := 4.25 # Covers the original +/-3 m jitter in both axes.
# The road and rail masks extend five metres past the deck. Allow for
# half a tuft (.33 m) plus the maximum gust in scrub.gdshader.
const CLEARANCE := 5.5
const OAK := ["68552e","5d5236","80683c","71623a","594630"]
const CEDAR := ["493a2e","63512d","504027","594735"]
const BARK := Color("594a38")
var rng := RandomNumberGenerator.new()
var mesh := SurfaceTool.new()
var trunks := PackedVector3Array()
static var coverage: ImageTexture
var rushes := Batch.new()
var patches: Dictionary[Vector2i,Batch] = {}
var blade: Mesh
var landscape
var relief
var planted := false


func build(site, parent: Node3D, cell: int, span: float) -> void:
	landscape = site
	relief = site.zone.relief
	rng.seed = 22370+cell
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Keep each rural stand independently culled. Some are kilometres
	# apart in the same section. Never seed or extend the roadside batch.
	for row in relief.pastures:
		if floori(-row[0].y/span)!=cell:
			continue
		var woods = new()
		woods.landscape = site
		woods.relief = relief
		woods.mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
		var group := Node3D.new()
		group.name = "Pasture_%d_%d" % [row[0].x,row[0].y]
		parent.add_child(group)
		preload("res://world/regional_scrub.gd").scatter(woods,group,row)
		woods.publish(group)
	if cell>=26:
		return
	var prairie := smoothstep(12,21,cell)
	# Broad, irregular stands alternate with clearings. Favor the western hills.
	for i in int(lerpf(28,12,prairie)):
		var at: Vector3 = site.roads[0].at_north((cell+rng.randf())*span)
		var side := -1 if rng.randf()<.62 else 1
		at.x += side*rng.randf_range(36,440 if i>9 else 136)
		var direction := Vector3.FORWARD.rotated(Vector3.UP,rng.randf_range(-1.4,1.4))
		for j in 22:
			var p := at+direction*rng.randfn(0,47)+direction.cross(Vector3.UP)*rng.randfn(0,19)
			plant(p,rng.randf_range(2.4,6.4),rng.randf()<.13)
	# Trees follow both banks, including where the road bends away from the creek.
	for river in relief.crossings:
		if floori(-river.z/span)!=cell:
			continue
		for j in 150:
			var x: float = river.x+rng.randf_range(-370,370)
			var z: float = relief.channel(x,river)+(1 if j%2 else -1)*rng.randf_range(42,73)
			plant(Vector3(x,0,z),rng.randf_range(2,5),rng.randf()<.08)
		reeds(river)
	var detail := RandomNumberGenerator.new()
	detail.seed = 44103+cell
	for i in 400:
		var p: Vector3 = site.roads[0].at_north((cell+rng.randf())*span)
		var offset := rng.randf_range(12,115)
		p.x += (1 if i%2 else -1)*offset
		if not clear_site(p,1):
			continue
		if i%5==0:
			plant(p,rng.randf_range(.9,2.8),false)
		else:
			bunchgrass(p,offset,detail)
	publish(parent)


func publish(parent: Node3D) -> void:
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://world/scrub.gdshader")
	if not coverage:
		coverage = preload("res://world/brush_mask.gd").new().generate()
	mat.set_shader_parameter("foliage",coverage)
	if planted:
		var wood := MeshInstance3D.new()
		wood.name = "OakSavanna"
		wood.mesh = mesh.commit()
		wood.material_override = mat
		parent.add_child(wood)
	rushes.publish(parent,"Reeds",mat)
	var straw := mat.duplicate() as ShaderMaterial
	straw.set_shader_parameter("blade_reach",REACH)
	for key in patches:
		var view := patches[key].publish(parent,"Prairie_%d_%d" % [key.x,key.y],straw)
		# Godot tests range at the batch centre. Even the nearest corner
		# must finish thinning before the whole patch can be culled.
		view.visibility_range_end = REACH+PATCH
		view.visibility_range_end_margin = 6.
		view.extra_cull_margin = .15
		view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if not trunks.is_empty():
		var body := StaticBody3D.new()
		var hit := CollisionShape3D.new()
		var shell := ConcavePolygonShape3D.new()
		shell.backface_collision = true
		shell.set_faces(trunks)
		hit.shape = shell
		body.add_child(hit)
		parent.add_child(body)


func bunchgrass(at: Vector3, offset: float, detail: RandomNumberGenerator) -> void:
	# The first six roots and all following trees share the original seed.
	# Draw every original height, including for tufts rejected at the verge.
	var straw := Color("98824f").lerp(Color("c9b476"),detail.randf())
	var extra := detail.randi_range(3,10) if offset<35 else 0
	# Use the full site check near fixed town, river and reservation bounds.
	# Elsewhere, query the road bins once for the whole clump first.
	var local: Vector3 = at-relief.depot
	var edge: bool = maxf(absf(local.x),absf(local.z))<235 or (relief.antone and local.z>6695)
	edge = edge or absf(at.x)>2486 or landscape.reserved(at,CLEARANCE+CLUMP_RADIUS)
	for river in relief.crossings:
		if absf(at.z-river.z)<100:
			edge = true
	var lanes := []
	if not edge:
		for road in landscape.roads:
			if road.nearby(at,CLEARANCE+CLUMP_RADIUS):
				lanes.append(road)
	for i in 6+extra:
		var dice := rng if i<6 else detail
		var spread := 3.0 if i<6 else 1.6
		var foot := at+Vector3(dice.randf_range(-spread,spread),0,dice.randf_range(-spread,spread))
		var height := dice.randf_range(.28,.86) if i<6 else dice.randf_range(.24,.56)
		if (edge and not clear_site(foot,CLEARANCE)) or (lanes and on_verge(foot,lanes)) or Verge.keep_clear(foot,.5):
			continue
		var key := Vector2i(floori(foot.x/PATCH),floori(foot.z/PATCH))
		if not patches.has(key):
			patches[key] = Batch.new()
			patches[key].template = blade
		var batch := patches[key]
		var tint := straw*detail.randf_range(.92,1.06)
		tint.a = 1.
		var angle := detail.randf()*PI
		var spread_scale := lerpf(.65,1.,smoothstep(.24,.72,height))
		var lean := lerpf(.12,.27,angle/PI)
		for side in [-1,1]:
			var width := Vector3(.27,0,.19*side).rotated(Vector3.UP,angle)*spread_scale
			var a := foot-width
			var b := foot+width
			var left := ground_range(a)
			var right := ground_range(b)
			a.y = left.x-.06
			b.y = right.x-.06
			var at_tip: float = .5+lean*side
			var tip := a.lerp(b,at_tip)
			tip.y = maxf(tip.y+height,lerpf(left.y,right.y,at_tip)+.18)
			batch.blade(a,b,tip,tint)
		blade = batch.template


func ground_range(p: Vector3) -> Vector2:
	# Terrain and Jolt can split a saddle along opposite diagonals. Keep
	# roots under the lower surface and the shortest tips above the higher.
	var step: int = relief.STEP
	var x := floori(p.x/step)*step
	var z := floori(p.z/step)*step
	var u := (p.x-x)/step
	var v := (p.z-z)/step
	var nodes: Dictionary = relief.route_nodes
	var nw: float = relief.node_height(x,z,nodes)
	var ne: float = relief.node_height(x+step,z,nodes)
	var sw: float = relief.node_height(x,z+step,nodes)
	var se: float = relief.node_height(x+step,z+step,nodes)
	var plane := nw+(ne-nw)*u+(sw-nw)*v
	var saddle := nw+se-ne-sw
	var first := plane+saddle*maxf(0.,u+v-1.)
	var second := plane+saddle*minf(u,v)
	return Vector2(minf(first,second),maxf(first,second))


func on_verge(foot: Vector3, lanes: Array) -> bool:
	# The entire five-metre road mask fits inside this clearance, so a
	# single projection suffices. Lane splines are in the horizontal plane.
	foot.y = 0.
	for road in lanes:
		if road.nearby(foot,CLEARANCE) and foot.distance_to(road.curve.get_closest_point(foot))<road.half+CLEARANCE:
			return true
	return false


func reeds(river: Vector3) -> void:
	# Irregular tawny swathes follow the waterline and leave breaks of bare gravel.
	for side in [-1,1]:
		for i in 245:
			var x := river.x+rng.randf_range(-310,310)
			var bank := rng.randf_range(22,53)
			for pool in relief.pools(river):
				if absf(x-river.x-pool.x)<pool.y:
					bank = rng.randf_range(14,35)
			var h := rng.randf_range(.85,1.8)
			var tint := Color("dda947") if bank<37 else Color("914f25")
			for j in 16:
				var u := x+rng.randf_range(-8,8)
				var z: float = relief.channel(u,river)+side*(bank+rng.randf_range(-4,4))
				var p := Vector3(u,relief.grade(u,z)-.14,z)
				if p.y<river.y-4.45 or landscape.excluded(p):
					continue
				for k in 5:
					var w := Vector3.RIGHT.rotated(Vector3.UP,rng.randf()*TAU)*.53
					var tip := p+w*1.65+Vector3.UP*h*rng.randf_range(.45,1.28)
					rushes.blade(p-w,p+w,tip,tint.lightened(rng.randf_range(0,.09)))


func clear_site(p: Vector3, radius: float) -> bool:
	var local: Vector3 = p-relief.depot
	if maxf(absf(local.x),absf(local.z))<122+radius or absf(p.x)>2490:
		return false
	for river in relief.crossings:
		if absf(p.x-river.x)<440 and absf(p.z-relief.channel(p.x,river))<39:
			return false
	if landscape.excluded(p,radius):
		landscape.rejected += 1
		return false
	return true


func plant(p: Vector3, height: float, oak: bool) -> void:
	if not clear_site(p,height*.95):
		return
	planted = true
	landscape.planted += 1
	p.y = relief.grade(p.x,p.z)
	if not oak:
		var clipped := Verge.keep_clear(p,height)
		var green := Color(CEDAR[rng.randi_range(0,CEDAR.size()-1)])
		crown(p-Vector3.UP*.36,height*.88,height*.83,green,clipped)
		for k in 3:
			var q := p+Vector3.RIGHT.rotated(Vector3.UP,k*2.1)*height*.54
			q.y = relief.grade(q.x,q.z)-.24
			crown(q,height*.49,height*.48,green,clipped)
		return
	var fork := p+Vector3.UP*height*.34
	limb(p-Vector3.UP*.42,fork,height*.054,true)
	var phase := rng.randf_range(0,TAU)
	var tint := Color(OAK[rng.randi_range(0,OAK.size()-1)])
	for k in 3:
		var arm := Vector3.RIGHT.rotated(Vector3.UP,phase+TAU*k/3)
		var tip := fork+(arm*rng.randf_range(.26,.52)+Vector3.UP*rng.randf_range(.19,.42))*height
		limb(fork,tip,height*.026,false)
		crown(tip-Vector3.UP*height*.22,height*.6,height*.73,tint)


func limb(a: Vector3, b: Vector3, width: float, solid: bool) -> void:
	var right := (b-a).normalized().cross(Vector3.BACK).normalized()*width
	var side := (b-a).normalized().cross(right)
	var ring := [right,side,-right,-side]
	for i in 4:
		var x: Vector3 = ring[i]
		var y: Vector3 = ring[(i+1)%4]
		triangle(a+x,b+x*.61,a+y,BARK,solid)
		triangle(a+y,b+x*.61,b+y*.61,BARK,solid)


func crown(at: Vector3, radius: float, depth: float, tint: Color, clipped := false) -> void:
	# Intersected planes keep the scrub legible from both ground and aerial cameras.
	var phase := rng.randf_range(0,TAU)
	for i in 4:
		var w := Vector3.RIGHT.rotated(Vector3.UP,phase+PI*i/4)*radius
		var tip := at+Vector3.UP*depth*rng.randf_range(.82,1.17)+w.cross(Vector3.UP)*.21
		# Consume the same draws so nearby solid trees never move.
		if clipped:
			continue
		mesh.set_normal(Vector3.UP)
		mesh.set_color(tint)
		for uv in [Vector2.ZERO,Vector2.RIGHT,Vector2.DOWN,Vector2.DOWN,Vector2.RIGHT,Vector2.ONE]:
			mesh.set_uv(uv+Vector2(0,2))
			mesh.add_vertex(at.lerp(tip,uv.y)+w*(uv.x*2-1))


func triangle(a: Vector3, b: Vector3, c: Vector3, tint: Color, solid := false) -> void:
	mesh.set_normal((c-a).cross(b-a).normalized())
	mesh.set_color(tint)
	for vertex in [a,b,c]:
		mesh.set_uv(Vector2(0,-1))
		mesh.add_vertex(vertex)
		if solid:
			trunks.append(vertex)
