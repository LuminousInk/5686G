extends SceneTree
# Native graphical witness on the actual imported depot, not a phone GPU claim.
const Hybrid = preload("res://rendering/hybrid.gd")
const Loader = preload("res://runtime_loader.gd")
const SHOTS = preload("res://rendering/bookmarks.gd").SHOTS
var failed := 0
var checked := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	checked += 1
	if not ok:
		failed += 1
	print("MOBILE_DEPOT ", "PASS " if ok else "FAIL ", label)

func key(code: Key) -> void:
	for pressed in [true,false]:
		var event := InputEventKey.new()
		event.keycode=code
		event.physical_keycode=code
		event.pressed=pressed
		root.push_input(event,true)
		await process_frame

func frame() -> Image:
	for i in 5:
		await process_frame
	await RenderingServer.frame_post_draw
	return root.get_texture().get_image()

func coverage(a: Image, b: Image) -> int:
	if a.get_size()!=b.get_size():
		return 0
	var n := 0
	for y in range(0,a.get_height(),4):
		for x in range(0,a.get_width(),4):
			var c := a.get_pixel(x,y)-b.get_pixel(x,y)
			if absf(c.r)+absf(c.g)+absf(c.b)>.06:
				n += 1
	return n

func role_samplers(skin: ShaderMaterial) -> int:
	var n := 0
	for u in skin.shader.get_shader_uniform_list():
		if int(u.type)==TYPE_OBJECT:
			n += 1
	return n

func run() -> void:
	if DisplayServer.get_name()=="headless" or RenderingServer.get_current_rendering_method()!="gl_compatibility":
		check(false,"actual Compatibility display required")
		quit(1)
		return
	var scratch := OS.get_environment("XDG_DATA_HOME").trim_suffix("/")
	if scratch.is_empty() or not ProjectSettings.globalize_path("user://").begins_with(scratch+"/") or FileAccess.file_exists(ConvoyState.SLOT):
		check(false,"fresh isolated campaign required")
		quit(1)
		return
	if change_scene_to_file("res://beta/start.tscn")!=OK:
		check(false,"normal title scene admission")
		quit(1)
		return
	await scene_changed
	var beta = current_scene
	await process_frame
	if not is_instance_valid(beta.startup) or not beta.startup.title.visible:
		check(false,"normal fresh First Watch title")
		quit(1)
		return
	await key(KEY_ENTER)
	var deadline := Time.get_ticks_msec()+180000
	while not (is_instance_valid(beta.game) and is_instance_valid(beta.game.watch) and not beta.menu.loading):
		if Time.get_ticks_msec()>deadline:
			check(false,"normal First Watch startup timed out")
			quit(1)
			return
		await process_frame
	var game = beta.game
	check(is_instance_valid(game.front) and is_instance_valid(game.front.thumbs) and game.player!=null and game.director!=null,"normal fresh First Watch starts with real touch controls")
	for cue in ["Skip treatment","Get up"]:
		if not game.watch.sub.visible or game.watch.sub.cue!=cue:
			check(false,"normal treatment cue "+cue)
			quit(1)
			return
		await key(KEY_ENTER)
	for i in 20:
		await process_frame
	await physics_frame
	var zone: Node3D = game.get_parent()
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(preload("res://content_path.gd").file(Loader.ZONE)))
	var shell: Dictionary = {}
	for id in data.architecture:
		var visual: MeshInstance3D = zone.get_node(id+"/Mesh")
		var body: StaticBody3D = zone.get_node(id)
		var shape: CollisionShape3D = body.get_node_or_null("Collider")
		shell[id] = [visual.mesh,visual.transform,body.transform,shape.shape if shape else null]
	check(shell.size()==14,"all fourteen original shell mesh instances")
	var rig = zone.lighting
	var mobile := Hybrid.new(true)
	check(mobile.compat_rendering() and mobile.direct_mobile and mobile.compat_packs.is_empty() and mobile.compat_terrain.array_cache.is_empty(),"explicit Android direct helper, no array allocations")
	# Same original scene/lighting, same exact production Hybrid.surface dispatch.
	rig.hybrid = mobile
	rig.apply_mode()
	var count := 0
	var sampler_max := 0
	var skipped: Array[String] = []
	var all_ok := true
	for id in shell:
		var body: StaticBody3D = zone.get_node(id)
		var visual: MeshInstance3D = body.get_node("Mesh")
		var shape: CollisionShape3D = body.get_node_or_null("Collider")
		var before: Array = shell[id]
		all_ok = all_ok and visual.mesh==before[0] and visual.transform==before[1] and body.transform==before[2] and (shape.shape if shape else null)==before[3]
		if not rig.surfaces.has(visual):
			# The existing earthwork replaces this standalone visual and removes
			# it from the lighting inspector. Never reassign its source in this test.
			skipped.append(id)
			all_ok = all_ok and id=="Bluffs" and visual.get_active_material(0)!=null
			continue
		for j in visual.mesh.get_surface_count():
			var skin: Material = visual.get_active_material(j)
			count += 1
			if skin is ShaderMaterial:
				var n := role_samplers(skin)
				sampler_max = maxi(sampler_max,n)
				all_ok = all_ok and skin.get_meta("compat_direct_mobile",false) and n>=4 and n<=6
				for key in ["pigment","relief","orm","irradiance"]:
					all_ok = all_ok and skin.get_shader_parameter(key) is Texture2D
			else:
				all_ok = all_ok and skin is StandardMaterial3D and visual.mesh.surface_get_material(j).resource_name=="Oil"
	check(all_ok and count>14 and skipped.size()<=1,"all original geometry/transforms/colliders retained; original textured role bindings count=%d max_samplers=%d scanned=%s standalone=%s"%[count,sampler_max,mobile.scanned,skipped])
	var soil: ShaderMaterial = mobile.soil()
	var soil_max := role_samplers(soil)
	var all_maps := true
	for key in ["dirt_color","dirt_normal","dirt_orm","sand_color","stone_color"]:
		all_maps = all_maps and soil.get_shader_parameter(key) is Texture2D
	check(soil_max==6 and all_maps and mobile.compat_packs.is_empty(),"direct soil original maps and six-sampler contract")
	Picture.apply(game,0)
	var hours: Hours = game.director.hours
	hours.remember_day()
	# Freeze actor/clock progression after the real fresh scene is ready.
	zone.process_mode=Node.PROCESS_MODE_DISABLED
	var camera := Camera3D.new()
	camera.fov=70
	root.add_child(camera)
	camera.make_current()
	var shot: Array = SHOTS[2]
	camera.position=shot[1]
	camera.look_at(shot[2])
	var held := game.player.get_node_or_null("Eyes/WeaponView") as Node3D
	if held:
		held.hide()
	# Preserve the actual scene at the player spawn. Rendering the same camera
	# after hiding only the actual mesh measures its pixels independently of sky.
	for phase in ["plain","night"]:
		hours.now=Hours.LOOKS[phase].duplicate()
		hours.cast()
		hours.tint()
		var a := await frame()
		for id in ["DepotYard","RoundhouseBays"]:
			var view: MeshInstance3D=zone.get_node(id+"/Mesh")
			check(view.is_visible_in_tree(),phase+" original "+id+" visible")
			view.hide()
			var b := await frame()
			view.show()
			var pixels := coverage(a,b)
			check(pixels>=30,phase+" actual "+id+" changed 4px-grid samples="+str(pixels))
			await frame()
		var out := OS.get_environment("MOBILE_DEPOT_CAPTURE_DIR")
		if not out.is_empty():
			check(a.save_png(out.path_join(phase+".png"))==OK,phase+" native screenshot")
	# Original physics objects are still present and a real ground ray hits.
	zone.process_mode=Node.PROCESS_MODE_INHERIT
	await physics_frame
	var point := Vector3(-3,0,11)
	var hit := zone.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(point+Vector3.UP*2,point-Vector3.UP*2,0xffffffff,[game.player.get_rid()]))
	check(not hit.is_empty() and hit.normal.y>.75 and absf(hit.position.y)<.3,"actual spawn ground contact")
	check(mobile.compat_packs.is_empty() and mobile.compat_terrain.array_cache.is_empty(),"never constructed mobile arrays")
	print("MOBILE_DEPOT_RESULT ",checked-failed,"/",checked," failed=",failed)
	await process_frame
	quit(1 if failed else 0)
