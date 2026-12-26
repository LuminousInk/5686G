extends RefCounted

var zone
var roads: Array
var terrain
var rng := RandomNumberGenerator.new()
var rejected := 0
var planted := 0


func _init(owner) -> void:
	zone = owner
	roads = zone.roads
	terrain = zone.terrain


func box(root: Node3D, at: Vector3, size: Vector3, tint: String, solid := false) -> void:
	var parent: Node3D = root
	if solid:
		parent = StaticBody3D.new()
		root.add_child(parent)
		parent.position = at
		var hit := CollisionShape3D.new()
		hit.shape = BoxShape3D.new()
		hit.shape.size = size
		parent.add_child(hit)
		at = Vector3.ZERO
	zone.game.yard.block(parent,size,at,Color(tint))


func sign_at(root: Node3D, point: Vector3, text: String) -> void:
	var panel := point+Vector3.UP*6.7
	box(root,panel,Vector3(10,2.2,.22),"275a49")
	for side in [-1,1]:
		box(root,point+Vector3(8.8*side,3.5,0),Vector3(.21,7,.21),"594639")
	box(root,panel-Vector3.BACK*.22,Vector3(18,.26,.2),"776957")
	var label := Label3D.new()
	label.text = text
	label.font_size = 72
	label.pixel_size = .009
	label.outline_size = 4
	label.position = panel+Vector3.BACK*.14
	root.add_child(label)


func crossing(root: Node3D, point: Vector3) -> void:
	# Follow the carved bed. The water disappears under both banks at its ends.
	var river := SurfaceTool.new()
	river.begin(Mesh.PRIMITIVE_TRIANGLES)
	for dx in range(-415,415,5):
		var a := point.x+dx
		var b := a+5
		var start := Vector3(a,point.y-1.65,zone.relief.channel(a,point))
		var end := Vector3(b,point.y-1.65,zone.relief.channel(b,point))
		var width := Vector3.BACK*(38+sin(dx*.025)*4)
		for v in [start-width,start+width,end-width,end-width,start+width,end+width]:
			river.add_vertex(v)
	river.generate_normals()
	var water := MeshInstance3D.new()
	water.mesh = river.commit()
	var surface := StandardMaterial3D.new()
	surface.albedo_color = Color("486d6d")
	surface.roughness = .23
	surface.cull_mode = BaseMaterial3D.CULL_DISABLED
	water.material_override = surface
	root.add_child(water)
	box(root,point+Vector3.DOWN*.46,Vector3(15.9,.86,142),"69635b")
	for side in [-1,1]:
		var edge: Vector3 = point+Vector3.RIGHT*side*6.3
		box(root,edge+Vector3.UP*.49,Vector3(.52,1,140),"c9bba4",true)
		for z in range(-60,61,20):
			box(root,edge+Vector3(0,1,z),Vector3(.52,12,.52),"833c23")
			box(root,edge+Vector3(0,6.65,z),Vector3(.46,.48,20),"88462d")
			var post := Node3D.new()
			post.position = edge+Vector3(0,3.85,z+5)
			post.rotation.x = .98
			root.add_child(post)
			box(post,Vector3.ZERO,Vector3(.32,.32,11.86),"984a2d")
	for z in range(-60,61,20):
		box(root,point+Vector3(0,6.8,z),Vector3(13,.46,.44),"6c3828")


func build(root: Node3D, entry: Dictionary) -> void:
	var p: Vector3 = roads[0].at_north(entry.north)
	if entry.type=="terminus":
		var marker := Node3D.new()
		marker.position = roads[0].at_north(90)
		marker.rotation.y = PI
		root.add_child(marker)
		sign_at(marker,Vector3.ZERO,"I-35 S   /   SAN ANTONIO")
	else:
		sign_at(root,roads[0].at_north(entry.north-98),"I-35 N    •    "+entry.name.split("   /")[0].to_upper())
	if entry.type in ["bridge","scrapyard"]:
		crossing(root,p)
	if entry.type in ["ruins","skyline","scrapyard"]:
		for i in 44:
			var high: bool = entry.type=="skyline"
			var scrap: bool = entry.type=="scrapyard"
			var height := rng.randf_range(18,110) if high else rng.randf_range(5,37)
			if scrap:
				height = rng.randf_range(2,7)
			var at := p+Vector3(rng.randf_range(29,150)*(-1 if i%2 else 1),0,rng.randf_range(-195,195))
			if scrap and absf(at.z-p.z)<83:
				continue
			at.y = zone.relief.grade(at.x,at.z)
			if excluded(at,14):
				continue
			var width := 8.0 if scrap else rng.randf_range(10,21)
			box(root,at+Vector3.UP*(height*.5-9),Vector3(width,height+18,width*.8),"984932" if scrap else "856d5e",true)
			if not scrap:
				box(root,at+Vector3.UP*(height-1),Vector3(width+.4,1.5,width*.8+.4),"413b36")
	if entry.type=="bridge":
		sign_at(root,roads[0].at_north(-roads[1].samples[0].z-100),"I-35   ↖      SH 130   ↗")


func excluded(point: Vector3, margin := 0.0) -> bool:
	point.y = 0
	for road in roads:
		if road.mask.is_point_inside(point,Transform3D.IDENTITY):
			return true
		if margin>0 and road.curve.get_closest_point(point).distance_to(point)<road.half+margin:
			return true
	return false


func scatter(root: Node3D, cell: int, span: float) -> void:
	rng.seed = 50000+cell
	for kind in 2:
		var instances := MultiMeshInstance3D.new()
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		var mesh := SphereMesh.new()
		mesh.radial_segments = 6
		mesh.rings = 2
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color("727043" if kind==0 else "855335")
		mesh.material = mat
		batch.mesh = mesh
		batch.instance_count = 450
		var count := 0
		for i in batch.instance_count:
			var z := -(cell+rng.randf())*span
			var p: Vector3 = roads[0].at_north(-z)
			p.z = z
			p.x += rng.randf_range(-42,42) if i%2 else rng.randf_range(-180,180)
			if excluded(p) or (absf(p.z+zone.position.z)<120 and absf(p.x+zone.position.x)<120):
				rejected += 1
				continue
			var h: float = terrain.data.get_height(p+zone.position)
			if not is_finite(h) or terrain.bridges.any(func(b): return absf(z-b.z)<90 and absf(p.x-b.x)<440):
				continue
			p.y = h+.12
			var size := rng.randf_range(.65,2.3) if kind==0 else rng.randf_range(.5,3.2)
			var basis := Basis(Vector3.UP,rng.randf()*TAU).scaled(Vector3(size,size*.38,size*.78))
			batch.set_instance_transform(count,Transform3D(basis,p))
			count += 1
		planted += count
		batch.visible_instance_count = count
		instances.multimesh = batch
		root.add_child(instances)
