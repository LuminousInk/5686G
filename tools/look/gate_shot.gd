extends SceneTree
# Pictures of the Stockyards gate from one camera, with the new look off and then on.
# godot --path src --rendering-method forward_plus|gl_compatibility -s ../tools/look/gate_shot.gd   (OUT=folder, VIEWS=gate,wall,post, NATIVE=1)
const Look = preload("res://world/look/gate_look.gd")
const VIEWS := {
	"gate":[Vector3(-2611,-9.7,-5898),Vector3(-2614,-5.7,-5923),45.],
	"wall":[Vector3(-2625.5,-10.8,-5917),Vector3(-2633,-9.6,-5927),60.],
	"post":[Vector3(-2620.5,-10.9,-5905),Vector3(-2628,-10.9,-5923),60.],
	"street":[Vector3(-2614,-10.6,-5932),Vector3(-2612,-9.6,-5960),65.]}
var camera := Camera3D.new()
var out := ""
var world


func _initialize() -> void:
	run.call_deferred()


func frames(n: int) -> void:
	for i in n:
		await process_frame
	await RenderingServer.frame_post_draw


func shoot(tag: String) -> void:
	var views := OS.get_environment("VIEWS")
	for id: String in (VIEWS.keys() if views.is_empty() else Array(views.split(","))):
		camera.position = VIEWS[id][0]
		camera.look_at(VIEWS[id][1])
		camera.fov = VIEWS[id][2]
		await frames(6 if Picture.simple() else 40)
		root.get_texture().get_image().save_png("%s/%s_%s_%s.png" % [out,id,"phone" if Picture.simple() else "desktop",tag])
		print("SHOT ",id," ",tag," draws ",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)," tris ",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)," video MB ",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)/1048576)


# The publishers share one frame's allowance, so tick them by hand with the travel allowance.
func settle() -> void:
	world.budget.travel = true
	for tick in 10000:
		if not world.cities.busy() and not world.sectors.busy():
			break
		world.cities._process(.016)
		world.sectors._process(.016)
		OS.delay_msec(1)
	world.budget.travel = false


func run() -> void:
	out = OS.get_environment("OUT")
	if out.is_empty():
		out = OS.get_user_data_dir()
	DirAccess.make_dir_recursive_absolute(out)
	Look.on = false
	var zone = load("res://main.tscn").instantiate()
	root.add_child(zone)
	await frames(3)
	var game = zone.get_node("Game")
	world = game.corridor
	Picture.apply(game,int(OS.get_environment("LEVEL")) if OS.has_environment("LEVEL") else (1 if Picture.simple() else 2))
	zone.get_node("Player").process_mode = Node.PROCESS_MODE_DISABLED
	zone.get_node("Player/Eyes/WeaponView").visible = false
	for layer in root.find_children("*","CanvasLayer",true,false):
		layer.visible = false
	root.add_child(camera)
	camera.make_current()
	if OS.get_environment("NATIVE")=="1":
		# Full-size frames instead of the game's default FSR 2 at 70%.
		zone.garden.apply_quality(false)
	world.set_physics_process(false)
	var at: Vector3 = VIEWS.gate[0]
	camera.position = at
	camera.look_at(VIEWS.gate[1])
	game.player.position = at
	world.refresh(at)
	world.terrain.set_camera(camera)
	await settle()
	print("SHOT settled ",Time.get_ticks_msec())
	for i in 40:
		world.director.update(at,5.)
	await shoot("before")
	Look.on = true
	world.budget.travel = true
	for i in 2000:
		world.look.update(at)
		if world.look.dressed:
			break
		await physics_frame
	print("SHOT look on ",world.look.inside," grass ",world.look.cards.size()," stones ",world.look.stones.size()," ",Time.get_ticks_msec())
	await shoot("after")
	quit()
