extends RefCounted

static func run(w) -> bool:
	var planner = w.cities
	var ok := true
	for id in planner.Plan.AREAS:
		var bounds: Rect2 = planner.Plan.AREAS[id]
		var p := bounds.get_center()
		planner.request(Vector3(p.x,0,p.y))
		for tick in 1600:
			if not planner.busy():
				break
			await w.get_tree().process_frame
		if planner.busy() or not planner.active.has(id):
			return false
		var addresses := {}
		var ruined := 0
		var hot := 0
		for part in planner.active[id].get_children():
			var group: Dictionary = part.get_meta("parcels")
			hot += int(part.get_meta("irradiated"))
			var tag: String = part.get_meta("asset_tag")
			var damaged: bool = tag==planner.Plan.SLOTS[1]
			ruined += group.size() if damaged else 0
			var key = part.get_meta("archive_key")
			ok = ok and w.resolver.slots.has(key) and part.get_meta("mesh_path")==w.resolver.slots[key].mesh_path
			ok = ok and part.get_child_count()>0
			if part.get_meta("placeholder_pending"):
				ok = ok and part.get_shape_owners().size()>=group.size()
			for address in group:
				var pos: Vector3 = part.to_global(group[address].origin)
				ok = ok and bounds.has_point(Vector2(pos.x,pos.z)) and not addresses.has(address)
				addresses[address] = true
		print("Urban census ",id," total=",addresses.size()," ruined=",ruined," green=",hot)
		ok = ok and hot==(ruined if id=="dfw" else 0)
		for hit in w.relief.urban[id].impacts:
			var point: Vector3 = Vector3(hit[0],0,hit[1])-w.position
			ok = ok and w.relief.ground(point.x,point.z)<w.relief.land(point.x,point.z)-8.
		ok = ok and addresses.size()>600 and addresses.size()==planner.totals[id] and ruined*10==addresses.size()*7
		planner.request(Vector3.ZERO)
		await w.get_tree().process_frame
		ok = ok and planner.active.is_empty()
	print("City publication peak us ",planner.peak_us," over budget ",planner.over,"/",planner.ticks)
	return ok
