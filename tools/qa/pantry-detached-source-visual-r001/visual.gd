extends SceneTree
const Kit = preload("res://first_watch/stage/hardware.gd")
const Spawn = preload("res://spawn.gd")
const A = preload("res://baseline.gd")
const B = preload("res://candidate.gd")
var output: String
var camera: Camera3D
var parent: Node3D
var bad := 0
func require(ok: bool, label: String) -> void:
	if not ok:
		bad += 1
		push_error("PANTRY_DETACHED_HOLD "+label)
func _initialize() -> void:
	call_deferred("run")
func make_body(candidate: bool) -> StaticBody3D:
	var spec: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://locker.json"))
	var mesh := BoxMesh.new()
	mesh.size = Vector3(spec.size[0],spec.size[1],spec.size[2])
	var shape := BoxShape3D.new()
	shape.size = mesh.size
	parent.call("spawn","SupplyLocker",Vector3(spec.position[0],spec.position[1],spec.position[2]),mesh,Color(spec.color),shape)
	var body := parent.get_node("SupplyLocker") as StaticBody3D
	var work: Node3D = B.new() if candidate else A.new()
	work.set("k",Kit.new())
	work.call("_locker",body)
	work.free()
	require(body.position==Vector3(-10,.9,-18) and body.get_node("Collider").shape==shape and shape.size==Vector3(1,1.8,.6) and body.get_meta("camp")=="locker","same exact spawned body and shape")
	require(body.get_node("Mesh").visible!=candidate and body.has_node("RationChest"),"actual original mesh visibility and same pivot")
	if candidate:
		var chest:=body.get_node("RationChest")
		var counts: Dictionary={}
		for node in chest.find_children("*","Label3D",true,false):
			counts[node.text]=counts.get(node.text,0)+1
		require(counts=={"A":2,"BIGHORNER":2,"CORN":8,"E":2,"GRITS":8,"JERKY":2,"R":2,"T":2,"W":2},"actual source package text counts")
		require(chest.find_children("BulgedFabric","MeshInstance3D",true,false).size()==4 and chest.has_node("BighornerJerky") and chest.has_node("WaterJerrycan"),"actual sources four sacks, jerky and water")
		var part:=chest.get_node("WaterJerrycan/PressedCan") as MeshInstance3D
		var m:=part.material_override as StandardMaterial3D
		require(m.normal_enabled and m.normal_texture.resource_path=="res://rendering/materials/iron_normal.png" and m.ao_enabled and m.roughness_texture.resource_path=="res://rendering/materials/iron_orm.png","actual authenticated can textures")
	return body
func frame(tag: String) -> void:
	for i in 3:
		await process_frame
		await RenderingServer.frame_post_draw
	var image: Image=root.get_texture().get_image()
	require(image!=null and image.get_size()==Vector2i(1280,720),"actual framebuffer "+tag)
	if image==null:
		return
	var path:=output.path_join(tag+".png")
	require(not FileAccess.file_exists(path) and image.save_png(path)==OK,"fresh actual PNG "+tag)
	print("PANTRY_DETACHED_FRAME ",JSON.stringify({"tag":tag,"sha256":FileAccess.get_sha256(path),"camera":str(camera.global_transform),"fov":camera.fov}))
func views(body: StaticBody3D, suffix: String) -> void:
	for side in [-1.,1.]:
		for distance in [2.3,1.8]:
			var tag:=("front" if side<0 else "back")+("-normal" if distance>2. else "-near")
			camera.position=Vector3(body.position.x,1.65,body.position.z+side*(distance+.3))
			camera.look_at(body.position,Vector3.UP)
			for point in [Vector3(-.5,0,-.33),Vector3(.5,0,.33),Vector3(-.5,2.12,-.33),Vector3(.5,2.12,.33)]:
				var world: Vector3=Vector3(body.position.x,0,body.position.z)+point
				require(not camera.is_position_behind(world) and Rect2(32,24,1216,672).has_point(camera.unproject_position(world)),"full rack/lantern framing "+tag)
			await frame(tag+"-"+suffix)
func run() -> void:
	output=OS.get_environment("PANTRY_RENDER_OUTPUT")
	if DisplayServer.get_name()=="headless" or not DirAccess.dir_exists_absolute(output):
		quit(2)
		return
	root.size=Vector2i(1280,720)
	root.content_scale_mode=Window.CONTENT_SCALE_MODE_DISABLED
	root.msaa_3d=Viewport.MSAA_DISABLED
	parent=Spawn.new()
	root.add_child(parent)
	var env:=WorldEnvironment.new()
	var e:=Environment.new()
	e.background_mode=Environment.BG_COLOR
	e.background_color=Color(.11,.12,.13)
	e.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color=Color(.82,.83,.85)
	e.ambient_light_energy=.75
	e.tonemap_mode=Environment.TONE_MAPPER_LINEAR
	env.environment=e
	root.add_child(env)
	var sun:=DirectionalLight3D.new()
	sun.rotation_degrees=Vector3(-45,-140,0)
	sun.light_energy=.85
	sun.shadow_enabled=false
	root.add_child(sun)
	camera=Camera3D.new()
	root.add_child(camera)
	camera.fov=78.
	camera.current=true
	var body:=make_body(false)
	await views(body,"A")
	await views(body,"AA")
	body.free()
	body=make_body(true)
	await views(body,"B")
	body.free()
	body=make_body(false)
	await views(body,"R")
	body.free()
	parent.free()
	camera.free()
	sun.free()
	env.free()
	print("PANTRY_DETACHED_TERMINAL ",bad)
	quit(0 if bad==0 else 2)
