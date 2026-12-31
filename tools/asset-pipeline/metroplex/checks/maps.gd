extends "survey.gd"

# Run one full graphics survey, then inspect the materials the travel desk
# actually streamed. No second model or district instances are created.
var pool := {}
var checked := {}
var references := 0


func run() -> void:
	if source_only or DisplayServer.get_name()=="headless" or RenderingServer.get_current_rendering_method()!="forward_plus":
		print("MAPS_HOLD use Forward+ with the shared-map owner project")
		quit(1)
		return
	targets = PackedStringArray(["dealey","stockyards"])
	await super.run()


func visit(key: String) -> void:
	if layout!="shared":
		print("MAPS_HOLD current shared-map generation required")
		failed += 1
		return
	await super.visit(key)
	if failed:
		return
	var sector: Node = travel.host.game.corridor.sectors.loaded[key]
	var site = sector.get_node("District_"+key)
	for role: String in site.models:
		var source := travel.scene_mesh(site.models[role])
		if not model(source,index[role],not checked.has(role)):
			failed += 1
			print("Bad map binding ",key," ",role)
		else:
			checked[role] = true
	if key==targets[-1]:
		# The two districts share 14 models. Check both uses, count each once.
		if checked.size()!=index.size() or pool.size()!=186 or references!=372:
			failed += 1
		print("MAPS models=",checked.size()," bound=",references," unique=",pool.size()," failed=",failed)


func model(source: Mesh, record: Dictionary, first: bool) -> bool:
	if not source or not record.get("images") is Dictionary or source.get_surface_count()!=int(record.get("surfaces",0)):
		return false
	var used := {}
	for i in source.get_surface_count():
		var mat := source.surface_get_material(i) as BaseMaterial3D
		if not mat:
			return false
		for slot in BaseMaterial3D.TEXTURE_MAX:
			var map := mat.get_texture(slot)
			if not map:
				continue
			var key := map.resource_path.get_file()
			if not record.images.has(key) or map.resource_path!=KIT+"maps/"+key:
				print("Unexpected map ",map.resource_path)
				return false
			if maxi(map.get_width(),map.get_height())>2048 or not map.get_rid().is_valid():
				return false
			var digest: String = record.images[key]
			if key not in [digest+".png",digest+".jpg"]:
				return false
			if pool.has(key):
				if pool[key]!=map:
					print("Duplicate map ",key)
					return false
			elif digest.length()!=64 or FileAccess.get_sha256(map.resource_path)!=digest:
				print("Unverified map ",key)
				return false
			pool[key] = map
			used[key] = true
			if first:
				references += 1
	if used.size()!=record.images.size():
		print("Missing maps ",record.images.size()-used.size())
		return false
	return true
