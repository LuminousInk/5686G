# The same numbered cameras on any build, for putting two versions of a place side by side.
#   LIST=<repo>/tools/compare/cameras.json ONLY=01,02 OUT=<an absolute folder outside the repo> \
#     godot --path src --resolution 1280x720 -s <repo>/tools/compare/cameras.gd
# ONLY is needed. Nothing is saved into the project, and it changes nothing in it.
extends SceneTree
var zone
var game
var world
var look
var camera := Camera3D.new()
func _initialize() -> void:
	run.call_deferred()
func settle() -> void:
	world.budget.travel = true
	for tick in 10000:
		if not world.cities.busy() and not world.sectors.busy(): break
		world.cities._process(.016)
		world.sectors._process(.016)
		OS.delay_msec(1)
	world.budget.travel = false
func run() -> void:
	RenderingServer.render_loop_enabled = false
	var out := OS.get_environment("OUT")
	DirAccess.make_dir_recursive_absolute(out)
	zone = load("res://main.tscn").instantiate()
	root.add_child(zone)
	for i in 400:
		await process_frame
		if i>3 and zone.has_node("Game") and zone.get_node("Game").corridor: break
	game = zone.get_node("Game")
	world = game.corridor
	look = world.look if "look" in world else null
	ProjectSettings.set_setting("lone_star/look/watch",false)
	Picture.apply(game,2)
	zone.get_node("Player").process_mode = Node.PROCESS_MODE_DISABLED
	zone.get_node("Player/Eyes/WeaponView").visible = false
	for layer in root.find_children("*","CanvasLayer",true,false): layer.visible = false
	root.add_child(camera); camera.make_current()
	world.set_physics_process(false)
	if is_instance_valid(game.front):
		game.front.tuned = true; game.front.level = 2; game.front.apply()
	var only := OS.get_environment("ONLY").split(",")
	for s: Dictionary in JSON.parse_string(FileAccess.get_file_as_string(OS.get_environment("LIST"))):
		if not s.no in only: continue
		var from := Vector3(s.from[0],s.from[1],s.from[2])
		var to := Vector3(s.to[0],s.to[1],s.to[2])
		if s.has("north"):
			var a: Vector3 = world.roads[0].at_north(s.north); var b: Vector3 = world.roads[0].at_north(s.north+40.)
			from = a+world.position; from.y = world.relief.grade(a.x,a.z)+2.1
			to = b+world.position; to.y = from.y-.6
		if s.has("stop"):
			for w: Dictionary in world.stops:
				if w.caption==s.stop:
					var base: Vector3 = Vector3(w.x,world.relief.grade(w.x,w.z),w.z)+world.position
					var turn := Basis(Vector3.UP,w.yaw)
					from = base+turn*Vector3(16,3.2,24); to = base+Vector3(0,2.2,0)
		var at := to if not s.has("north") else from
		game.player.position = at
		world.refresh(at)
		if is_instance_valid(world.terrain): world.terrain.set_camera(camera)
		paused = false
		await settle()
		camera.position = from; camera.look_at(to); camera.fov = s.fov
		var day = world.daylight
		var mark: Array = Hours.LOOKS[s.hour] if s.has("hour") else []
		var ramp: GradientTexture1D
		if mark:
			ramp = GradientTexture1D.new(); ramp.gradient = Gradient.new(); ramp.gradient.add_point(.065,Color.BLACK); ramp.gradient.add_point(.27,Color.BLACK); ramp.width = 128
			ramp.gradient.set_color(0,mark[2]); ramp.gradient.set_color(1,mark[2].lerp(mark[3],.065)); ramp.gradient.set_color(2,mark[2].lerp(mark[3],.27)); ramp.gradient.set_color(3,mark[3])
			day.current_time = mark[9]; day.ambient_energy = lerpf(.66,.5,mark[8])
			for child in day.get_children():
				if child is MeshInstance3D and child.material_override is ShaderMaterial and child.extra_cull_margin>9000: child.visible = mark[8]<.6
		elif day: day.current_time = 16.4
		var beam: SpotLight3D
		if s.has("beam"):
			beam = SpotLight3D.new(); beam.light_color = Color("ffe9c8"); beam.light_energy = 24.; beam.spot_range = 75.; beam.spot_attenuation = .7; beam.spot_angle = 33.
			root.add_child(beam); beam.global_transform = camera.global_transform.translated_local(Vector3(0,-1.1,-2.7))
		for k in 420:
			if look: look.update(at)
			if mark:
				var e: Environment = day.environment
				e.adjustment_enabled = true; e.adjustment_brightness = mark[0]; e.adjustment_saturation = mark[1]; e.adjustment_color_correction = ramp
			await physics_frame
		RenderingServer.render_loop_enabled = true
		for k in 20: await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(out+"/"+s.no+".png")
		RenderingServer.render_loop_enabled = false
		print("SHOT ",s.no," ",s.name," by ",look.by if look else "-")
		if beam: beam.queue_free()
	quit()
