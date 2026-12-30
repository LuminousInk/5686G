class_name YardLot
extends RefCounted

# The staff car park behind Shed 9, full of what never drove home, and the works road that goes round the back of the
# roundhouse to Temple. The wrecks, the junk and the line of the road are in content/buildings/plots.json.
const ROOT := "res://archive/%s"
const TAR := .045
const HALF := 3.4
const TAR_TONE := Color("9a9186")
const BAY := 2.9
# What a wreck blocks: half width, height, half length.
const SOLID := {"wreck_sedan":Vector3(.95,1.45,2.28),"wreck_jeep":Vector3(.94,1.7,1.97),"covered_car":Vector3(.88,1.4,2.15)}


static func raise(heap: Node3D, game, lot: Dictionary) -> void:
	pave(heap,game,lot)
	road(heap,game,lot)
	for row in lot.wrecks:
		var model := Visuals.mount(heap,{"mesh_path":ROOT % row[0]})
		if not model:
			continue
		var id := str(row[0]).get_file().get_basename()
		var half: Vector3 = SOLID[id]
		var spin := Basis(Vector3.UP,deg_to_rad(row[3]))
		var y := land(game,row[1],row[2])+TAR
		# A fifth number lies it on its roof.
		var over: bool = row.size()>4
		model.transform = Transform3D(spin*Basis(Vector3.BACK,PI+.09),Vector3(row[1],y+half.y-.06,row[2])) if over else Transform3D(spin*Basis(Vector3.BACK,sin(row[1]*7.0)*.035),Vector3(row[1],y-(.24 if id=="wreck_jeep" else .05),row[2]))
		YardMoves.box(heap,Vector3(row[1],y+half.y*.5,row[2]),half*Vector3(2,1,2),row[3])
	for row in lot.junk:
		var model := Visuals.mount(heap,{"mesh_path":ROOT % (row[0]+".gltf")})
		if not model:
			continue
		var box := AABB()
		for mesh in model.find_children("*","MeshInstance3D",true,false):
			box = box.merge(mesh.get_aabb())
		var flat: bool = row[0]=="yard/tyre"
		model.position = Vector3(row[1],land(game,row[1],row[2])+TAR+(.085 if flat else 0.0),row[2])
		model.rotation_degrees = Vector3(90 if flat else 0,row[3],0)
		if not flat and box.size.y>.6:
			YardMoves.box(heap,model.position+Vector3.UP*box.size.y*.5,box.size,row[3])


static func land(game, x: float, z: float) -> float:
	if absf(x)<88 and absf(z)<88:
		return 0
	return game.corridor.relief.grade(x-game.corridor.position.x,z-game.corridor.position.z)


# Whether ground belongs to the lot or its road, so nothing grows there.
static func covers(plan: Dictionary, at: Vector2, spare := 0.0) -> bool:
	if not plan.yard.has("lot"):
		return false
	var lot: Dictionary = plan.yard.lot
	var here := (at-Vector2(lot.at[0],lot.at[1])).rotated(deg_to_rad(lot.yaw))
	if absf(here.x)<lot.size[0]*.5+spare and absf(here.y)<lot.size[1]*.5+spare:
		return true
	for i in lot.road.size()-1:
		var a := Vector2(lot.road[i][0],lot.road[i][1])
		var b := Vector2(lot.road[i+1][0],lot.road[i+1][1])
		if at.distance_to(Geometry2D.get_closest_point_to_segment(at,a,b))<HALF+1.2+spare:
			return true
	return false


# One slab of old asphalt with a crumbled edge, and what is left of the bays painted on it.
static func pave(heap: Node3D, game, lot: Dictionary) -> void:
	var spot := Transform3D(Basis(Vector3.UP,deg_to_rad(lot.yaw)),Vector3(lot.at[0],0,lot.at[1]))
	var wide: float = lot.size[0]
	var deep: float = lot.size[1]
	var dice := RandomNumberGenerator.new()
	dice.seed = 309
	var rim := []
	for side in 4:
		var long := wide if side%2==0 else deep
		for n in int(long):
			var along := n+dice.randf_range(-.3,.3)-long*.5
			var bite := dice.randf_range(-.55,.12)
			rim.append(([Vector2(along,-deep*.5-bite),Vector2(wide*.5+bite,along),Vector2(-along,deep*.5+bite),Vector2(-wide*.5-bite,-along)] as Array)[side])
	var slab := SurfaceTool.new()
	slab.begin(Mesh.PRIMITIVE_TRIANGLES)
	slab.set_normal(Vector3.UP)
	for i in rim.size():
		var a: Vector2 = rim[i]
		var b: Vector2 = rim[(i+1)%rim.size()]
		for p: Vector2 in [Vector2.ZERO,a,b]:
			slab.add_vertex(spot*Vector3(p.x,TAR,p.y))
	var tar := StandardMaterial3D.new()
	tar.albedo_texture = preload("res://rendering/materials/concrete_color.png")
	tar.albedo_color = Color(.62,.58,.54)
	tar.normal_enabled = true
	tar.normal_texture = preload("res://rendering/materials/concrete_normal.png")
	tar.uv1_triplanar = true
	tar.uv1_world_triplanar = true
	tar.uv1_scale = Vector3.ONE*.22
	tar.roughness = .97
	tar.metallic_specular = .15
	tar.cull_mode = BaseMaterial3D.CULL_DISABLED
	show(heap,slab,tar,"Lot")
	var lines := SurfaceTool.new()
	lines.begin(Mesh.PRIMITIVE_TRIANGLES)
	lines.set_normal(Vector3.UP)
	for row in [-1.0,1.0]:
		var x := -wide*.5+1.4
		while x<wide*.5-1.0:
			# Worn through in places.
			var z := deep*.5-.7
			while z>deep*.5-5.4:
				var run := dice.randf_range(.5,1.6)
				if dice.randf()>.28:
					for p in [[-.06,z],[.06,z],[.06,z-run],[-.06,z],[.06,z-run],[-.06,z-run]]:
						lines.add_vertex(spot*Vector3(x+p[0],TAR+.006,p[1]*row))
				z -= run+dice.randf_range(.05,.3)
			x += BAY
	var chalk := StandardMaterial3D.new()
	chalk.albedo_color = Color("a89a7c")
	chalk.roughness = 1.0
	chalk.cull_mode = BaseMaterial3D.CULL_DISABLED
	show(heap,lines,chalk,"Bays")


static func road(heap: Node3D, game, lot: Dictionary) -> void:
	var way := Curve3D.new()
	var line: Array = lot.road
	for i in line.size():
		var p := Vector3(line[i][0],0,line[i][1])
		var before := Vector3(line[maxi(i-1,0)][0],0,line[maxi(i-1,0)][1])
		var after := Vector3(line[mini(i+1,line.size()-1)][0],0,line[mini(i+1,line.size()-1)][1])
		var lean := (after-before)*.17
		way.add_point(p,-lean,lean)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var length := way.get_baked_length()
	var last := []
	for n in int(length/2)+1:
		var at := minf(n*2.0,length)
		var here := way.sample_baked(at)
		var side := (way.sample_baked(minf(at+.5,length))-way.sample_baked(maxf(at-.5,0))).normalized().cross(Vector3.UP)
		var row := []
		for k: float in [-1.0,-.5,0.0,.5,1.0]:
			var p := here+side*k*HALF
			p.y = land(game,p.x,p.z)+TAR+.012
			row.append([p,Vector2(k*HALF,at)])
		if last:
			for k in 4:
				for c in [last[k],last[k+1],row[k],row[k],last[k+1],row[k+1]]:
					tool.set_normal(Vector3.UP)
					tool.set_color(TAR_TONE)
					tool.set_uv(c[1])
					tool.add_vertex(c[0])
		last = row
	var tar := ShaderMaterial.new()
	tar.shader = preload("res://world/pavement.gdshader")
	tar.set_shader_parameter("road_radius",HALF)
	tar.set_shader_parameter("wear",preload("res://world/materials/wash.png"))
	tar.set_shader_parameter("normal_tex",preload("res://rendering/materials/soil_normal.png"))
	show(heap,tool,tar,"WorksRoad")


static func show(heap: Node3D, tool: SurfaceTool, paint: Material, id: String) -> void:
	var view := MeshInstance3D.new()
	view.name = id
	view.mesh = tool.commit()
	view.material_override = paint
	view.layers |= Visuals.BOUNCED
	view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	heap.add_child(view)
