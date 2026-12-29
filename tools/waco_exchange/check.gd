extends "res://tests/brazos_cutout.gd"

func run() -> void:
	var zone = load("res://main.tscn").instantiate()
	root.add_child(zone)
	for i in 15:
		await physics_frame
	game = zone.get_node("Game")
	var player = game.player
	for child in player.get_children():
		if child.get_script()==preload("res://gameplay/player_input.gd"):
			child.process_mode = Node.PROCESS_MODE_DISABLED
	var w = game.corridor
	var market := Vector3(927.13,w.relief.grade(927.13,-9515.43),-9515.43)
	market += w.position
	player.position = market+Vector3(-7,1,0)
	w.refresh(player.position)
	for i in 6400:
		await physics_frame
		if w.sectors.loaded.has("waco_bridge") and not w.sectors.busy() and player.is_on_floor():
			break
	if w.sectors.busy() or not player.is_on_floor() or not w.sectors.loaded.has("waco_bridge") or not w.wayside.active.has(16):
		printerr("Market or Waco missing")
		quit(1)
		return
	var sector = w.sectors.loaded.waco_bridge
	var ok := true
	for key in ["coach","inbound","sealed","outbound","returns"]:
		var body = sector.get_node("exchange_"+key)
		print(key," ",body.global_position," ",body.get_meta("resolved_path"))
		if body.get_meta("placeholder_pending") or body.find_children("*","CollisionShape3D",true,false).is_empty():
			ok = false
		var triangles := 0
		var mapped := 0
		for mesh in body.get_node("VisualRoot").find_children("*","MeshInstance3D",true,false):
			triangles += mesh.mesh.get_faces().size()/3
			for surface in mesh.mesh.get_surface_count():
				var mat = mesh.get_active_material(surface)
				# The source uses flat glass and two emissive signal materials.
				if key=="coach" and mat is BaseMaterial3D and mat.resource_name in ["glass","red","lamp"]:
					continue
				if not mat is BaseMaterial3D or not mat.albedo_texture or not mat.normal_texture:
					printerr("Material incomplete ",key," ",surface," ",mat)
					ok = false
				else:
					mapped+=1
		if mapped==0:
			ok = false
		print("Triangles ",key," ",triangles)
		if triangles!=(62394 if key=="coach" else 560):
			ok = false
		if key=="coach":
			for axle in [-8.25,-5.75,5.768,8.237]:
				for side in [-.75,.75]:
					var point: Vector3 = body.global_position+Vector3(side,0,axle)
					var gap: float = point.y-w.terrain.data.get_height(point)
					print("Wheel gap ",gap)
					if not is_finite(gap) or absf(gap)>.05:
						ok = false
		else:
			var p: Vector3 = body.global_position
			var hit = game.ray(p+Vector3.UP*.06,p-Vector3.UP*.25,[body.get_rid()])
			if not hit or absf(hit.position.y-p.y)>.012:
				printerr("No support ",key," ",hit)
				ok = false
	var anchor = w.wayside.active[16]
	for point in [Vector2(-2.35,2.48),Vector2(2.35,2.48),Vector2(4,2.48),Vector2(4,-.9),Vector2(-4,-.9),Vector2(-4,2.48),Vector2(0,5)]:
		var at: Vector3 = anchor.to_global(Vector3(point.x,0,point.y))
		if not await walk(Vector2(at.x,at.z),null,true):
			printerr("Access blocked ",player.position)
			ok = false
			break
	var car = game.car
	player.position = car.position+Vector3(1.6,-.52,0)
	if not car.enter_vehicle():
		quit(1)
		return
	var start: Vector3 = w.position+w.roads[0].at_north(9480)+Vector3(4,.85,0)
	car.position = start
	car.rotation = Vector3(0,PI+.04,0)
	car.linear_velocity = Vector3.ZERO
	car.angular_velocity = Vector3.ZERO
	w.refresh(car.position)
	car.drive(Vector2(0,.8))
	for tick in 520:
		await physics_frame
		if car.position.z<market.z-25:
			break
	car.drive(Vector2.ZERO,true)
	print("Northbound ",start," to ",car.position)
	if car.position.z>=market.z-25 or absf(car.position.x-start.x)>9 or absf(car.position.y-start.y)>5:
		ok = false
	print("Market checks ",ok," ticks ",steps)
	quit(0 if ok else 1)
