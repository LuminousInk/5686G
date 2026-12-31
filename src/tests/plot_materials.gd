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
		partial[missing] = ImageTexture.new()
		check_brick(partial,false)

	var plan: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Content.file("buildings/plots.json")))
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
		if spec.id not in ["salvage_yard","repair_shop"]:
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
	check(checked==6,"Expected both yard buildings at every tier")
	print("PLOT_MATERIALS tiers=",checked," failures=",failures)
	quit(0 if failures==0 else 1)
