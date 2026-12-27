extends RefCounted

# The steel skid rails, side steps and brush guard move with the chassis.
# Use local-space material coordinates so the surface moves with the car.
const Kit = preload("res://world/civic.gd")
const IRON := "47403b"
const BLACK := "201f20"
const MOSS := "45565c"
const BRASS := "9c7542"
static var finish: ShaderMaterial
static var fabric: StandardMaterial3D


static func bar(kit,a: Vector3,b: Vector3,r: float,tint: String) -> void:
	var axis := b-a
	var basis := Basis(Quaternion(Vector3.UP,axis.normalized()))
	kit.place("drum",(a+b)*.5,Vector3(r*2.,axis.length(),r*2.),tint,basis)


static func frame(root: Node3D) -> void:
	var kit := Kit.new()
	kit.place("steel",Vector3(0.,-.128,-.021),Vector3(1.16,.18,3.13),BLACK)
	for sign_x: float in [-1.,1.]:
		kit.place("steel",Vector3(sign_x*.526,-.131,0.),Vector3(.092,.18,3.52),IRON)
		for sign_z: float in [-1.,1.]:
			# A pair of boxed control arms behind each hub.
			var hub := Vector3(sign_x*.845,-.167,sign_z*1.28)
			for offset: float in [-.17,.17]:
				bar(kit,Vector3(sign_x*.49,-.081,hub.z+offset),hub,.047,IRON)
			bar(kit,Vector3(.65*sign_x,.12,hub.z),hub,.066,BLACK)
		for i in 5:
			kit.place("steel",Vector3(sign_x*.843,-.125,(i-2)*.337),Vector3(.29,.042,.062),IRON)
		for level in 2:
			var x := sign_x*(.967-level*.12)
			bar(kit,Vector3(x,-.111,-.755),Vector3(x,-.111,.723),.033,BLACK)
		var bottom := Vector3(.427*sign_x,-.156,1.732)
		var elbow := Vector3(sign_x*.461,.006,2.038)
		var high := Vector3(sign_x*.461,.413,2.019)
		bar(kit,bottom,elbow,.041,IRON)
		bar(kit,elbow,high,.039,IRON)
		bar(kit,high,Vector3(sign_x*.389,.504,1.979),.039,IRON)
		for height: float in [.083,.25]:
			bar(kit,Vector3(sign_x*.461,height,2.038),
				Vector3(sign_x*.84,height,1.913),.026,IRON)
		# Low tail lamps clear the barrel and rear loading flap.
		kit.place("steel",Vector3(sign_x*.706,.094,-2.226),Vector3(.202,.1,.064),BLACK)
		kit.place("lamp",Vector3(sign_x*.706,.094,-2.261),Vector3(.16,.062,.019),"7b2317")
		for x: float in [.217,.296]:
			kit.place("round",Vector3(sign_x*x,.166,2.084),Vector3.ONE*.027,BRASS)
	bar(kit,Vector3(-.4,.504,1.98),Vector3(.4,.504,1.98),.039,IRON)
	bar(kit,Vector3(-.46,.282,2.03),Vector3(.46,.282,2.03),.025,IRON)
	kit.place("steel",Vector3(0.,.12,2.037),Vector3(.91,.14,.074),MOSS)
	for j in 5:
		kit.place("steel",Vector3((j-2)*.14,.147,2.076),Vector3(.08,.032,.018),BLACK)
	publish(kit,root)


static func publish(kit,root: Node3D,soft := false) -> void:
	if not finish:
		finish = preload("res://world/salvage.gd").material().duplicate() as ShaderMaterial
		finish.set_shader_parameter("local_finish",true)
	if soft and not fabric:
		fabric = StandardMaterial3D.new()
		fabric.vertex_color_use_as_albedo = true
		fabric.vertex_color_is_srgb = true
		fabric.normal_enabled = true
		fabric.normal_texture = preload("res://rendering/materials/iron_normal.png")
		fabric.normal_scale = .45
		fabric.metallic = .19
		fabric.roughness = .77
	for style: String in kit.batches:
		var mesh := MultiMesh.new()
		mesh.transform_format = MultiMesh.TRANSFORM_3D
		mesh.use_colors = true
		mesh.mesh = kit.template(style)
		mesh.instance_count = kit.batches[style].size()/16
		mesh.buffer = kit.batches[style]
		var surface := MultiMeshInstance3D.new()
		surface.name = "Coachwork_"+style
		surface.multimesh = mesh
		surface.material_override = kit.material(style) if style in ["beacon","lamp"] else (fabric if soft else finish)
		root.add_child(surface)
