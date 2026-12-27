extends SceneTree

var bindings := {}
var resolver


func read(path: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(ProjectSettings.globalize_path("res://../content/"+path+".json")))


func record(item: Dictionary, place: String) -> void:
	var key: String = item.asset_tag
	var path: String = resolver.lookup(item)
	if not bindings.has(key):
		bindings[key] = {"codes":{},"sites":{},"paths":{},"pending":false}
	var group: Dictionary = bindings[key]
	group.sites[place] = true
	group.codes[item.get("ls_tag","local")] = true
	if path=="":
		group.pending = true
	else:
		group.paths[path] = true


func _initialize() -> void:
	var refs := read("assets/archive_manifest")
	resolver = preload("res://world/asset_tag_resolver.gd").new(refs)
	for site in read("zones/sector_index").sectors:
		for item in read("zones/"+site.id).objects:
			record(item,site.title)
	var extra := {"landmark.locomotive":"2BF5EEFAF5","prop.weapon_bench":"BFD9DDE9BF",
		"prop.vehicle_terminal":"FFF4104FE5","npc.deathclaw":"CE7566734D",
		"npc.feral_ghoul":"","npc.glowing_one":""}
	for role in preload("res://world/encounter_director.gd").CODES:
		var key: String = "vehicle.comanche_buggy" if role=="buggy" else "npc."+role
		extra[key] = preload("res://world/encounter_director.gd").CODES[role]
	for name in refs.slots:
		if name.begins_with("prop/roadside_"):
			var tint: String = name.right(6)
			var code := "6858FE3896"
			if tint in ["275a49","594639","776957"]:
				code = "D138D52371"
			if tint in ["984932","856d5e","413b36"]:
				code = "B1F64CF85C"
			extra[name.replace("/",".")] = code
	extra.merge(preload("res://world/paluxy.gd").SOURCES)
	for tag in preload("res://world/cities/plan.gd").SLOTS:
		extra[tag] = ""
	extra["prop.boxcar_gate"] = ""
	for key in extra:
		var item: Dictionary = resolver.spec(key,Vector3.ONE,Color.WHITE,key)
		if extra[key]:
			item.ls_tag = "LS-"+extra[key]
		record(item,"Runtime")
	var keys := bindings.keys()
	keys.sort()
	var resolved := 0
	var rows := PackedStringArray()
	for key in keys:
		var entry: Dictionary = bindings[key]
		if not entry.pending:
			resolved += 1
		rows.append("| %s | %s | %s | %s |"%[key,", ".join(entry.codes.keys()),", ".join(entry.sites.keys()),
			"Pending" if entry.pending else ", ".join(entry.paths.keys())])
	var report := FileAccess.open(ProjectSettings.globalize_path("res://../docs/PENDING_ASSET_TAGS.md"),FileAccess.WRITE)
	report.store_line("# Corridor asset bindings\n")
	report.store_line("%d resolved and %d pending unique tags. Catalog IDs are reference leads. Existing baked yard art remains in place while replacement slots are pending.\n"%[resolved,keys.size()-resolved])
	report.store_line("Regenerate with `godot --headless --path src -s \"$PWD/tools/pending_tags.gd\"` after import.\n")
	report.store_line("| Tag | Reference | Placement | Status |\n|---|---|---|---|")
	report.store_line("\n".join(rows))
	report.close()
	quit()
