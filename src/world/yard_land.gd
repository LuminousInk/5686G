class_name YardLand
extends RefCounted

# Bluffs and brush around the yard, grown from the baked lumps they replace.
# Height share and radius share up a mesa wall: talus, two cliff bands with a ledge between, then the cap.
const MESA := [[-.12,1.04],[.0,1.0],[.16,.93],[.32,.85],[.42,.79],[.44,.745],[.54,.735],[.63,.725],[.65,.665],[.68,.655],[.80,.635],[.92,.625],[.945,.60],[.985,.52],[1.0,.0]]
const KNOLL := [[-.12,1.04],[.0,1.0],[.2,.90],[.42,.75],[.46,.69],[.62,.60],[.80,.45],[.84,.38],[.95,.2],[1.0,.0]]
const SECTORS := 72


static func bluffs(source: Mesh) -> MeshInstance3D:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rough := FastNoiseLite.new()
	rough.seed = 41
	rough.frequency = .05
	rough.fractal_octaves = 5
	var count := 0
	for box in lumps(source):
		var centre: Vector3 = box.get_center()
		var half: Vector3 = box.size*.5
		var top: float = box.end.y
		var profile: Array = MESA if top>8.5 else KNOLL
		var base := count
		for row in profile:
			for s in SECTORS:
				var a := TAU*s/SECTORS
				var way := Vector3(cos(a),0,sin(a))
				var foot := centre+way*half
				# Buttresses and gullies hold their line all the way up the wall.
				var broad := rough.get_noise_2d(foot.x*1.1,foot.z*1.1)
				var gully := absf(rough.get_noise_2d(foot.x*3.1+90,foot.z*3.1))
				var share: float = row[1]*(1+.20*broad)
				if row[0]>.3 and row[1]>0:
					share -= .11*smoothstep(.0,.22,.22-gully)
				var at := Vector3(centre.x+way.x*half.x*share,top*row[0],centre.z+way.z*half.z*share)
				at.y += top*.05*rough.get_noise_3d(at.x*2,at.y*3,at.z*2)*(1.0 if row[0]>0 else 0.0)
				at += way*rough.get_noise_3d(at.x*6,at.y*9,at.z*6)*.55
				tool.add_vertex(at)
				count += 1
		for r in profile.size()-1:
			for s in SECTORS:
				var a := base+r*SECTORS+s
				var b := base+r*SECTORS+(s+1)%SECTORS
				for i in [a,b,a+SECTORS,b,b+SECTORS,a+SECTORS]:
					tool.add_index(i)
	tool.generate_normals()
	var land := MeshInstance3D.new()
	land.name = "MesaWalls"
	land.mesh = tool.commit()
	var stone := ShaderMaterial.new()
	stone.shader = preload("res://world/yard_stone.gdshader")
	stone.set_shader_parameter("rock",load("res://world/materials/rock023_alb_ht.webp"))
	stone.set_shader_parameter("soil",load("res://world/materials/ground037_alb_ht.webp"))
	land.material_override = stone
	land.layers |= Visuals.BOUNCED
	return land


# Split the merged lump mesh into one box per lump.
static func lumps(source: Mesh) -> Array:
	var found := []
	for surface in source.get_surface_count():
		var arrays := source.surface_get_arrays(surface)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var link := {}
		var root := func(key):
			while link[key]!=key:
				link[key] = link[link[key]]
				key = link[key]
			return key
		var keys := []
		for p in points:
			var key := p.snappedf(.01)
			keys.append(key)
			if not link.has(key):
				link[key] = key
		for i in range(0,index.size(),3):
			for j in [1,2]:
				link[root.call(keys[index[i+j]])] = root.call(keys[index[i]])
		var boxes := {}
		for key in link:
			var top = root.call(key)
			boxes[top] = boxes[top].expand(key) if boxes.has(top) else AABB(key,Vector3.ZERO)
		found.append_array(boxes.values())
	return found


# Bunchgrass and sage, kept off the rails, the turntable and the containers.
static func brush(rails: Mesh, stacks: Array) -> Array:
	var taken := {}
	for p in rails.get_faces():
		taken[Vector2i(floori(p.x),floori(p.z))] = true
	var dice := RandomNumberGenerator.new()
	dice.seed = 5686
	var clump := FastNoiseLite.new()
	clump.seed = 9
	clump.frequency = .045
	var spots := [[],[]]
	var tries := 0
	while spots[0].size()+spots[1].size()<620 and tries<9000:
		tries += 1
		var at := Vector2(dice.randf_range(-74,74),dice.randf_range(-58,74))
		if at.length()<17 or clump.get_noise_2dv(at)<dice.randf_range(-.18,.34) or (at.y<-9 and absf(at.x)<31 and at.y>-36):
			continue
		var clear := true
		for x in [-1,0,1]:
			for y in [-1,0,1]:
				clear = clear and not taken.has(Vector2i(floori(at.x)+x,floori(at.y)+y))
		for row in stacks:
			clear = clear and Rect2(row[0],row[1],0,0).grow_individual(2 if row[2] else 3.8,3.8 if row[2] else 2,2 if row[2] else 3.8,3.8 if row[2] else 2).has_point(at)==false
		if clear and at.distance_to(Vector2(8,14))>3 and at.distance_to(Vector2(13,14.4))>4.5:
			spots[0 if dice.randf()<.74 else 1].append(Transform3D(Basis(Vector3.UP,dice.randf()*TAU).scaled(Vector3.ONE*dice.randf_range(.6,1.35)),Vector3(at.x,-.02,at.y)))
	var patches := []
	for kind in 2:
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.mesh = tuft(dice) if kind==0 else sage(dice)
		many.instance_count = spots[kind].size()
		for i in spots[kind].size():
			many.set_instance_transform(i,spots[kind][i])
		var node := MultiMeshInstance3D.new()
		node.name = ["Bunchgrass","Sage"][kind]
		node.multimesh = many
		var paint := ShaderMaterial.new()
		paint.shader = preload("res://world/yard_brush.gdshader")
		node.material_override = paint
		node.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		patches.append(node)
	return patches


# One bent blade in two pieces, dark at the root.
static func blade(tool: SurfaceTool, root: Vector3, way: Vector3, tall: float, wide: float, bend: float, ink: Color) -> void:
	var side := way.cross(Vector3.UP).normalized()*wide
	var mid := root+Vector3.UP*tall*.58+way*bend*.34
	var tip := root+Vector3.UP*tall*(1-bend*.4)+way*bend
	var out := (way*.45+Vector3.UP).normalized()
	for row in [[root-side,.0],[root+side,.0],[mid+side*.8,.55],[root-side,.0],[mid+side*.8,.55],[mid-side*.8,.55],[mid-side*.8,.55],[mid+side*.8,.55],[tip,1.0]]:
		tool.set_color(ink.darkened(.62*(1-row[1])))
		tool.set_uv(Vector2(0,row[1]))
		tool.set_normal(out)
		tool.add_vertex(row[0])


static func tuft(dice: RandomNumberGenerator) -> Mesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 64:
		var a := dice.randf()*TAU
		var way := Vector3(cos(a),0,sin(a))
		var tone := Color("a98f55").lerp(Color("7d6a3f"),dice.randf()).lerp(Color("c9b27a"),dice.randf()*.4)
		blade(tool,way*dice.randf_range(.0,.09),way,dice.randf_range(.24,.58),dice.randf_range(.004,.0075),dice.randf_range(.06,.34),tone)
	return tool.commit()


static func sage(dice: RandomNumberGenerator) -> Mesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 26:
		var a := dice.randf()*TAU
		var way := Vector3(cos(a),0,sin(a))
		var reach := dice.randf_range(.12,.46)
		var tall := dice.randf_range(.30,.66)*(1-reach*.5)
		blade(tool,way*.03,way,tall,.007,reach,Color("54432f"))
		# Leaves crowd the outer half of each twig.
		for j in 13:
			var t := dice.randf_range(.42,1.0)
			var at := Vector3.UP*tall*t*(1-reach*.25*t)+way*reach*t*t+Vector3(dice.randfn(0,.035),dice.randfn(0,.03),dice.randfn(0,.035))
			var b := dice.randf()*TAU
			var tone := Color("7d8064").lerp(Color("5a5c40"),dice.randf()).lerp(Color("a39c78"),dice.randf()*.45)
			blade(tool,at,Vector3(cos(b),0,sin(b)),dice.randf_range(.04,.085),.009,.03,tone.lightened(.12))
	return tool.commit()
