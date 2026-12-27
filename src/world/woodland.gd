extends RefCounted

# Wind-shaped live oaks, juniper thickets and dry prairie bunchgrass.
const District = preload("res://world/cities/plan.gd")
const OAK := ["68552e","5d5236","80683c","71623a","594630"]
const CEDAR := ["493a2e","63512d","504027","594735"]
const BARK := Color("594a38")
var rng := RandomNumberGenerator.new()
var mesh := SurfaceTool.new()
var trunks := PackedVector3Array()
static var coverage: ImageTexture
var grass := preload("res://world/static_batch.gd").new()
var landscape
var relief


func build(site, parent: Node3D, cell: int, span: float) -> void:
	landscape = site
	relief = site.zone.relief
	rng.seed = 22370+cell
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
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
	for i in 400:
		var p: Vector3 = site.roads[0].at_north((cell+rng.randf())*span)
		p.x += (1 if i%2 else -1)*rng.randf_range(12,115)
		if not clear_site(p,1):
			continue
		if i%5==0:
			plant(p,rng.randf_range(.9,2.8),false)
		else:
			for j in 6:
				var root := p+Vector3(rng.randf_range(-3,3),0,rng.randf_range(-3,3))
				root.y = relief.grade(root.x,root.z)-.09
				var stem := Vector3.UP*rng.randf_range(.28,.86)
				for side in [-1,1]:
					var width := Vector3(.27,0,.19*side)
					triangle(root-width,root+width,root+stem+width*side,Color("b8a266"),false,true)
	var wood := MeshInstance3D.new()
	wood.name = "OakSavanna"
	wood.visibility_range_end = 540.
	wood.mesh = mesh.commit()
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://world/scrub.gdshader")
	if not coverage:
		coverage = preload("res://world/brush_mask.gd").new().generate()
	mat.set_shader_parameter("foliage",coverage)
	wood.material_override = mat
	parent.add_child(wood)
	grass.publish(parent,"Prairie",mat)
	if not trunks.is_empty():
		var body := StaticBody3D.new()
		var hit := CollisionShape3D.new()
		var shell := ConcavePolygonShape3D.new()
		shell.backface_collision = true
		shell.set_faces(trunks)
		hit.shape = shell
		body.add_child(hit)
		parent.add_child(body)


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
					triangle(p-w,p+w,tip,tint.lightened(rng.randf_range(0,.09)),false,true)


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
	landscape.planted += 1
	# Urban stands grow through damaged pavement. Reduce the lateral
	# reach of juniper on the street while keeping full-sized river oaks.
	var local: Vector3 = p-relief.depot
	if not oak:
		for area: Rect2 in District.AREAS.values():
			if area.has_point(Vector2(local.x,local.z)):
				height *= .49
				break
	p.y = relief.grade(p.x,p.z)
	if height < 2.1 and rng.randf()<.45:
		# Yucca blades radiate from a buried rosette.
		for j in 22:
			var axis := Vector3.RIGHT.rotated(Vector3.UP,j*2.4)
			var edge := axis.cross(Vector3.UP)*.067
			var tip := p+axis*rng.randf_range(.15,.66)+Vector3.UP*rng.randf_range(.28,1.04)
			triangle(p-edge-Vector3.UP*.08,p+edge-Vector3.UP*.08,tip,Color("777844"))
		return
	if not oak:
		var green := Color(CEDAR[rng.randi_range(0,CEDAR.size()-1)])
		crown(p-Vector3.UP*.36,height*.88,height*.83,green)
		for k in 3:
			var q := p+Vector3.RIGHT.rotated(Vector3.UP,k*2.1)*height*.54
			q.y = relief.grade(q.x,q.z)-.24
			crown(q,height*.49,height*.48,green)
		return
	var fork := p+Vector3.UP*height*.34
	limb(p-Vector3.UP*.42,fork,height*.054,true)
	var phase := rng.randf_range(0,TAU)
	var tint := Color(OAK[rng.randi_range(0,OAK.size()-1)])
	for k in 3:
		var arm := Vector3.RIGHT.rotated(Vector3.UP,phase+TAU*k/3)
		var tip := fork+(arm*rng.randf_range(.26,.52)+Vector3.UP*rng.randf_range(.19,.42))*height
		limb(fork,tip,height*.026,false)
		if phase>.72:
			crown(tip-Vector3.UP*height*.22,height*.6,height*.73,tint)
		else:
			limb(tip,tip+(arm+Vector3.UP)*height*.18,height*.012,false)


func limb(a: Vector3, b: Vector3, width: float, solid: bool) -> void:
	var right := (b-a).normalized().cross(Vector3.BACK).normalized()*width
	var side := (b-a).normalized().cross(right)
	var ring := [right,side,-right,-side]
	for i in 4:
		var x: Vector3 = ring[i]
		var y: Vector3 = ring[(i+1)%4]
		triangle(a+x,b+x*.61,a+y,BARK,solid)
		triangle(a+y,b+x*.61,b+y*.61,BARK,solid)


func crown(at: Vector3, radius: float, depth: float, tint: Color) -> void:
	# Intersected planes keep the scrub legible from both ground and aerial cameras.
	var phase := rng.randf_range(0,TAU)
	for i in 4:
		var w := Vector3.RIGHT.rotated(Vector3.UP,phase+PI*i/4)*radius
		var tip := at+Vector3.UP*depth*rng.randf_range(.82,1.17)+w.cross(Vector3.UP)*.21
		mesh.set_normal(Vector3.UP)
		mesh.set_color(tint)
		for uv in [Vector2.ZERO,Vector2.RIGHT,Vector2.DOWN,Vector2.DOWN,Vector2.RIGHT,Vector2.ONE]:
			mesh.set_uv(uv+Vector2(0,2))
			mesh.add_vertex(at.lerp(tip,uv.y)+w*(uv.x*2-1))


func triangle(a: Vector3, b: Vector3, c: Vector3, tint: Color, solid := false, blade := false) -> void:
	if blade:
		grass.blade(a,b,c,tint)
		return
	mesh.set_normal((c-a).cross(b-a).normalized())
	mesh.set_color(tint)
	for vertex in [a,b,c]:
		mesh.set_uv(Vector2(0,-1))
		mesh.add_vertex(vertex)
		if solid:
			trunks.append(vertex)
