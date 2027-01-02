extends SceneTree
# The reflection atlas must hold every room probe that can be open at once, with
# some to spare. Each slot costs video memory whether or not it is used.
# godot --headless --path src -s res://tests/reflection_slots.gd
const Garden = preload("res://world/garden.gd")
const ROOMY := ["vehicle_bay","travel_store","military_hangar","wooden_hall"]
const SPARE := 8


func _initialize() -> void:
	run.call_deferred()


# The reach room_probe.gd keeps a probe open for.
func reach(size: Vector3) -> float:
	return size.length()*.5+18


func run() -> void:
	var zone = load("res://main.tscn").instantiate()
	root.add_child(zone)
	await process_frame
	var bays: Array = zone.get_node("RoundhouseBays").find_children("*","ReflectionProbe",true,false)
	# Every room along the road, as [place, reach].
	var rooms := []
	var folder: String = preload("res://content_path.gd").file("zones")
	for file in DirAccess.get_files_at(folder):
		var data = JSON.parse_string(FileAccess.get_file_as_string(folder.path_join(file)))
		if not data is Dictionary or not data.has("objects") or not data.get("xz") is Array:
			continue
		for thing in data.objects:
			var key := String(thing.get("asset_tag","")).get_slice(".",1)
			var size := Vector3.ZERO
			if key in Garden.ROOMS:
				size = Garden.ROOMS[key][1]
			elif key.ends_with("_shop") or key in ROOMY:
				var box: Array = thing.fallback_greybox.size
				size = Vector3(box[0],box[1],box[2]).max(Vector3(30,8,18))
			if size!=Vector3.ZERO:
				rooms.append([Vector2(data.xz[0]+thing.transform.pos[0],data.xz[1]+thing.transform.pos[2]),reach(size)])
	var most := 0
	for room in rooms:
		for step in 25:
			var at: Vector2 = room[0]+Vector2(step%5-2,step/5-2)*room[1]*.45
			most = maxi(most,rooms.filter(func(other): return at.distance_to(other[0])<other[1]).size())
	var slots := int(ProjectSettings.get_setting("rendering/reflections/reflection_atlas/reflection_count"))
	var need := maxi(bays.size(),most)
	var ok := bays.size()>0 and rooms.size()>10 and slots>=need+SPARE
	print("%s slots=%d roundhouse=%d rooms_on_the_road=%d most_open_at_once=%d" % ["PASS" if ok else "FAIL",slots,bays.size(),rooms.size(),most])
	print("REFLECTION_SLOTS passed=%d failed=%d" % [int(ok),int(not ok)])
	quit(0 if ok else 1)
