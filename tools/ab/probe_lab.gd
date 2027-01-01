extends SceneTree
# Does a reflection probe show at all here? A chrome ball between red walls,
# first in an empty world, then in the game.
func _initialize() -> void:
	run.call_deferred()


func shot() -> Image:
	for i in 12:
		await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	image.convert(Image.FORMAT_RGB8)
	return image


func middle(image: Image) -> Color:
	var sum := Color(0,0,0)
	for x in 40:
		for y in 40:
			sum += image.get_pixel(image.get_width()/2-20+x,image.get_height()/2-20+y)
	return sum/1600


func lab(at: Vector3) -> Array:
	var holder := Node3D.new()
	root.add_child(holder)
	holder.global_position = at
	for side in [-1,1]:
		var wall := MeshInstance3D.new()
		wall.mesh = BoxMesh.new()
		wall.mesh.size = Vector3(.2,6,10)
		wall.position.x = side*3
		var red := StandardMaterial3D.new()
		red.albedo_color = Color.RED
		red.emission_enabled = true
		red.emission = Color(1,0,0)
		wall.material_override = red
		holder.add_child(wall)
	var ball := MeshInstance3D.new()
	ball.mesh = SphereMesh.new()
	ball.scale = Vector3.ONE*3
	var chrome := StandardMaterial3D.new()
	chrome.metallic = 1
	chrome.roughness = .05
	ball.material_override = chrome
	ball.layers = 4
	holder.add_child(ball)
	var eye := Camera3D.new()
	holder.add_child(eye)
	eye.position = Vector3(0,0,4)
	eye.make_current()
	return [holder,ball]


func probe(holder: Node3D, mode: int) -> ReflectionProbe:
	var one := ReflectionProbe.new()
	one.size = Vector3(8,8,12)
	one.update_mode = mode
	one.cull_mask = 3
	holder.add_child(one)
	return one


func tries(name: String, holder: Node3D) -> void:
	print("LAB %s none %s" % [name,middle(await shot())])
	for mode in [ReflectionProbe.UPDATE_ALWAYS,ReflectionProbe.UPDATE_ONCE]:
		var one := probe(holder,mode)
		for i in 60:
			await process_frame
		print("LAB %s mode=%d %s" % [name,mode,middle(await shot())])
		one.queue_free()


func run() -> void:
	var set := await lab(Vector3.ZERO)
	await tries("empty",set[0])
	set[0].queue_free()
	await process_frame
	var zone = load("res://main.tscn").instantiate()
	root.add_child(zone)
	for i in 5:
		await process_frame
	paused = true
	set = await lab(Vector3(0,40,0))
	await tries("game",set[0])
	zone.lighting.env.ssr_enabled = false
	await tries("game, no screen reflections",set[0])
	zone.lighting.env.sdfgi_enabled = false
	await tries("game, no sdfgi",set[0])
	for world in zone.find_children("*","WorldEnvironment",true,false):
		print("LAB world environment ",world.get_path()," current=",root.get_camera_3d().get_world_3d().environment==world.environment)
	quit(0)
