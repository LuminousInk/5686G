extends RefCounted

# Add ledges to the surveyed crests of the yard mesh. Keep the original UV2
# islands, baked irradiance and lower collision surfaces intact.
const Stone = preload("res://world/sediment.gd")
const Plants = preload("res://world/dry_scrub.gd")
const Batch = preload("res://world/static_batch.gd")
var rng := RandomNumberGenerator.new()
var surfaces := {}
var plants := Plants.new()
var faces := PackedVector3Array()
var world


func build(corridor) -> void:
	world = corridor
	var zone = world.game.get_parent()
	var body := zone.get_node_or_null("Bluffs") as StaticBody3D
	if not body or not body.has_node("Mesh"):
		return
	var mesh: Mesh = body.get_node("Mesh").mesh
	# Every authored summit fans out to nine or ten cap triangles.
	# The intermediate rings have at most six incident faces per vertex.
	var valence := {}
	for v: Vector3 in mesh.get_faces():
		if v.y>3.:
			valence[v] = valence.get(v,0)+1
	rng.seed = 54187
	for p: Vector3 in valence:
		if valence[p]>=9:
			crown(p,valence[p]==9)
	if not faces.is_empty():
		Stone.shell(body,faces)
	dress()
	for k: int in surfaces:
		var material: Material = Stone.material() if k<20 else Plants.material()
		var radius := 604. if k<8 else (292. if k>21 else 164.)
		surfaces[k].publish(body,"Break%d"%k,material,radius)


func put(k: int,p: Vector3,size: Vector3,b: Basis,tint: Color) -> void:
	if not surfaces.has(k):
		var batch := Batch.new()
		batch.template = Stone.build(k,k>=8) if k<20 else plants.mesh(k-20)
		surfaces[k] = batch
	var pose := Transform3D(b.scaled_local(size),p)
	surfaces[k].add(pose,tint)
	if k<8:
		faces.append_array(pose*surfaces[k].template.get_faces())


func crown(p: Vector3,inner: bool) -> void:
	var a := atan2(p.z,p.x)
	var line := Basis(Vector3.UP,-a)
	var r := clampf(p.y*.51,3.1,8.2)
	if inner:
		r = 2.66
		line = Basis(Vector3.UP,PI*.5)
	# Long continuous sections give way to thin fractured spires.
	var wave := .54+.32*sin(a*5.2)+.24*cos(a*13.)
	var tall := not inner and rng.randf()<.24
	var count := rng.randi_range(2,5)
	for i in count:
		var t := float(i)/(count-1)-.5
		var h := r*rng.randf_range(.41,1.22)*(.67+.43*wave)
		if tall and i==0:
			h *= 1.87
		var width := r*rng.randf_range(.36,.91)
		var offset := Vector3(r*rng.randf_range(-.63,.51),-.28*h,t*r*1.82)
		var dimensions := Vector3(width,h,width*rng.randf_range(.64,1.23))
		var turn := line*Basis(Vector3.UP,rng.randf_range(-.36,.29))
		var tint := Color(rng.randf_range(.67,1.),rng.randf_range(.31,.78),.84)
		put(rng.randi_range(0,6),p+line*offset,dimensions,turn,tint)
	if inner:
		return
	for j in rng.randi_range(3,7):
		var q := p+line*Vector3(-.83*r,-p.y*rng.randf_range(.14,.56),r*rng.randf_range(-1.,1.))
		var h := r*rng.randf_range(.37,.87)
		var width := r*rng.randf_range(.27,.63)
		put(rng.randi_range(0,6),q,Vector3(width,h,width*.74),line,Color(.74,.57,.85))


func open(p: Vector3) -> bool:
	var local: Vector3 = p-world.position
	for road in world.roads:
		if road.nearby(local,1.14):
			return false
	if p.x>43. and p.z> -3. and p.z<56.:
		return false
	if p.z>43. and p.x> -89. and p.x< -29.:
		return false
	return true


func dress() -> void:
	for i in 360:
		var a := rng.randf()*TAU
		var radial := Basis(Vector3.UP,a)
		var radius := rng.randf_range(63.,136.)
		var center := radial.x*radius
		if not open(center):
			continue
		var greener := sin(a*15.)+.37*cos(a*33.)>.12
		var count := rng.randi_range(6,18)
		for j in count:
			var p := center+radial*Vector3(rng.randfn(0.,3.5),0,rng.randfn(0.,3.6))
			var extent := maxf(absf(p.x),absf(p.z))
			if extent<56. or not open(p):
				continue
			if extent>90.:
				p.y = world.relief.grade(p.x-world.position.x,p.z-world.position.z)-.026
			var yaw := Basis(Vector3.UP,rng.randf()*TAU)
			var k := rng.randi_range(8,11)
			var d := rng.randf_range(.09,.42)
			if j==0:
				d *= 3.45
			var dims := Vector3(d,.51*d,.74*d)
			if j>=4 and greener:
				k = 25 if j<8 else 21
				k = 20 if j==5 else k
				dims = Vector3.ONE*rng.randf_range(.53,1.51)
				if j==4 and i%3==0:
					k = rng.randi_range(22,24)
					dims *= 4.
			put(k,p,dims,yaw,Color(.81,.76,.72))
