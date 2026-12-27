extends RefCounted

static func run(w) -> bool:
	var seen := {}
	var worst := 0.
	for i in w.stops.size():
		var site = w.stops[i]
		var pt := Vector3(site.x,0,site.z)
		w.wayside.stream(w,pt+w.position)
		if not w.wayside.active.has(i):
			return false
		var root:Node3D = w.wayside.active[i]
		var body = root.get_child(0)
		if not body.has_meta("asset_tag") or not body.has_meta("archive_key") or not body.has_meta("mesh_path"):
			return false
		if body is StaticBody3D and body.get_shape_owners().is_empty():
			return false
		for lane in w.roads:
			if lane.nearby(pt,11.4):
				return false
		if site.kind!="board":
			for u in [-8,0,8]:
				for v in [-5,0,5]:
					var edge := root.transform*Vector3(u,0,v)
					worst = maxf(worst,absf(w.relief.grade(edge.x,edge.z)-edge.y))
		seen[site.kind] = true
	w.wayside.clear()
	await w.get_tree().process_frame
	print("Wayside sites ",w.stops.size()," worst pad difference ",worst)
	return seen.size()==4 and worst<.28 and w.wayside.active.is_empty()
