extends "res://tests/temple_drive.gd"

# From Katy's intake to the ledger, through a genuine archive-loaded world.
# Stage the quest through normal story transitions. No movement bypasses.
func run() -> void:
	var zone = load("res://main.tscn").instantiate()
	root.add_child(zone)
	game = zone.get_node("Game")
	for child in game.player.get_children():
		if child.get_script()==preload("res://gameplay/player_input.gd"):
			child.process_mode = Node.PROCESS_MODE_DISABLED
	game.player.position = Vector3(98.42,1,69.61)
	game.player.rotation = Vector3.ZERO
	game.player.camera.rotation = Vector3.ZERO
	game.corridor.refresh(game.player.position)
	game.story.fire("raid_640")
	if not game.story.apply("dealer_accept"):
		fail("Depot ledger unavailable")
		return
	for i in 50:
		await physics_frame
	if not check_placements() or not avenues() or not freight():
		fail("Unresolved or unsupported model")
		return
	if not await path([Vector2(98.32,66.9),Vector2(98.32,64.76),Vector2(98.26,67.5),
		Vector2(100.86,68.17),Vector2(101.29,70.12),Vector2(100.43,72.03),
		Vector2(100.45,74.1),Vector2(98.56,75.16),Vector2(98.27,77.4)]):
		fail("Service route")
		return
	if not await path([Vector2(93.62,76.87),Vector2(93.4,60.94),Vector2(93.42,44.13),
		Vector2(99.47,40.25),Vector2(112.58,34.8),Vector2(112.6,21.65)]):
		fail("Crossing to freight")
		return
	var page: Node3D = game.fixtures.here.depot_ledger
	game.player.camera.look_at(page.global_position)
	game.player.camera.force_update_transform()
	if game.focus()!="Read the ledger" or not game.interact() or not game.story.has("knows_teel"):
		fail("Read the ledger")
		return
	game.ticket.close()
	game.player.camera.rotation = Vector3.ZERO
	if not await path([Vector2(116.57,21.63),Vector2(118.72,19.48),Vector2(123.8,20.6),
		Vector2(126.05,30.18),Vector2(125.7,45.2),Vector2(125.12,58.39),
		Vector2(125.23,61.5),Vector2(115.62,61.6),Vector2(109.71,61.71),Vector2(106.03,61.41)]):
		fail("Cold store alley")
		return
	var snapshot := JSON.stringify(game.saves.snapshot(),"",true,true)
	if not game.saves.restore(snapshot) or not game.story.has("knows_teel") or not check_placements():
		fail("Restoring the depot trail")
		return
	print("PASS Katy, depot, Blackland transfer | walking ticks=",ticks," ledger and Teel clue retained after reload")
	quit()


func fail(reason: String) -> void:
	printerr("FAIL ",reason," at ",game.player.position)
	quit(1)


func check_placements() -> bool:
	var count := 0
	var catalog = preload("res://world/south/stock.gd")
	var ids := {}
	var town = game.town
	for id: String in town.plan.worksites:
		var group: Node3D = town.get_node_or_null(NodePath(id))
		if not group:
			return false
		var found := {}
		var seen := {}
		for item in group.get_children():
			if not item.has_meta("source_uid"):
				continue
			ids[item.get_meta("source_uid")] = true
			var poses: Array = item.get_meta("placements")
			for part in item.get_children():
				if part is MultiMeshInstance3D:
					if part.multimesh.instance_count!=poses.size():
						return false
				elif not part is MeshInstance3D or poses.size()!=1:
					return false
			for i in poses.size():
				var role: String = item.get_meta("roles")[i]
				if found.has(role):
					return false
				found[role] = poses[i]
		if found.size()!=town.plan.worksites[id].size():
			return false
		for row: Array in town.plan.worksites[id]:
			if not found.has(row[1]):
				return false
			var pose: Transform3D = found[row[1]]
			var item: Dictionary = catalog.read(row[0])
			if item.is_empty() or not supported(row,pose,group,seen):
				printerr("Support failed: ",row[1]," at ",pose.origin)
				return false
			seen[row[1]] = {"pose":pose,"size":item.size,"scale":pose.basis.get_scale().x}
			var col: CollisionShape3D = group.get_node_or_null(NodePath(row[1]))
			if row[5]>=.51 and (not col or not col.shape or not col.transform.is_equal_approx(pose.orthonormalized())):
				return false
			count += 1
	print("Drive world: ",ids.size()," unique UIDs, ",count," placements")
	return ids.size()==19 and count==106


# Test the live contact plane and all intentional stacks independently of
# the placement code. Ignore only the site under test and the player.
func supported(row: Array, pose: Transform3D, group: StaticBody3D, seen: Dictionary) -> bool:
	var at := pose.origin
	if Vector2(at.x,at.z).distance_to(Vector2(row[2],row[3]))>.001:
		return false
	var foot = row[6] if row.size()>6 else 0.
	if foot is String:
		if not seen.has(foot):
			return false
		var base: Dictionary = seen[foot]
		var local: Vector3 = base.pose.affine_inverse()*at
		return absf(local.y-base.size.y)*base.scale<.003 and absf(local.x)<base.size.x*.5 and absf(local.z)<base.size.z*.5
	var surface: Dictionary = game.ray(at+Vector3.UP*.14,at-Vector3.UP*.13,[game.player.get_rid(),group.get_rid()])
	return surface.has("position") and absf(surface.position.y+foot-at.y)<.006


# Dot's large service-yard actor needs about 1.80 by 2.17 m. Probe the
# public access road and Avenue B every 40 cm against the static town.
# NPC poses and the Drifter's current vehicle are not permanent walls.
func avenues() -> bool:
	var shape := BoxShape3D.new()
	shape.size = Vector3(2.,2.4,2.)
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.collision_mask = 1
	var space = game.get_world_3d().direct_space_state
	var checks := 0
	for span in [Vector3(89,35,150),Vector3(101,80,175)]:
		for i in ceili((span.z-span.x)/.4)+1:
			var x: float = span.x+.4*i
			var p := Vector3(x,game.town.streets.height(x,span.y)+1.36,span.y)
			query.transform = Transform3D(Basis.IDENTITY,p)
			for hit in space.intersect_shape(query):
				var body = hit.collider
				if body is StaticBody3D and game.town.is_ancestor_of(body) and body.name!="Streets":
					printerr("Approach obstructed at ",p," by ",body.name)
					return false
			checks += 1
	print("Temple road clearance 2 m wide x 2.4 m tall at ",checks," positions")
	return true


# Compare each ground-level container against live physics, independently
# from the route lattice. Check that the upper tier rests on its base.
func freight() -> bool:
	var bins := []
	var skip := [game.player.get_rid(),game.car.get_rid()]
	for body in game.town.get_children():
		if not body is StaticBody3D:
			continue
		for child in body.get_children():
			if child is CollisionShape3D and child.shape is BoxShape3D and child.shape.size.is_equal_approx(Vector3(6.06,2.58,2.44)):
				bins.append(body)
				skip.append(body.get_rid())
	if bins.size()!=game.town.plan.freight.size():
		return false
	var samples := 0
	for i in bins.size():
		var bin: StaticBody3D = bins[i]
		var row: Array = game.town.plan.freight[i]
		if row[4]>0:
			var bottom := bin.transform.translated_local(Vector3.DOWN*2.58)
			if not bins.any(func(b): return b.transform.is_equal_approx(bottom)):
				return false
			continue
		for corner in [Vector3.ZERO,Vector3(2.95,0,1.15),Vector3(-2.95,0,1.15),
			Vector3(2.95,0,-1.15),Vector3(-2.95,0,-1.15)]:
			var p := bin.to_global(corner)
			var hit: Dictionary = game.ray(p+Vector3.UP*.2,p-Vector3.UP*.2,skip)
			if not hit or p.y-hit.position.y>.002 or hit.position.y-p.y>.045:
				printerr("Freight support at ",p)
				return false
			samples += 1
	print("Freight support | ",bins.size()," containers, ",samples," Jolt probes")
	return true
