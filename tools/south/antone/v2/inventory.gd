extends SceneTree

# Owner audit. Read the live sector after publication, then compare its
# shape owners against the actual meshes. No meshes or texture data leave
# the private installation. Coordinates are depot-relative metres.
const Depot = preload("res://world/south/antone/v2/depot.gd")
const Readiness = preload("res://tests/san_antonio_v2_readiness.gd")
var addresses := []
var fixtures := []
var residents := []
var models := {}
var ids := {}
var book := {}
var notes := 0
var issues := 0


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	if not Readiness.Dispatch.v2_review_source_receipt() or not Readiness.Gate.inspect(Readiness.Dispatch.folder()):
		printerr("HOLD Lavaca V2 | exact activation receipt and companions required")
		quit(1)
		return
	var args := OS.get_cmdline_user_args()
	if args.size()!=1 or not args[0].is_absolute_path() or FileAccess.file_exists(args[0]):
		printerr("Expected an unused absolute JSON path after --")
		quit(1)
		return
	var zone = load("res://main.tscn").instantiate()
	root.add_child(zone)
	var world = zone.get_node("Game").corridor
	if world.relief.antone_generation!=Readiness.Dispatch.Gate.V2_REVIEW:
		printerr("HOLD Lavaca V2 | current world selected another generation")
		zone.queue_free()
		await process_frame
		quit(1)
		return
	world.set_physics_process(false)
	for i in 12:
		await physics_frame
	world.refresh(Vector3(-923,-2,7381))
	var base := ProjectSettings.globalize_path("res://")
	var loader = load(base.path_join("../tools/capture_load.gd").simplify_path())
	if not loader.settle(world):
		printerr("HOLD Lavaca V2 | district did not settle")
		quit(1)
		return
	await physics_frame
	# Verify the live group, including every collision page and selected
	# fitting, before opening the output. Never mount historical Models.
	var audit := Readiness.new(world.relief)
	if not audit.live(world):
		printerr("HOLD Lavaca V2 | incomplete district or mismatched source roles")
		zone.queue_free()
		await process_frame
		quit(1)
		return
	var district = world.sectors.loaded.river_walk.get_node("SanAntonio")
	book = audit.book
	for node in district.get_children():
		if node.has_meta("san_antonio_resident"):
			person(node)
		elif node is Marker3D:
			counter(node)
		elif node.has_meta("placements") or node.has_meta("part_of"):
			page(node)
	if issues or addresses.size()!=Readiness.STATIC_COUNT or fixtures.size()!=Readiness.FITTING_COUNT or residents.size()!=28 or notes!=15:
		printerr("Invalid inventory, mismatches ",issues)
		quit(1)
		return
	var file := FileAccess.open(args[0],FileAccess.WRITE)
	if not file:
		quit(1)
		return
	file.store_string(JSON.stringify({"companion":Depot.DIGEST,"models":models,
		"generation":world.relief.antone_generation,"models_pack":Readiness.Kit.DIGEST,
		"addresses":addresses,"fittings":fixtures,"residents":residents,"notes":notes},"",true,true))
	file.close()
	print("PASS live San Antonio inventory | placements=",addresses.size()," fixture poses=",fixtures.size(),
		" static sources=",ids.size()," residents=",residents.size()," readable messages=",notes)
	zone.queue_free()
	await process_frame
	quit()


func xyz(p: Vector3) -> Array:
	return [p.x,p.y,p.z]


func instance(block: String,model: String,pose: Transform3D,box: AABB) -> Dictionary:
	var world := pose*box
	var m := pose.basis
	return {"block":block,"key":model,"origin":xyz(pose.origin),"scale":m.x.length(),
		"yaw":rad_to_deg(atan2(-m.x.z,m.x.x)),"minimum":xyz(world.position),"maximum":xyz(world.end),
		"basis":[xyz(m.x),xyz(m.y),xyz(m.z)]}


func page(body: StaticBody3D) -> void:
	var key: String = body.get_meta("module")
	var source := str(body.get_meta("source_uid"))
	var view: MultiMeshInstance3D = body.get_child(-1)
	if not models.has(key):
		var levels := []
		if book.has(key):
			for item: Dictionary in book[key].pages:
				for i in item.levels.size():
					if levels.size()<=i:
						levels.append(0)
					levels[i] += int(item.levels[i][1])/3
		models[key] = {"source":source,"node":body.get_meta("source_node"),"count":0,
			"batches":0,"triangles":0,"distance_m":0.,"lod_totals":levels,"render_pages":0}
		ids[source] = true
	var record: Dictionary = models[key]
	record.distance_m = maxf(record.distance_m,view.visibility_range_end)
	record.render_pages += 1
	var poses := view.multimesh.instance_count
	record.triangles += view.multimesh.mesh.get_faces().size()/3*poses
	if body.has_meta("part_of"):
		return
	record.batches += 1
	record.count += poses
	var box := view.multimesh.mesh.get_aabb()
	if book.has(key):
		var lo: Array = book[key].minimum
		var hi: Array = book[key].maximum
		var p := Vector3(lo[0],lo[1],lo[2])
		box = AABB(p,Vector3(hi[0],hi[1],hi[2])-p)
	for row: Array in body.get_meta("placements"):
		addresses.append(instance(row[1],key,body.global_transform*row[0],box))


func counter(district: Marker3D) -> void:
	for source in district.get_children():
		if not source.has_meta("placements"):
			continue
		var key := String(source.name).trim_prefix("Source_")
		var record: Dictionary = Readiness.Kit.stock[key]
		var size: Vector3 = record.size
		var base := AABB(Vector3(-size.x*.5,0,-size.z*.5),size)
		var body := district.get_node(String(district.name)+"_"+key)
		var count := 0
		for part: Array in record.parts:
			count += part[0].get_faces().size()/3
		for pose: Transform3D in source.get_meta("placements"):
			var row := instance(String(district.name),key,source.global_transform*pose,base)
			row.source = str(record.uid)
			row.triangles = count
			row.interaction = ""
			if body.has_meta("san_antonio_note"):
				row.interaction = body.get_meta("san_antonio_note")[0]
				notes += 1
			fixtures.append(row)
			ids[row.source] = true


func person(actor) -> void:
	if not actor.animation or actor.get_shape_owners().size()!=1:
		issues += 1
	residents.append({"name":actor.who,"block":actor.get_meta("block"),"start":xyz(actor.first),
		"end":xyz(actor.second),"offer":actor.offer,"source":actor.get_meta("cast_archive"),
		"model":actor.get_meta("cast_model")})
