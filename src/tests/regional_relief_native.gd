extends SceneTree

const Regional = preload("res://world/regional_relief.gd")
const Relief = preload("res://world/relief.gd")
const Tiles = preload("res://world/travel_tiles.gd")
const Plan = preload("res://world/cities/plan.gd")
var failures := 0
var objects := 0


func data(id: String):
	return JSON.parse_string(FileAccess.get_file_as_string(preload("res://content_path.gd").file("zones/"+id+".json")))


func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		if failures<10:
			printerr(label)


func survey(box: Rect2, depot: Vector2) -> void:
	# Transform each authored collision box to a yaw-independent enclosing
	# disc. Include approach space and a full ring of interpolated triangles.
	for area in Plan.AREAS.values():
		check(not box.intersects(Rect2(area.position+depot,area.size).grow(48)),"city")
	for sector in data("sector_index").sectors:
		var base := depot+Vector2(sector.xz[0],sector.xz[1])
		check(not box.grow(600 if sector.id=="boneyard" else 180).has_point(base),sector.id)
		for obj in data(sector.id).objects:
			var t: Dictionary = obj.transform
			var size: Array = obj.fallback_greybox.size
			var radius := Vector2(size[0]*t.scale[0],size[2]*t.scale[2]).length()*.5
			check(not box.grow(radius+32).has_point(base+Vector2(t.pos[0],t.pos[2])),obj.instance_id)
			objects += 1
	for stop in JSON.parse_string(FileAccess.get_file_as_string("res://world/north/stops.json")):
		for item in stop.items:
			check(not box.grow(64).has_point(Vector2(item[2],-item[3])),stop.id)


func _initialize() -> void:
	var plan: Dictionary = data("i35_corridor")
	var stops: Array = JSON.parse_string(FileAccess.get_file_as_string("res://world/waystops.json"))
	var profile := Relief.new(plan)
	var depot := Vector2(profile.depot.x,profile.depot.z)
	for row in Regional.WINDOWS:
		var box := Rect2(row[0]-row[1],row[1]*2)
		survey(box,depot)
		check(Regional.clear_window(box,plan,stops),"route or pullout "+str(row[0]))
		var changed := plan.duplicate(true)
		changed.access = [[row[0].x-500,row[0].y],[row[0].x+500,row[0].y]]
		check(not Regional.clear_window(box,changed,stops),"route change")
	var start := Time.get_ticks_usec()
	var offsets := Regional.bake(plan,stops,8)
	print("windows=",Regional.WINDOWS.size()," objects=",objects," nodes=",offsets.size()," bake_us=",Time.get_ticks_usec()-start)
	check(offsets.size()>300 and offsets.size()<1600*Regional.WINDOWS.size(),"sparse bound")
	var original := Relief.new(plan)
	original.prepare_pads(stops)
	original.regional.clear()
	original.route_nodes.clear()
	profile.prepare_pads(stops)
	check(profile.regional==offsets,"determinism")
	# Every point on a 2 m baked segment lies within 2 m of a sample.
	# 48 m covers 8 m half deck + 5 m mask + 2 m sample + two full
	# 8 m cell diagonals. Thus both triangles and their neighbours are
	# outside the entire support, independent of the diagonal chosen.
	for row in Regional.WINDOWS:
		var box := Rect2(row[0]-row[1],row[1]*2)
		check(offsets.has(Vector2i(row[0])),"inactive window "+str(row[0]))
		for river in profile.crossings:
			check(not box.grow(24).intersects(Rect2(Vector2(river.x-440,river.z-175),Vector2(880,350))),"bridge")
		for pad in Relief.PADS:
			var extent := Vector2(pad.z,pad.w)
			check(not box.grow(64).intersects(Rect2(depot+Vector2(pad.x,pad.y)-extent,extent*2)),"pad")
	for key in offsets:
		var inside := false
		for row in Regional.WINDOWS:
			if Rect2(row[0]-row[1],row[1]*2).has_point(Vector2(key)):
				inside = true
		check(inside,"outside surveyed support")
	check(profile.terrain_offsets==original.terrain_offsets and profile.foundations==original.foundations,"aprons")
	for key in profile.terrain_offsets:
		check(not offsets.has(key),"driveway")
	for x in range(-600,601,8):
		for z in range(-600,601,8):
			var p := Vector2i(depot)+Vector2i(x,z)
			check(profile.terrain_node(p.x,p.y)==original.terrain_node(p.x,p.y),"Temple and yard")
	var samples := 0
	for id in Regional.ROUTES:
		var road = preload("res://world/railway.gd").new() if id.begins_with("rail") else preload("res://world/highway.gd").new()
		road.build(plan[id],16 if id=="i35" else 10,profile)
		for p in road.samples:
			for row in Regional.WINDOWS:
				check(not Rect2(row[0]-row[1],row[1]*2).grow(48).has_point(Vector2(p.x,p.z)),id)
			check(profile.deck(p.x,p.z)==original.deck(p.x,p.z),id+" deck")
			samples += 1
		road.free()
	var tiles := {}
	for key: Vector2i in offsets:
		var delta := profile.terrain_node(key.x,key.y)-original.terrain_node(key.x,key.y)
		check(absf(delta-offsets[key])<.00001,"height")
		check(profile.grade(key.x,key.y)==profile.terrain_node(key.x,key.y),"grade")
		tiles[Vector2i(((Vector2(key)-depot)/Tiles.TILE).floor())] = true
	for key in tiles:
		start = Time.get_ticks_usec()
		var grid := Tiles.Samples.new()
		grid.bake(profile,key)
		check(grid.complete and grid.heights.size()==65536,"tile budget")
		print("tile=",key," bytes=",grid.heights.size()*4," elapsed_us=",Time.get_ticks_usec()-start)
		for p: Vector2i in offsets:
			if Vector2i(((Vector2(p)-depot)/Tiles.TILE).floor())==key:
				check(absf(grid.ground(p.x,p.y)-profile.terrain_node(p.x,p.y))<.0001,"cached")
	print("route samples=",samples)
	print("REGIONAL_FAILURES ",failures)
	quit(int(failures>0))
