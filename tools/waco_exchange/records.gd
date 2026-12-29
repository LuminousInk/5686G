extends "res://tests/brazos_cutout.gd"

# Use --headless --fixed-fps 60. Requires the privately mounted office components.
const FURNITURE = [
	"desk", "filing", "paper_box", "clerk_return", "archive_files", "archive_empty",
	"clerk_mat", "clerk_chair", "pay_slips", "claims_couch"
]
const DESKTOP = ["typewriter", "papers", "phone", "coffee", "clerk_lamp", "archive_box"]
const SUPPORT = {"clerk_lamp": "clerk_return", "archive_box": "archive_files"}
const LOOT = {"typewriter":"metal_scrap", "phone":"circuitry"}
var world
var sector: Node3D
var surfaces := {}
var triangles := 0
var max_gap := 0.0
var contacts := 0

func spot(x, z) -> Vector3:
	return world.sectors.location("dealey", [x, 0, z])


func stream() -> bool:
	world.refresh(game.player.position)
	for tick in 6400:
		await physics_frame
		if tick>80 and world.sectors.loaded.has("dealey") and not world.sectors.busy() and game.player.is_on_floor():
			sector = world.sectors.loaded.dealey
			return not world.sectors.failed
	return false


func support(point: Vector3, part: StaticBody3D, id: String) -> bool:
	var above := point + Vector3.UP*.02
	var below := point - Vector3.UP*.02
	var query := PhysicsRayQueryParameters3D.create(above, below, 1, [part.get_rid()])
	var hit := part.get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty() or absf(hit.position.y-point.y)>.001:
		return false
	max_gap = maxf(max_gap, absf(hit.position.y-point.y))
	contacts += 1
	if id in FURNITURE:
		return hit.collider.name == &"Foundation"
	var top: String = SUPPORT.get(id, "desk")
	if hit.collider.name != "payroll_"+top:
		return false
	var tabletop: PackedVector3Array = surfaces[top]
	for i in range(0, tabletop.size(), 3):
		var p = Geometry3D.segment_intersects_triangle(above, below, tabletop[i], tabletop[i+1], tabletop[i+2])
		if p!=null and absf(p.y-point.y)<.001:
			max_gap = maxf(max_gap, absf(p.y-point.y))
			return true
	return false


func check_piece(id: String) -> bool:
	var part := sector.get_node_or_null("payroll_"+id) as StaticBody3D
	if not part or part.get_meta("placeholder_pending", true):
		return false
	var meshes := part.find_children("*", "MeshInstance3D", true, false)
	if meshes.size()!=(2 if id=="clerk_lamp" else 1):
		return false
	var vertices := PackedVector3Array()
	var texture_size := Vector2.ZERO
	for model: MeshInstance3D in meshes:
		var material := model.get_active_material(0) as BaseMaterial3D
		if not material or not material.albedo_texture:
			return false
		texture_size = texture_size.max(material.albedo_texture.get_size())
		if texture_size.x>2048 or texture_size.y>2048:
			return false
		var local := part.global_transform.affine_inverse()*model.global_transform
		vertices.append_array(local*model.mesh.get_faces())
	var size: Array = part.get_meta("fallback_greybox").size
	var expected := Vector3(size[0], size[1], size[2])
	if vertices.is_empty():
		return false
	triangles += vertices.size()/3
	var bounds := AABB(vertices[0], Vector3.ZERO)
	for v in vertices:
		bounds = bounds.expand(v)
	if bounds.size.distance_to(expected)>.002 or absf(bounds.position.y)>.001:
		printerr("Bounds mismatch ", bounds, " expected ", expected)
		return false
	var distinct := {}
	for v in vertices:
		if v.y<bounds.position.y+.0005:
			distinct[v] = true
	for v in distinct:
		if not support(part.global_transform*v, part, id):
			printerr("Bad support ", id, " ", v, " at ", part.global_transform*v)
			return false
	if id in ["desk", "clerk_return", "archive_files"]:
		var tabletop := PackedVector3Array()
		for i in range(0, vertices.size(), 3):
			if minf(vertices[i].y, minf(vertices[i+1].y, vertices[i+2].y))>bounds.end.y-.001:
				for k in 3:
					tabletop.append(part.global_transform*vertices[i+k])
		surfaces[id] = tabletop
	var query := PhysicsShapeQueryParameters3D.new()
	var shape := BoxShape3D.new()
	shape.size = expected*.99
	query.shape = shape
	query.transform = Transform3D(part.global_basis, part.global_position+Vector3.UP*expected.y*.5)
	query.exclude = [part.get_rid()]
	var hits := part.get_world_3d().direct_space_state.intersect_shape(query)
	if not hits.is_empty():
		printerr("Footprint blocked ", id, " ", hits)
		return false
	print("Verified ", id, " ", part.get_meta("ls_tag"), " ", bounds.size, " texture ", texture_size, " contacts ", distinct.size())
	return true


func through(points: Array) -> bool:
	for p in points:
		var v := spot(p[0], p[1])
		if not await walk(Vector2(v.x,v.z), null, true):
			return false
	return true


func route() -> bool:
	var player = game.player
	player.position = spot(90,-1)+Vector3.UP*.9
	player.move(Vector2.ZERO)
	player.velocity = Vector3.ZERO
	if not await stream():
		return false
	for id in FURNITURE+DESKTOP:
		if not check_piece(id):
			printerr("Component check ", id)
			return false
	print("Private native geometry ", triangles, " triangles, ", contacts, " contacts, max gap m ", max_gap)
	if not await through([[90,-5],[78,-5],[78,-38],[74.5,-39],[74.5,-46],[74.5,-56.1]]):
		return false
	var door = sector.get_node("corporate_vault_18")
	player.camera.look_at(door.global_position+Vector3.UP*1.20)
	if game.focus()!="Open vault" or not game.interact():
		return false
	player.camera.rotation = Vector3.ZERO
	await physics_frame
	for p in [[74.5,-60], [71,-69]]:
		if not await through([p]):
			return false
		for key in LOOT:
			var target = sector.get_node("payroll_"+key)
			var hit = game.ray(player.camera.global_position, target.global_position+Vector3.UP*.14, [player.get_rid()])
			if hit.get("collider")!=target:
				printerr("Sightline blocked ", key, " at ", p, " by ", hit.get("collider"))
				return false
			print("Visible ", key, " from ", p)
	for key in ["phone", "typewriter"]:
		var part = sector.get_node("payroll_"+key)
		var item: String = LOOT[key]
		var count: int = game.bag.count(item)
		if not await walk(Vector2(part.global_position.x, spot(69,-74).z), null, true):
			return false
		player.camera.look_at(part.global_position+Vector3.UP*.1)
		print("At payroll ", key, " ", game.focus())
		if game.focus()!="Salvage "+item or not game.interact() or game.bag.count(item)!=count+1:
			return false
		player.camera.rotation = Vector3.ZERO
		await physics_frame
	if not await through([[67.06,-74],[64,-73],[64,-64],[74.5,-61],[74.5,-48],[74.5,-38],[78,-38],[78,-5],[90,-5]]):
		return false
	var saved: Dictionary = game.saves.deltas.changes()
	if saved.get("dealey",{}).get("dealey_corporate_vault_18",{}).get("kind")!="opened":
		return false
	for key in LOOT:
		if saved.dealey.get("dealey_payroll_"+key,{}).get("kind")!="looted":
			return false
	var text := JSON.stringify(game.saves.snapshot(),"",true,true)
	if not game.saves.restore(text) or not await stream():
		return false
	if game.saves.deltas.changes()!=saved or sector.has_node("corporate_vault_18"):
		return false
	for id in FURNITURE+DESKTOP:
		if sector.has_node("payroll_"+id)==LOOT.has(id):
			return false
	return true


func run() -> void:
	if OS.has_environment("BRAZOS_TRACE"):
		trace = FileAccess.open(OS.get_environment("BRAZOS_TRACE"), FileAccess.WRITE)
		trace.store_line("physics_tick,mode,x,y,z")
	var zone = load("res://main.tscn").instantiate()
	root.add_child(zone)
	for i in 15:
		await physics_frame
	game = zone.get_node("Game")
	for child in game.player.get_children():
		if child.get_script()==preload("res://gameplay/player_input.gd"):
			child.process_mode=Node.PROCESS_MODE_DISABLED
	world = game.corridor
	var mail=preload("res://beta/dispatch.gd").new()
	root.add_child(mail)
	mail.add_child(mail.ledger)
	mail.add_child(mail.chime)
	mail.setup(game)
	var ok := await route()
	mail.queue_free()
	await process_frame
	print("PASS Dealey payroll walk, vault, salvage, save and restream" if ok else "FAIL Dealey payroll", " at ", game.player.position, " ticks ", steps)
	quit(0 if ok else 1)
