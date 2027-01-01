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
	for x in 200:
		for y in 200:
			sum += image.get_pixel(image.get_width()/2-100+x,image.get_height()/2-100+y)
	return sum/40000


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


func wait(n: int) -> void:
	for i in n:
		await process_frame


func say(label: String) -> void:
	print("LAB %s %s" % [label,middle(await shot())])


func run() -> void:
	var set := await lab(Vector3.ZERO)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(.2,.3,.6)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.WHITE
	env.ambient_light_energy = .3
	var world := WorldEnvironment.new()
	world.environment = env
	root.add_child(world)
	for source in [Environment.REFLECTION_SOURCE_BG,Environment.REFLECTION_SOURCE_DISABLED]:
		env.reflected_light_source = source
		await wait(5)
		await say("empty reflected=%d none" % source)
		for inside in [false,true]:
			for ambient in [ReflectionProbe.AMBIENT_DISABLED,ReflectionProbe.AMBIENT_ENVIRONMENT,ReflectionProbe.AMBIENT_COLOR]:
				var one := ReflectionProbe.new()
				one.size = Vector3(8,8,12)
				one.cull_mask = 3
				one.interior = inside
				one.ambient_mode = ambient
				one.ambient_color = Color.BLACK
				set[0].add_child(one)
				await wait(80)
				await say("empty reflected=%d interior=%s ambient_mode=%d" % [source,inside,ambient])
				one.free()
				await wait(5)
	quit(0)
