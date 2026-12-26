extends SceneTree
func _initialize() -> void:
	call_deferred("run")
func wait_sector(stream, sector: String) -> bool:
	var at: Vector3 = stream.location(sector,[0,0,0])
	stream.request(at)
	for i in 240:
		await process_frame
		if stream.loaded.has(sector) and not stream.building.has(sector):
			return true
	return false
func find_instance(stream, sector: String, key: String) -> Node3D:
	if not stream.loaded.has(sector):
		return null
	for n in stream.loaded[sector].get_children():
		if n.get_meta("instance_id","")==key:
			return n
	return null
func run() -> void:
	var zone := (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(zone)
	for i in 15:
		await physics_frame
	var game = zone.get_node("Game")
	game.corridor.set_physics_process(false)
	game.player.set_physics_process(false)
	var stream = game.corridor.sectors
	var outcomes := []
	var all_ok := true
	for row in [["belton","belton_water_07","water","LS-6112B4C1B4"],["mart","mart_water_09","water","LS-6112B4C1B4"],["comanche_peak","comanche_peak_circuitry_06","circuitry","LS-7E904C6F73"],["nukees","nukees_rubber","rubber","LS-4B89632273"]]:
		var loaded: bool = await wait_sector(stream,row[0])
		var part := find_instance(stream,row[0],row[1]) if loaded else null
		var resolved: bool = part != null and part.get_meta("resolved_path","")=="res://assets/archive/"+row[3]+".glb"
		var focus := ""
		if part:
			var c: CollisionShape3D = part.find_children("*","CollisionShape3D",true,false)[0]
			var center: Vector3 = c.global_position
			for offset in [Vector3(0,0,1.1),Vector3(1.1,0,0),Vector3(0,0,-1.1),Vector3(-1.1,0,0)]:
				game.player.global_position = part.global_position+offset
				game.player.camera.look_at(center)
				await physics_frame
				if game.aim(3.5)==part:
					focus=game.focus()
					break
		var before: int = game.bag.count(row[2])
		var collected := bool(part!=null and focus=="Salvage "+row[2] and game.interact())
		var delta: int = game.bag.count(row[2])-before
		var once := bool(collected and not game.interact() and game.bag.count(row[2])==before+1)
		var saved_id: bool = row[1] in game.progress.salvaged
		stream.request(Vector3(0,0,-9000))
		await process_frame
		var revisit: bool = await wait_sector(stream,row[0])
		var absent := revisit and find_instance(stream,row[0],row[1])==null
		var ok: bool = resolved and collected and delta==1 and once and saved_id and absent
		all_ok=all_ok and ok
		outcomes.append({"id":row[1],"resolved":resolved,"focus":focus,"collected":collected,"delta":delta,"once":once,"saved_id":saved_id,"absent_after_revisit":absent,"ok":ok})
	print("SALVAGE_WITNESS ",JSON.stringify(outcomes))
	quit(0 if all_ok else 2)
