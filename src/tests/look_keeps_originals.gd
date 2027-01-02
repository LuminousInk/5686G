extends SceneTree
# godot --headless --path src -s res://tests/look_keeps_originals.gd
# A build with the owner's own art keeps it: the look's pieces stay away there, and the light, the ground and the road go on.
const ContentPath = preload("res://content_path.gd")
const Originals = preload("res://world/look/originals.gd")
var bad := 0
var good := 0


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, what: String) -> void:
	print("  " if ok else "FAIL ",what)
	if ok:
		good += 1
	else:
		bad += 1


func ride(zone: Node, world, at: Vector3, n: int) -> void:
	for i in n:
		zone.get_node("Game").player.position = at
		world.look.update(at)
		await physics_frame


func run() -> void:
	var zone = load("res://main.tscn").instantiate()
	root.add_child(zone)
	for i in 4:
		await process_frame
	var world = zone.get_node("Game").corridor
	zone.get_node("Player").process_mode = Node.PROCESS_MODE_DISABLED
	var ids: Array = world.look.places.keys()
	check(ids.all(func(id): return not Originals.owns(world,id)),"without their art, every one of the %d places has its look" % ids.size())

	# The rebuilt cities.
	world.relief.antone = true
	check(Originals.owns(world,"mission") and Originals.owns(world,"river_walk") and not Originals.owns(world,"stockyards"),"the rebuilt San Antonio is theirs, and only that")
	world.relief.antone = false
	world.relief.austin = true
	check(Originals.owns(world,"capitol"),"and so is the rebuilt Austin")
	world.relief.austin = false

	# Their models in the slots of a place.
	var resolver = world.resolver
	for id: String in ["stockyards","dealey","belton"]:
		var rows: Array = JSON.parse_string(FileAccess.get_file_as_string(ContentPath.file("zones/"+id+".json"))).objects
		resolver.mounted["res://archive/nothing_of_this_place.glb"] = true
		check(not Originals.owns(world,id),id+": a model for somewhere else changes nothing")
		for i in rows.size():
			if i>=rows.size()*.2:
				break
			resolver.mounted[rows[i].mesh_path] = true
		var few: int = rows.filter(func(row): return resolver.lookup(row)!="").size()
		check(Originals.owns(world,id)==(few>=rows.size()*Originals.SHARE),id+": %d of %d slots decide it" % [few,rows.size()])
		for row: Dictionary in rows:
			resolver.mounted[row.mesh_path] = true
		check(Originals.owns(world,id),id+": with its slots filled it is theirs")
		resolver.mounted.clear()

	# One model of theirs among ours.
	var own := Node3D.new()
	own.set_meta("resolved_path","res://archive/thing.glb")
	var part := MeshInstance3D.new()
	part.mesh = BoxMesh.new()
	part.mesh.material = StandardMaterial3D.new()
	own.add_child(part)
	zone.add_child(own)
	var look = world.look.country
	look.weather(part)
	check(Originals.theirs(part) and part.get_surface_override_material(0)==null and part.material_override==null,"their flat paint isn't painted over")
	own.set_meta("resolved_path","")
	check(not Originals.theirs(part),"a plain stand-in is not theirs")
	own.set_meta("source_uid","uid")
	check(Originals.theirs(part),"a building of a rebuilt city is")
	own.queue_free()

	# A place that is theirs, with the country's light over it.
	var place = world.look.places["belton"]
	place.on = false
	var at := Vector3(place.middle.x,0,place.middle.y)
	world.refresh(at)
	for i in 30:
		await ride(zone,world,at,20)
		if world.sectors.loaded.has("belton") and not world.sectors.building.has("belton") and look.inside:
			break
	await ride(zone,world,at,200)
	check(world.sectors.loaded.has("belton") and not place.inside and not is_instance_valid(place.held) and place.kit==null,"none of the look's pieces go up there")
	check(look.inside and look.bright and world.daylight.environment.sky.sky_material is ShaderMaterial,"the light and the sky do")
	check(world.terrain.material==look.laid if "laid" in look else true,"and the ground")

	# Their north road.
	check(not Originals.north_road(11000.),"without their pack the north road is ours")
	Originals.North.country = ImageTexture.create_from_image(Image.create(4,4,false,Image.FORMAT_RGB8))
	check(Originals.north_road(11000.) and not Originals.north_road(3000.),"with it, no wrecks are laid on theirs")
	Originals.North.country = null
	print("ORIGINALS %d passed, %d failed" % [good,bad])
	quit(1 if bad else 0)
