extends RefCounted

# A column is anchored at grade. A long buried skirt follows steep terrain
# without leaving a seam between the cliff mesh and the collision lattice.
static var surface: ShaderMaterial
static var variants := {}


static func material() -> Material:
	if not surface:
		surface = ShaderMaterial.new()
		surface.shader = preload("res://world/sediment.gdshader")
		surface.set_shader_parameter("escarpment",preload("res://world/materials/rock023_alb_ht.webp"))
		surface.set_shader_parameter("relief",preload("res://world/materials/rock023_nrm_rgh.webp"))
		surface.set_shader_parameter("ferric",preload("res://rendering/materials/soil_color.png"))
		for layer in ["rock_face_03","sandstone_cracks","dry_riverbed_rock"]:
			var file: String = "res://world/materials/"+layer
			surface.set_shader_parameter(layer,load(file+"_height.webp"))
			surface.set_shader_parameter(layer+"_n",load(file+"_normal.webp"))
	return surface


static func build(id: int, small := false) -> ArrayMesh:
	var key := id+int(small)*1000
	if variants.has(key):
		return variants[key]
	var rng := RandomNumberGenerator.new()
	rng.seed = 643663+id*94511
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 8 if small else 18
	var widths := PackedFloat32Array()
	var tilt := Vector2(rng.randf_range(-.15,.11),rng.randf_range(-.095,.14))
	var axis := Vector2(rng.randf_range(-.11,.09),rng.randf_range(-.12,.13))
	var outline := PackedVector2Array()
	var power := rng.randf_range(.39,.85)
	for i in n:
		var a := (i+rng.randf_range(-.18,.18))*TAU/n
		var u := Vector2(cos(a),sin(a))
		var off := u.sign()*Vector2(pow(absf(u.x),power),pow(absf(u.y),power))
		outline.append(off*rng.randf_range(.82,1.09))
		widths.append(rng.randf_range(.82,1.0))
	var levels := [[-1.12,1.09],[.06,1.12],[.44,.90],[.79,.76],[.96,.55]]
	if not small:
		levels = [[-2.5,1.02],[-.07,1.04],[.19,.96],[.28,.94],[.30,1.02],[.36,.97],
			[.57,.84],[.64,.78],[.68,.85],[.78,.83],[.8,.87],[.94,.84],[.99,.67]]
	var last := PackedVector3Array()
	for row in levels:
		var ring := PackedVector3Array()
		var h: float = row[0]
		if not small and h>0. and h<.95:
			h = pow(h,.7+.1*id)
		var w: float = row[1]
		for i in n:
			var v := outline[i]*(w*rng.randf_range(.951,1.049))+axis*h
			var k := h+tilt.dot(v)*.44+(widths[i]-.91)*.18
			ring.append(Vector3(v.x,k,v.y))
		if not last.is_empty():
			for i in n:
				var j := (i+1)%n
				var tint := widths[i]*(.83 if h<.25 else 1.)
				tri(st,last[i],last[j],ring[i],tint)
				tri(st,last[j],ring[j],ring[i],tint)
		last = ring
	for i in n:
		tri(st,last[i],last[(i+1)%n],Vector3(axis.x,1.,axis.y),1.)
	var mesh := st.commit()
	mesh.surface_set_material(0,material())
	variants[key] = mesh
	return mesh


static func tri(st: SurfaceTool,a: Vector3,b: Vector3,c: Vector3,shade: float) -> void:
	st.set_normal((c-a).cross(b-a).normalized())
	st.set_color(Color(shade,1.,1.))
	st.add_vertex(a)
	st.add_vertex(b)
	st.add_vertex(c)


# Keep the horizontal crossing and the two miner ramps intact. Eroded sides
# face the trail and buttresses extend away from the bridge into the scree.
static func ledge(body: StaticBody3D,size: Vector3,index: int) -> void:
	var root := body.get_node("VisualRoot")
	var side := signi(index)
	var rng := RandomNumberGenerator.new()
	rng.seed = (77+index)*973
	var h := size.y
	var buttresses := 6 if index else 4
	var outcrop := MeshInstance3D.new()
	outcrop.mesh = table(size,rng,index)
	root.add_child(outcrop)
	var faces := outcrop.mesh.get_faces()
	for i in range(1,buttresses):
		var rock := MeshInstance3D.new()
		var p := Vector3(0,-h-.28,0)
		var tall := i<3 and index!=0 and (index>0 or absi(index)>4)
		var offset := rng.randf_range(.78,1.58) if tall else rng.randf_range(-.34,.95)
		p.x = side*offset*size.x
		p.z = rng.randf_range(-.62,.62)*size.z
		var height := h*rng.randf_range(1.04,1.78) if tall else h*rng.randf_range(.27,.94)
		var scale_xyz := Vector3(rng.randf_range(4.,12.),height,rng.randf_range(4.,11.))
		if index==0:
			p.x = -size.x*.58
		rock.mesh = build(rng.randi_range(0,6))
		var pose := Basis(Vector3.UP,rng.randf_range(-.12,.12)).scaled_local(scale_xyz)
		rock.transform = Transform3D(pose,p)
		rock.visibility_range_end = 1000.
		root.add_child(rock)
		faces.append_array(rock.transform*rock.mesh.get_faces())
	spurs(root,size,index,rng,faces)
	colonize(root,size,index,rng)
	shell(body,faces)


static func shell(body: StaticBody3D,faces: PackedVector3Array) -> void:
	var hit := CollisionShape3D.new()
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(faces)
	hit.shape = shape
	body.add_child(hit)


# Dress the cut ends of the mine tunnel. Leave clearance for the rails and timber frame.
static func portal(body: StaticBody3D) -> void:
	var faces := PackedVector3Array()
	for i in 8:
		var v := 1. if i%2 else -1.
		var rock := MeshInstance3D.new()
		rock.mesh = build(i%7)
		var size := Vector3(6.+i*.31,16.+sin(i*3.)*2.+i*.55,4.7+.35*i)
		var p := Vector3(-2.7-4.3*(i/2),-1.,v*(10.9+.36*i))
		rock.transform = Transform3D(Basis(Vector3.UP,.14*sin(i)).scaled_local(size),p)
		body.get_node("VisualRoot").add_child(rock)
		faces.append_array(rock.transform*rock.mesh.get_faces())
	shell(body,faces)


# The flat interior carries the hoist, bunkhouse and two bridge approaches.
# Outside it, each buttress has an independent profile and an eroded lip.
static func table(size: Vector3,rng: RandomNumberGenerator,index: int) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rim := PackedVector3Array()
	var phase := rng.randf()*TAU
	var stationed := absi(index) in [0,2,3,4]
	var interior := .97 if stationed else .73
	var corners := .12 if stationed else .27
	for side in 4:
		var rot := Basis(Vector3.UP,-side*PI*.5)
		for step in 13:
			var t := step/6.5-1.
			var p := rot*Vector3(1.,0.,t)
			var scar := sin(step*1.35+phase+side*3.4)*.084
			if step%5==2:
				scar -= .114
			var d := 1.12-corners*pow(absf(t),3.)+scar+rng.randf_range(-.052,.089)
			var radial := maxf(d,interior+(.03 if stationed else .045))
			p *= size*.5
			rim.append(p*radial)
	var prev := PackedVector3Array()
	for cut in [[-1.46,1.42],[-.82,1.26],[-.68,1.164],[-.56,1.129],[-.46,1.093],
			[-.421,1.17],[-.36,1.16],[-.319,1.071],[-.23,.965],[-.19,.982],[-.12,.98],
			[-.105,1.058],[-.078,1.061],[-.04,1.035],[0.,1.],[0.,interior]]:
		var ring := PackedVector3Array()
		for p in rim:
			var t: float = cut[0]
			var radius := maxf(absf(2.*p.x/size.x),absf(2.*p.z/size.z))
			var v := p*float(cut[1])*rng.randf_range(.973,1.037)
			var lip := .53+.28*sin(p.x*1.62+phase)+.14*sin(p.z*.87-phase)
			v.y = size.y*t*(1.+.116*sin(p.x*.69+p.z*.19))-(.4 if stationed else 1.89)*lip
			if t==0.:
				v.x = p.x
				v.z = p.z
				if cut[1]==interior:
					v = p*interior/radius
			ring.append(v)
		if prev:
			for i in ring.size():
				var j := (i+1)%ring.size()
				var tint := rng.randf_range(.73,.97)
				tri(tool,prev[i],prev[j],ring[i],tint)
				tri(tool,prev[j],ring[j],ring[i],tint)
		prev = ring
	for i in prev.size():
		tri(tool,prev[i],prev[(i+1)%prev.size()],Vector3.ZERO,.916)
	var mesh := tool.commit()
	mesh.surface_set_material(0,material())
	return mesh


# Projecting slabs interrupt the horizontal beds. Keep the two inclines
# (x = -26.5 / 16.5 relative to camp) clear all the way to the wash.
static func spurs(root: Node, size: Vector3, index: int, rng: RandomNumberGenerator, faces: PackedVector3Array) -> void:
	var side := signi(index)
	for i in 10:
		var out := (1 if i%4 else -1)*side
		if not side:
			out = -1
		var offset := rng.randf_range(-.49,.49)
		var p := size*Vector3(rng.randf_range(.42,.55)*out,-.92,offset)
		if out!=side and absi(index) in [3,4,5]:
			continue
		if absi(index)==3 and absf(p.z)<5.6:
			continue
		var h := rng.randf_range(.33,1.09)*size.y
		var width := rng.randf_range(1.14,3.66)
		var tall := index in [-2,-4] and i%3==0
		if tall:
			h *= .85
		var rock := MeshInstance3D.new()
		rock.mesh = build(rng.randi_range(0,6))
		var shape := Vector3(width,h,width*rng.randf_range(.45,.94))
		var rot := Basis(Vector3.UP,rng.randf_range(-.48,.59))*Basis(Vector3.BACK,rng.randf_range(-.13,.13))
		rock.transform = Transform3D(rot.scaled_local(shape),p)
		rock.visibility_range_end = 480.
		root.add_child(rock)
		faces.append_array(rock.transform*rock.mesh.get_faces())


static func colonize(root: Node,size: Vector3,index: int,rng: RandomNumberGenerator) -> void:
	const Plants = preload("res://world/dry_scrub.gd")
	const Batch = preload("res://world/static_batch.gd")
	var growth := Plants.new()
	var cover := {}
	for i in 17:
		var a := rng.randf_range(-.84,.84)
		var b := rng.randf_range(-.84,.84)
		var center := Vector3(a*.5*size.x,0,b*.5*size.z)
		if not index or absi(index)==3:
			if absf(center.z)<3.55 or center.x*signi(index)<-4.9:
				continue
		if index==-2 and center.length()<5.:
			continue
		for j in rng.randi_range(5,12):
			var p := center+Vector3(rng.randfn(0.,1.12),0,rng.randfn(0.,.95))
			var limit := .46 if absi(index) in [0,2,3,4] else .36
			if absf(p.x)>size.x*limit or absf(p.z)>size.z*limit:
				continue
			var kind := 0 if j<=3 else (1 if j<7 else 5)
			if j==0 and rng.randf()<.34 and absi(index)!=3:
				kind = 2
			if not cover.has(kind):
				var patch := Batch.new()
				patch.template = build(3,true) if kind==0 else growth.mesh(kind)
				cover[kind] = patch
			var extent := rng.randf_range(.32,1.12)
			var dims := Vector3.ONE*(extent if kind!=2 else extent*3.8)
			if not kind:
				dims *= Vector3(1.18,.48,.85) if j==0 else Vector3(.42,.21,.32)
			var pose := Basis(Vector3.UP,rng.randf()*TAU).scaled_local(dims)
			var k := rng.randf_range(.51,.98)
			cover[kind].add(Transform3D(pose,p),Color(k,k*.83,k*.7))
	for id: int in cover:
		cover[id].publish(root,"Rim%d"%id,material() if not id else Plants.material(),312.)
