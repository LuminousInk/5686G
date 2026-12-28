extends "res://world/highway.gd"

# The east throat has two tracks. The southern line leaves the west lead.
const STEEL := Color("90857a")
const BED := Color("584b41")
var tracks := 1
static var ballast: ShaderMaterial
static var reclaimed: ShaderMaterial


func section(parent: Node3D, cell: int, span: float) -> void:
	# Keep the existing depot and its immediate leads unchanged.
	var centre_z := -(float(cell)+.5)*span
	var rural: bool = absf(centre_z-terrain_profile.depot.z)>.5*span+250.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ties: Array[Transform3D] = []
	var faces := PackedVector3Array()
	var right := samples[0].direction_to(samples[1]).cross(Vector3.UP).normalized()
	var carry := .25
	var width := 3.2 if tracks==2 else 1.2
	for i in range(samples.size()-1):
		var a := samples[i]
		var b := samples[i+1]
		var next := a.direction_to(samples[mini(i+2,samples.size()-1)]).cross(Vector3.UP).normalized()
		var distance := a.distance_to(b)
		if floori(-a.z/span)==cell:
			var bed := Vector3.UP*.013
			var u := drape(a-right*width)+bed
			var v := drape(b-next*width)+bed
			apron(st,u,v)
			for track in tracks:
				var x := 4.0*track-2.0*(tracks-1)
				var r := drape(a+right*minf(x+2,width))+bed
				var t := drape(b+next*minf(x+2,width))+bed
				var m := drape(a+right*x)+bed
				var n := drape(b+next*x)+bed
				quad(st,u,v,m,n,BED,faces,true)
				quad(st,m,n,r,t,BED,faces,true)
				# Tilt both rails and sleepers together across each track.
				var lateral := u.direction_to(r)
				var end := v.direction_to(t)
				for side in [-.57,.57]:
					var base: Vector3 = m+lateral*side+Vector3.UP*.142
					var tip: Vector3 = n+end*side+Vector3.UP*.142
					quad(st,base-lateral*.041,tip-end*.041,base+lateral*.041,tip+end*.041,STEEL,faces,false,-2.,-2.)
					for edge in [-.041,.041]:
						var start: Vector3 = base+lateral*edge
						var finish: Vector3 = tip+end*edge
						quad(st,start,finish,start-Vector3.UP*.105,finish-Vector3.UP*.105,Color("573c2a"),faces,false,-1.,-1.)
				var s := carry
				while s<distance:
					var w := lateral.lerp(end,s/distance).normalized()
					var p := m.lerp(n,s/distance)+Vector3.UP*.031
					var back := n.direction_to(m)
					var up := back.cross(w).normalized()
					ties.append(Transform3D(Basis(w,up,w.cross(up)),p))
					s += .64
				u = r
				v = t
			apron(st,u,v)
			for side in [-1.,1.]:
				var edge: float = width*side
				quad(st,drape(a+right*edge)+bed,drape(b+next*edge)+bed,
					drape(a+right*(edge+side*1.5))-Vector3.UP*.16,
					drape(b+next*(edge+side*1.5))-Vector3.UP*.16,Color("695747"),faces,false,.0,1.)
		carry = fposmod(carry-distance,.64)
		right = next
	if faces.is_empty():
		return
	var body := StaticBody3D.new()
	body.name = name+"Track"
	parent.add_child(body)
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(faces)
	var collider := CollisionShape3D.new()
	collider.shape = shape
	body.add_child(collider)
	var rails := MeshInstance3D.new()
	rails.mesh = st.commit()
	if rural and not ballast:
		ballast = ShaderMaterial.new()
		ballast.shader = preload("res://world/rail_ballast.gdshader")
		ballast.set_shader_parameter("scree",preload("res://world/materials/dry_ground_rocks_height.webp"))
		ballast.set_shader_parameter("crushed_n",preload("res://world/materials/dry_ground_rocks_normal.webp"))
		ballast.set_shader_parameter("loam",preload("res://world/materials/rocky_trail_02_height.webp"))
		reclaimed = ShaderMaterial.new()
		reclaimed.shader = preload("res://world/rangers/lumber.gdshader")
		reclaimed.set_shader_parameter("wear",preload("res://world/materials/dirty_concrete_height.webp"))
		reclaimed.set_shader_parameter("spall",preload("res://world/materials/damaged_plaster_normal.webp"))
	rails.material_override = ballast if rural else asphalt
	body.add_child(rails)
	var timber := BoxMesh.new()
	timber.size = Vector3(1.98,.057,.2)
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color("39281e")
	timber.material = reclaimed if rural else wood
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_colors = rural
	batch.mesh = timber
	batch.instance_count = ties.size()
	for i in ties.size():
		batch.set_instance_transform(i,ties[i])
		if rural:
			var shade := .834+.191*sin(i*17.34)+.143*cos(i*.41)
			batch.set_instance_color(i,Color("543729")*shade)
	var sleepers := MultiMeshInstance3D.new()
	sleepers.multimesh = batch
	sleepers.visibility_range_end = 290
	body.add_child(sleepers)
