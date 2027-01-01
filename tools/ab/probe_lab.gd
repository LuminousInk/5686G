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


func wait(n: int) -> void:
	for i in n:
		await process_frame


func say(label: String) -> void:
	print("LAB %s %s" % [label,middle(await shot())])


func run() -> void:
	var zone = load("res://main.tscn").instantiate()
	root.add_child(zone)
	await wait(5)
	var game = zone.get_node("Game")
	var town = game.town
	var at := Vector3(135,town.streets.height(135,83.6)+1.7,83.6)
	game.player.global_position = at+Vector3(-7,0,0)
	zone.get_node("Player").process_mode = Node.PROCESS_MODE_DISABLED
	paused = true
	var set := await lab(at)
	for wall in set[0].get_children():
		if wall is MeshInstance3D and wall!=set[1]:
			wall.free()
	await wait(20)
	await say("street none")
	var one := probe(set[0],ReflectionProbe.UPDATE_ONCE)
	await wait(60)
	await say("plain probe")
	one.box_projection = true
	await wait(30)
	await say("plain, box")
	one.ambient_mode = ReflectionProbe.AMBIENT_DISABLED
	await wait(30)
	await say("plain, box, no ambient")
	one.cull_mask = 2
	await wait(40)
	await say("plain, box, no ambient, still things only")
	one.size = Vector3(40,11,15)
	one.blend_distance = 2.5
	await wait(40)
	await say("plain, street size")
	one.queue_free()
	await wait(10)
	await say("none again")
	var probes = town.get_node("Probes")
	for each in probes.get_children():
		each.visible = true
	await wait(160)
	print("LAB town probes ",probes.get_children().map(func(each): return [each.visible,each.global_position.snappedf(.1),each.intensity,each.max_distance,each.reflection_mask]))
	await say("street probes")
	probes.visible = false
	await wait(10)
	await say("street probes hidden")
	Engine.time_scale = 0
	probes.visible = true
	await wait(160)
	await say("street probes, time held")
	quit(0)
