extends SceneTree
# The camp's fixed blocks and tubes are joined per fitting. Is every one still there,
# in the same place and paint, and does each repair still show and hide the right pieces?
# godot --headless --path src -s res://tests/camp_joined.gd
const Camp = preload("res://first_watch/stage/camp.gd")
const Kit = preload("res://first_watch/stage/hardware.gd")
# The phone renderer lights each mesh with this many lamps at most.
const LAMPS := 8
var passed := 0
var failed := 0


class Loose extends "res://first_watch/stage/hardware.gd":
	func weld(_root: Node3D, _loose := []) -> MeshInstance3D:
		return null


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, label: String) -> void:
	passed += int(ok)
	failed += int(not ok)
	print("PASS " if ok else "FAIL ",label)


func stand(kit, book: Dictionary) -> Node3D:
	var camp := Camp.new()
	camp.k = kit
	root.add_child(camp)
	camp.pitch(null,book,ConvoyState.new())
	return camp


# Visible painted surface by color and metal: triangles, where they are and which way they face.
func paintwork(camp: Node3D) -> Dictionary:
	var sums := {}
	for part: MeshInstance3D in camp.find_children("*","MeshInstance3D",true,false):
		if not part.is_visible_in_tree() or part.cast_shadow!=GeometryInstance3D.SHADOW_CASTING_SETTING_ON:
			continue
		var coat = part.material_override
		var joined: bool = part.name.begins_with("Joined")
		if not joined and not (coat is StandardMaterial3D and camp.k.surfaces.values().has(coat)):
			continue
		var at: Transform3D = camp.global_transform.affine_inverse()*part.global_transform
		var face := at.basis.inverse().transposed()
		var cut: Array = part.mesh.surface_get_arrays(0)
		for i in cut[Mesh.ARRAY_INDEX]:
			var tint: Color
			var metal: float
			if joined:
				var a: Vector2 = cut[Mesh.ARRAY_TEX_UV][i]
				var b: Vector2 = cut[Mesh.ARRAY_TEX_UV2][i]
				tint = Color(a.x,a.y,b.x)
				metal = b.y
			else:
				tint = coat.albedo_color
				metal = coat.metallic
			var id := "%s %.3f" % [tint.to_html(false),metal]
			if not sums.has(id):
				sums[id] = [0,Vector3.ZERO,Vector3.ZERO,Vector3.ZERO]
			var p: Vector3 = at*cut[Mesh.ARRAY_VERTEX][i]
			sums[id][0] += 1
			sums[id][1] += p
			sums[id][2] += p*p
			sums[id][3] += (face*cut[Mesh.ARRAY_NORMAL][i]).normalized()
	return sums


func same(a: Dictionary, b: Dictionary) -> String:
	for id in a:
		if not b.has(id):
			return "lost paint "+id
		if a[id][0]!=b[id][0]:
			return "%s has %d corners, was %d" % [id,b[id][0],a[id][0]]
		for i in [1,2,3]:
			if (a[id][i]-b[id][i]).length()/a[id][0]>.002:
				return "%s moved or turned: %s, was %s" % [id,b[id][i]/a[id][0],a[id][i]/a[id][0]]
	return "" if a.size()==b.size() else "new paint"


func meshes(camp: Node3D) -> int:
	return camp.find_children("*","MeshInstance3D",true,false).filter(func(m): return m.is_visible_in_tree()).size()


func reach(camp: Node3D, part: MeshInstance3D) -> int:
	var box := part.global_transform*part.get_aabb()
	var near := 0
	for lamp: OmniLight3D in camp.find_children("*","OmniLight3D",true,false):
		var at := lamp.global_position
		near += int(at.distance_to(at.clamp(box.position,box.end))<lamp.omni_range)
	return near


func run() -> void:
	var book: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(preload("res://content_path.gd").file("story/first_watch.json")))
	var old := stand(Loose.new(),book)
	var now := stand(Kit.new(),book)
	await process_frame
	await process_frame
	var record := ConvoyState.new()
	for job in [""]+ConvoyState.COSTS.keys():
		if job:
			record.fixed.append(job)
		old.sync(record)
		now.sync(record)
		var fault := same(paintwork(old),paintwork(now))
		check(fault.is_empty(),("as found" if not job else job+" repaired")+": every piece in place "+fault)
	for id in ConvoyState.FINDS:
		record.found.append(id)
	old.sync(record)
	now.sync(record)
	var left := same(paintwork(old),paintwork(now))
	check(left.is_empty(),"salvage taken: every piece in place "+left)
	record = ConvoyState.new()
	old.sync(record)
	now.sync(record)
	check(meshes(now)<meshes(old)*.55,"fewer things to draw: %d, was %d" % [meshes(now),meshes(old)])

	for id in now.shop.fittings:
		var piece = now.shop.fittings[id]
		check(is_instance_valid(piece) and piece.is_inside_tree() and not piece.name.begins_with("Joined"),id+": its last piece still settles by itself")
	check(is_instance_valid(now.fire.coals) and now.fire.coals.emission_enabled,"the coals still glow")
	for id in now.pool.tires:
		check(is_instance_valid(now.pool.tires[id]) and now.pool.tires[id].is_inside_tree(),id+": its wheel is still its own")

	var before := 0
	for part: MeshInstance3D in old.find_children("*","MeshInstance3D",true,false):
		if old.k.surfaces.values().has(part.material_override):
			before = maxi(before,reach(old,part))
	# Joining must not put one mesh in reach of more lamps than a phone will use on it.
	record.fixed = ConvoyState.COSTS.keys()
	old.sync(record)
	now.sync(record)
	var worst := 0
	var crowded := ""
	for part: MeshInstance3D in now.find_children("Joined*","MeshInstance3D",true,false):
		var near := reach(now,part)
		print("LAMPS %d %s %s" % [near,now.get_path_to(part),part.get_aabb().size])
		if near>worst:
			worst = near
			crowded = str(now.get_path_to(part))
	check(worst<=LAMPS,"at most %d lamps on one joined piece: %d on %s, and %d on one piece before" % [LAMPS,worst,crowded,before])
	print("CAMP JOINED %d passed, %d failed" % [passed,failed])
	quit(int(failed>0))
