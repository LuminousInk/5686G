extends "visit.gd"

# Run with --works when LoneStarNorth.pck is present; --mounted selects
# LoneStarEden.pck independently. The ground profile is common to all four.
var installed := "--works" in OS.get_cmdline_user_args()
var audited := 0
var deck_hits := 0
var source_ids := {}


func check_visit() -> bool:
	if not await super.check_visit() or not check_approach():
		return false
	var sector: Node3D = world.sectors.loaded.eden
	if not installed:
		return check(not get_first_node_in_group("eden_works")
				and sector.get_node("canyon_dam_00").get_meta("placeholder_pending"),
				"source-only waterworks preserved")
	var site
	for tick in 2400:
		await process_frame
		site = get_first_node_in_group("eden_works")
		if site and (site.failed or site.finished):
			break
	if not check(site and site.finished and not site.failed,"waterworks loaded"):
		return false
	await physics_frame
	await physics_frame
	return inspect_works(sector,site)


# Caller has already disembarked on the actual approach. Never call warp(),
# sweep a different eye position, or start a second visit to fill missing roles.
func check_arrival(sector: Node3D) -> bool:
	var works := get_nodes_in_group("eden_works")
	var canopies := get_nodes_in_group("eden_canopy")
	if not check(works.size()==1 and canopies.size()==1,"one waterworks and one canopy"):
		return false
	var site = works[0]
	var grove = canopies[0]
	if not check(site.get_parent()==sector and site.Library.inspection_sites and site.finished
			and not site.failed and site.held.is_empty(),"complete build 03 site on arrival"):
		return false
	if not check(grove.get_parent()==sector and grove.ready_to_visit and not grove.failed
			and grove.stand.ids.size()==6594 and grove.sources.size()==9 and grove.trunks.swapped==10
			and grove.crowns.displayed>0,"complete live canopy on arrival"):
		return false
	# Wait for the live worker to publish the player's last movement before
	# comparing the CPU membership list to the visible buffers.
	for tick in 60:
		if grove.crowns.task==-1:
			return verify_buffers(grove) and check_approach() and inspect_works(sector,site)
		await physics_frame
	return check(false,"live canopy instance bindings did not settle")


func inspect_works(sector: Node3D, site) -> bool:
	audited = 0
	deck_hits = 0
	source_ids.clear()
	var plan = JSON.parse_string(FileAccess.get_file_as_string(site.PLAN))
	for group: Dictionary in plan:
		var parent: Node3D = sector if group.id in group.requires or group.has("mount") else site
		var subject: String = group.get("mount",group.id)
		var body := parent.get_node_or_null(NodePath(subject)) as StaticBody3D
		if not check(body and body.get_meta("eden_works","")==group.id,"installed "+group.id):
			return false
		if parent==sector and not check(body.get_meta("placeholder_pending")==group.has("mount")
				and body.get_meta("instance_id")=="eden_"+subject,"saved id "+subject):
			return false
		if not inspect(body,group,sector.global_position,site):
			return false
	if not check(site.count==audited and audited==209 and source_ids.size()==13,"all 209 roles and 13 sources"):
		return false
	var chamber := sector.get_node("Room_eden_vault25_door_12/PermanentShell")
	if not check(chamber.get_meta("eden_finishes",false),"missing chamber materials"):
		return false
	for part in ["EntryRamp/Panel","Foundation/Panel","LeftWall/Panel","LeftBand","RightJamb"]:
		var view := chamber.get_node(NodePath(part)) as MeshInstance3D
		var skin := view.get_surface_override_material(0) as StandardMaterial3D
		if not check(skin and skin.albedo_texture and skin.uv1_world_triplanar,"source surface "+part):
			return false
	var gate := sector.get_node("vault25_door_12/VisualRoot").get_child(0) as MeshInstance3D
	var cover := gate.material_override as StandardMaterial3D
	if not check(cover and cover.albedo_texture and cover.uv1_world_triplanar,"source pressure plate finish"):
		return false
	var pool: Node = sector.get_node("spring_13")
	var surface := pool.get_node("VisualRoot").get_child(0) as MeshInstance3D
	if not check(surface.material_override is ShaderMaterial and pool.get_shape_owners().is_empty(),
			"spring material, collision free"):
		return false
	var centre := sector.global_position
	centre.y = 0
	for x in range(-47,78):
		var p := centre+Vector3(x,36,-51)
		var ray = game.ray(p,p-Vector3.UP*8,[actor.get_rid()])
		var hit: Node = ray.get("collider")
		if not check(hit and str(hit.get_meta("eden_works","")).begins_with("canyon_dam")
				and ray.normal.y>.95,"continuous crest x="+str(x)):
			return false
		deck_hits+=1
	for probe in [[10.,6.1,-37.,"eden_relay_14"],[2.08,7.,-36.07,"geothermal_15"],
			[28.8,3.4,-19.75,"collector"]]:
		var p := centre+Vector3(probe[0],probe[1],probe[2])
		var ray = game.ray(p,p-Vector3.UP*5,[actor.get_rid()])
		var hit: Node = ray.get("collider")
		if not check(hit and hit.get_meta("eden_works","")==probe[3],"Jolt probe "+str(probe)):
			return false
	print("PASS Eden assemblies=",audited," source files=",source_ids.size(),
			" crest contacts=",deck_hits," + relay, cistern, boat")
	return true


func leave() -> bool:
	if not await super.leave():
		return false
	return check(get_nodes_in_group("eden_works").is_empty(),"unloaded dam")


func inspect(body: StaticBody3D, group: Dictionary, centre: Vector3, site) -> bool:
	var expected := {}
	var order := {}
	var draws := preload("../north/draws.gd").new()
	for row: Array in group.items:
		var label: String = "eden_"+group.id+"_"+row[0]
		if not order.has(row[1]):
			order[row[1]] = PackedStringArray()
			if not draws.expect(row[1],site.sources[row[1]]):
				return false
		order[row[1]].append(label)
		var at := Vector3(centre.x+row[2],row[4],centre.z+row[3])
		var basis := Basis.from_euler(Vector3(deg_to_rad(row[6]),deg_to_rad(row[5]),deg_to_rad(row[7])))
		expected[label] = [row[1],Transform3D(basis,at)]
	var seen := {}
	var owners := body.get_shape_owners()
	if group.has("mount"):
		var gate: CollisionShape3D = body.find_children("*","CollisionShape3D",false,false)[0]
		if not check(gate.shape is BoxShape3D and gate.shape.size.is_equal_approx(Vector3(4.16,3.57,.36)),
				"preserved gate interaction"):
			return false
		for slot in owners.duplicate():
			if body.shape_owner_get_owner(slot)==gate:
				owners.erase(slot)
	for patch: MultiMeshInstance3D in body.find_children("*","MultiMeshInstance3D",true,false):
		var ids: PackedStringArray = patch.get_meta("placement_ids")
		var mesh := patch.multimesh
		if not check(not ids.is_empty() and ids.size()==mesh.instance_count and mesh.mesh is ArrayMesh,"batched mesh"):
			return false
		if not check(expected.has(ids[0]),"first placement "+ids[0]):
			return false
		var key: String = expected[ids[0]][0]
		if not check(ids==order[key] and draws.claim(key,mesh.mesh),"submesh and role order "+key):
			return false
		for i in ids.size():
			var id := ids[i]
			if not check(expected.has(id),"unknown placement "+id):
				return false
			var info: Array = expected[id]
			if not check(patch.get_meta("mesh_path")==site.Library.path(info[0]),"source for "+id):
				return false
			if seen.has(id):
				continue
			var sample: Node3D = site.sources[info[0]].instantiate()
			var match_source: bool = sample.get_meta("asset_id")==patch.get_meta("asset_id")
			match_source = match_source and sample.get_meta("source_node")==patch.get_meta("source_node")
			source_ids[patch.get_meta("asset_id")] = true
			var contact := sample.get_child(-1) as CollisionShape3D
			if sample.get_meta("collision")=="none":
				sample.free()
				if not check(match_source and not contact,"non-blocking prop "+id):
					return false
				seen[id] = true
				audited+=1
				continue
			if not contact:
				sample.free()
				return check(false,"missing contact "+id)
			var pose: Transform3D = info[1]*contact.transform
			var found := false
			for slot in owners:
				var here: Transform3D = body.global_transform*body.shape_owner_get_transform(slot)
				if (body.shape_owner_get_shape(slot,0)==contact.shape
						and here.origin.distance_to(pose.origin)<.002 and here.basis.is_equal_approx(pose.basis)):
					owners.erase(slot)
					found = true
					break
			sample.free()
			if not check(match_source and found,"source mesh and contact "+id):
				return false
			seen[id] = true
			audited+=1
	return check(draws.pending.is_empty() and seen.size()==expected.size() and owners.is_empty(),"matched "+group.id)


func check_approach() -> bool:
	var lane = world.get_node("sw")
	var path: PackedVector3Array = lane.samples
	var worst := 0.
	var bank := 0.
	var run := 0.
	for i in range(path.size()-2,1,-1):
		var span := (path[i+1]-path[i]).slide(Vector3.UP)
		var normal := span.normalized().cross(Vector3.UP)
		run += span.length()
		if run>350.:
			break
		var cross_slope := 0.
		for offset in [-5.,-2.12,0.,2.12,5.]:
			var p: Vector3 = path[i]+normal*offset
			var q := p+span
			var a: float = world.relief.deck(p.x,p.z)
			var b: float = world.relief.deck(q.x,q.z)
			worst = maxf(worst,absf(a-b)/span.length())
			if absf(offset)==5.:
				cross_slope += a*signf(offset)/10.
		bank = maxf(bank,absf(cross_slope))
	print("Approach: ",snappedf(run,.1)," m peak longitudinal ",worst," crossfall ",bank)
	return check(run>349. and worst<.15 and bank<.069,"Canyon Dam road formation")
