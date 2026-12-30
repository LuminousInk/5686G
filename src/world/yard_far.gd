class_name YardFar
extends RefCounted

# What lies beyond the last track: mesquite flats thinning into a tree line, the pole line walking out to town,
# a town water tower and a grain elevator. All of it is scenery, set on the surveyed ground.
const Landscape = preload("res://private_preview/owner_landscape_resources.gd")
const POLE := "res://archive/temple/power_pole.gltf"
static var paint: ShaderMaterial


# Crossed cards standing for one plant each: [foot, width in metres, atlas cell, warmth].
static func stand(rows: Array, dice: RandomNumberGenerator) -> MultiMeshInstance3D:
	if paint==null:
		paint = ShaderMaterial.new()
		paint.shader = preload("res://world/yard_scrub.gdshader")
		paint.set_shader_parameter("cards",Landscape.load_texture(YardPlants.ROOT+"scrub_cards.webp"))
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for a in [0.0,PI*.5]:
		var way := Vector3(cos(a),0,sin(a))*.5
		for p in [[-1,0],[1,0],[1,1],[-1,0],[1,1],[-1,1]]:
			tool.set_uv(Vector2(p[0]*.5+.5,1-p[1]))
			tool.set_normal(Vector3.UP)
			tool.add_vertex(way*p[0]+Vector3.UP*p[1])
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_custom_data = true
	batch.mesh = tool.commit()
	batch.instance_count = rows.size()
	for i in rows.size():
		var wide: float = rows[i][1]
		batch.set_instance_transform(i,Transform3D(Basis(Vector3.UP,dice.randf()*TAU).scaled(Vector3(wide,wide*dice.randf_range(.85,1.1),wide)),rows[i][0]))
		batch.set_instance_custom_data(i,Color(rows[i][2],rows[i][3],0,0))
	var view := MultiMeshInstance3D.new()
	view.multimesh = batch
	view.material_override = paint
	view.layers |= Visuals.BOUNCED
	view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	view.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	return view


static func build(root: Node3D, game) -> void:
	var ground := func(x: float, z: float) -> float:
		return game.corridor.relief.ground(x+game.corridor.relief.depot.x,z+game.corridor.relief.depot.z)
	var lines: Array = preload("res://world/yard_earthwork.gd").segments(game)
	var dice := RandomNumberGenerator.new()
	dice.seed = 1881
	var clump := FastNoiseLite.new()
	clump.seed = 31
	clump.frequency = .011
	# Four quarters, so half of it is always behind the viewer.
	var quarters := [[],[],[],[]]
	for i in 5200:
		var a := dice.randf()*TAU
		var r := lerpf(96,640,pow(dice.randf(),1.35))
		var at := Vector2(cos(a),sin(a))*r
		var thick := clump.get_noise_2dv(at)
		if thick<dice.randf_range(-.34,.30)-r*.0005 or near(lines,at):
			continue
		var tree := thick>.10 and r>170 and dice.randf()<.34
		var wide := dice.randf_range(5.5,9.0) if tree else dice.randf_range(1.6,4.6)
		quarters[int(a/(PI*.5))%4].append([Vector3(at.x,ground.call(at.x,at.y)-.12,at.y),wide,(6 if dice.randf()<.5 else 7) if tree else dice.randi()%6,dice.randf()])
	for rows in quarters:
		if rows:
			var view := stand(rows,dice)
			view.name = "Flats"
			root.add_child(view)
	poles(root,ground)
	skyline(root,ground)


static func near(lines: Array, at: Vector2) -> bool:
	if maxf(absf(at.x),absf(at.y))>136:
		return false
	for seg in lines:
		if at.distance_squared_to(Geometry2D.get_closest_point_to_segment(at,seg[0],seg[1]))<64:
			return true
	return false


# One pole mesh, many posts, and wires that sag between them.
static func poles(root: Node3D, ground: Callable) -> void:
	if not ResourceLoader.exists(POLE,"PackedScene"):
		return
	var stock := (load(POLE) as PackedScene).instantiate()
	var source := stock.find_children("*","MeshInstance3D",true,false)[0] as MeshInstance3D
	var way := Vector2(-.34,.94).normalized()
	# The model carries its real size on the nodes above the mesh.
	var stature := Transform3D()
	var up: Node = source
	while up is Node3D:
		stature = up.transform*stature
		up = up.get_parent()
	# However it was modelled, a line pole stands about ten metres.
	stature = stature.scaled(Vector3.ONE*(10.0/maxf((stature*source.mesh.get_aabb()).size.y,.01)))
	var spots: Array[Vector3] = []
	for i in 15:
		var at := Vector2(30,74)+way*i*44.0
		spots.append(Vector3(at.x,ground.call(at.x,at.y)-.2,at.y))
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = source.mesh
	batch.instance_count = spots.size()
	var turn := Basis(Vector3.UP,atan2(way.x,way.y))
	for i in spots.size():
		batch.set_instance_transform(i,Transform3D(turn,spots[i])*stature)
	var view := MultiMeshInstance3D.new()
	view.name = "PoleLine"
	view.multimesh = batch
	view.layers |= Visuals.BOUNCED
	view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(view)
	var high := (stature*source.mesh.get_aabb()).end.y-.55
	stock.free()
	var wire := SurfaceTool.new()
	wire.begin(Mesh.PRIMITIVE_LINES)
	for i in spots.size()-1:
		for side in [-.95,.0,.95]:
			var last := Vector3.INF
			for s in 11:
				var t := s/10.0
				var p: Vector3 = spots[i].lerp(spots[i+1],t)+turn.x*side+Vector3.UP*(high-1.5*4*t*(1-t))
				if last.is_finite():
					wire.add_vertex(last)
					wire.add_vertex(p)
				last = p
	var strung := MeshInstance3D.new()
	strung.name = "Wires"
	strung.mesh = wire.commit()
	var dark := StandardMaterial3D.new()
	dark.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dark.albedo_color = Color(.10,.10,.10,.65)
	dark.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	# Gone before the posts are too thin to see, or the wire hangs from nothing.
	dark.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
	dark.distance_fade_min_distance = 130
	dark.distance_fade_max_distance = 60
	strung.material_override = dark
	strung.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(strung)


static func skyline(root: Node3D, ground: Callable) -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var silver := Color(.42,.42,.40)
	var chalk := Color(.46,.42,.36)
	var rust := Color(.23,.15,.11)
	var foot := func(x: float, z: float) -> Vector3: return Vector3(x,ground.call(x,z)-1.0,z)
	# The town tank, on six legs with a stand pipe.
	var tank: Vector3 = foot.call(-250,545)
	turned(tool,tank,[[0,30],[3.6,30.6],[6.2,33],[6.6,36.5],[6.2,40],[3.4,43.2],[0,44.6]],24,silver)
	turned(tool,tank,[[.7,0],[.7,31]],10,rust)
	turned(tool,tank,[[7.3,35.9],[7.3,36.2]],24,rust)
	for i in 6:
		var a := TAU*i/6
		beam(tool,tank+Vector3(cos(a)*8.6,0,sin(a)*8.6),tank+Vector3(cos(a)*6.0,34,sin(a)*6.0),.26,rust)
		for y in [10.0,21.0]:
			var b := a+TAU/6
			var w: float = lerpf(8.6,6.0,y/34)
			beam(tool,tank+Vector3(cos(a)*w,y,sin(a)*w),tank+Vector3(cos(b)*w,y,sin(b)*w),.12,rust)
	# A concrete grain elevator with its head house, and the sheds at its feet.
	var silo: Vector3 = foot.call(210,600)
	for i in 5:
		for j in 2:
			turned(tool,silo+Vector3(i*8.0,0,j*8.0),[[4.05,0],[4.05,31],[0,31.2]],18,chalk*(.93+.05*((i+j)%3)))
	block(tool,silo+Vector3(15,35,4),Vector3(36,8,7),chalk*.92)
	block(tool,silo+Vector3(-7,22,4),Vector3(7,46,9),chalk)
	for row in [[-60,20,34,7,14],[62,-14,48,8,20],[118,30,26,6,16],[-118,44,30,6,18]]:
		var shed: Vector3 = foot.call(silo.x+row[0],silo.z+row[1])
		block(tool,shed+Vector3.UP*row[3]*.5,Vector3(row[2],row[3],row[4]),[rust,silver*.8][absi(row[0])%2])
	tool.generate_normals()
	var view := MeshInstance3D.new()
	view.name = "Skyline"
	view.mesh = tool.commit()
	var skin := StandardMaterial3D.new()
	skin.vertex_color_use_as_albedo = true
	skin.roughness = .9
	skin.cull_mode = BaseMaterial3D.CULL_DISABLED
	view.material_override = skin
	view.layers |= Visuals.BOUNCED
	view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	view.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	root.add_child(view)


static func turned(tool: SurfaceTool, at: Vector3, shape: Array, sides: int, tone: Color) -> void:
	tool.set_color(tone)
	tool.set_smooth_group(1)
	for i in sides:
		var a := Vector3(cos(TAU*i/sides),0,sin(TAU*i/sides))
		var b := Vector3(cos(TAU*(i+1)/sides),0,sin(TAU*(i+1)/sides))
		for r in shape.size()-1:
			var low: Vector3 = Vector3.UP*shape[r][1]
			var top: Vector3 = Vector3.UP*shape[r+1][1]
			for p in [a*shape[r][0]+low,b*shape[r+1][0]+top,b*shape[r][0]+low,a*shape[r][0]+low,a*shape[r+1][0]+top,b*shape[r+1][0]+top]:
				tool.add_vertex(at+p)


static func beam(tool: SurfaceTool, from: Vector3, to: Vector3, thick: float, tone: Color) -> void:
	var box := BoxMesh.new()
	box.size = Vector3(thick,thick,from.distance_to(to))
	laid(tool,box,Transform3D(Basis.looking_at(to-from,Vector3.UP if absf((to-from).normalized().y)<.98 else Vector3.RIGHT),(from+to)*.5),tone)


static func block(tool: SurfaceTool, at: Vector3, size: Vector3, tone: Color) -> void:
	var box := BoxMesh.new()
	box.size = size
	laid(tool,box,Transform3D(Basis(),at),tone)


static func laid(tool: SurfaceTool, box: BoxMesh, spot: Transform3D, tone: Color) -> void:
	tool.set_color(tone)
	tool.set_smooth_group(-1)
	var data := box.surface_get_arrays(0)
	for i in data[Mesh.ARRAY_INDEX]:
		tool.add_vertex(spot*data[Mesh.ARRAY_VERTEX][i])
