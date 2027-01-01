extends SceneTree

# Source-only check. Exercise the actual shared plot shader with the shipped
# textures, including partial optional sets without installing any scan.
const Content = preload("res://content_path.gd")
const CHANNELS := {"color":"c","normal":"n","orm":"orm"}
const SOURCES := {"iron":"iron","brick":"brick","stone":"concrete"}
var failures := 0


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)


func original(slot: String, channel: String) -> Texture2D:
	return load("res://rendering/materials/%s_%s.png" % [SOURCES[slot],channel])


func check_brick(maps: Dictionary, complete: bool) -> void:
	var coat := BuildSite.solid_coat(func(channel): return maps.get(channel))
	check(coat.get_shader_parameter("photo_brick")==complete,"Brick repeat follows the selected set")
	for channel in CHANNELS:
		var expected: Texture2D = maps[channel] if complete else original("brick",channel)
		check(coat.get_shader_parameter("brick_"+CHANNELS[channel])==expected,"Mixed brick set for "+channel)


func check_mast(plan: Dictionary) -> void:
	var body := StaticBody3D.new()
	PlotBuild.fly(body,"yard",plan.factions.yard,PlotBuild.size_of(plan.plots[0]),1)
	var steel: BaseMaterial3D = PlotBuild.paint("steel",{})
	var mounted := false
	for part in body.get_children():
		if part is MeshInstance3D and part.mesh is CylinderMesh:
			mounted = part.get_active_material(0)==steel
	check(mounted,"The first plot mast must share the cached steel")
	check(steel.albedo_texture==original("iron","color") and steel.albedo_color==Color(PlotBuild.TONES.steel),"Wrong mast color or tint")
	check(steel.normal_enabled and steel.normal_texture==original("iron","normal"),"Wrong mast normal")
	check(steel.uv1_world_triplanar and steel.uv1_triplanar and steel.uv1_scale==Vector3.ONE*.5,"Mast projection changed")
	check(steel is ORMMaterial3D and steel.orm_texture==original("iron","orm"),"Missing packed iron surface on mast")
	check(PlotBuild.paint("trim",plan.factions.yard) is StandardMaterial3D,"Painted trim should remain dielectric")
	body.free()


func photograph(parts: Array, maps: Dictionary) -> Image:
	var coat := BuildSite.solid_coat(func(channel): return maps.get(channel))
	for part: MeshInstance3D in parts:
		for index in part.mesh.get_surface_count():
			if part.mesh.surface_get_material(index) is ShaderMaterial:
				part.set_surface_override_material(index,coat)
	for frame in 3:
		await RenderingServer.frame_post_draw
	return root.get_texture().get_image()


# Run with a display and -- --render-fallback. The tier-two boiler hall has
# exposed brick. Compare within one renderer and run, without a golden PNG.
func render_fallback(plan: Dictionary, maps: Dictionary) -> void:
	if DisplayServer.get_name()=="headless":
		check(false,"--render-fallback requires a display")
		return
	root.use_taa = false
	var body := StaticBody3D.new()
	root.add_child(body)
	var spec: Dictionary = plan.buildings.filter(func(row): return row.id=="powerhouse")[0]
	# Isolate the procedural coat even if a higher-priority model is installed.
	var parts := BuildSite.raise(body,spec,plan.factions[spec.faction],2)
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.position = Vector3(6.6,2.3,1.6)
	camera.look_at(Vector3(3.1,2.2,-1.2))
	var sun := DirectionalLight3D.new()
	root.add_child(sun)
	sun.rotation_degrees = Vector3(-32,48,0)
	var original_view := await photograph(parts,{})
	var complete_view := await photograph(parts,maps)
	var change: float = original_view.compute_image_metrics(complete_view,false).mean
	check(change>0.001,"The wall must visibly respond to changing the brick repeat")
	for missing in CHANNELS:
		var partial := maps.duplicate()
		partial.erase(missing)
		var fallback := await photograph(parts,partial)
		var error: float = original_view.compute_image_metrics(fallback,false).mean
		check(error<change*0.05,"Wrong rendered fallback without "+missing)
		print("BRICK_FALLBACK ",RenderingServer.get_current_rendering_method(),
			" missing=",missing," mean_error=",error," complete_delta=",change)
	body.free()
	camera.free()
	sun.free()


func run() -> void:
	# Atlas views keep distinct identities while reusing the exact source pixels.
	var maps := {}
	for channel in CHANNELS:
		var view := AtlasTexture.new()
		view.atlas = original("brick",channel)
		maps[channel] = view
	check_brick(maps,true)
	for missing in CHANNELS:
		var partial := maps.duplicate()
		partial.erase(missing)
		check_brick(partial,false)
		for blank in [ImageTexture.new(),PlaceholderTexture2D.new(),AtlasTexture.new()]:
			partial[missing] = blank
			check_brick(partial,false)

	var plan: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Content.file("buildings/plots.json")))
	check_mast(plan)
	var coat := BuildSite.coat("solid","yard",plan.factions.yard) as ShaderMaterial
	var uniforms := coat.shader.get_shader_uniform_list().map(func(row): return row.name)
	for slot in SOURCES:
		for channel in CHANNELS:
			var key: String = slot+"_"+CHANNELS[channel]
			var tex := coat.get_shader_parameter(key) as Texture2D
			check(uniforms.has(key) and tex!=null and tex.get_width()>0 and tex.get_height()>0,"Missing "+key)
			if slot!="brick" or not coat.get_shader_parameter("photo_brick"):
				check(tex==original(slot,channel),"Wrong original map for "+key)

	var checked := 0
	for spec in plan.buildings:
		if spec.size=="wall":
			continue
		for tier in [1,2,3]:
			var made := BuildSite.plan(spec,plan.factions[spec.faction],tier)
			var solid := false
			for mesh: ArrayMesh in made.meshes.values():
				for i in mesh.get_surface_count():
					if mesh.surface_get_material(i) is ShaderMaterial:
						check(mesh.surface_get_material(i)==coat,"Plot material was duplicated")
						solid = true
			check(solid,"Missing solid coat for %s tier %d" % [spec.id,tier])
			checked += 1
	check(checked==BuildSite.MAKERS.size()*3,"Expected every building at every tier")
	if "--render-fallback" in OS.get_cmdline_user_args():
		await render_fallback(plan,maps)
	print("PLOT_MATERIALS tiers=",checked," failures=",failures)
	quit(0 if failures==0 else 1)
