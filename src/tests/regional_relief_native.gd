extends SceneTree

const Regional = preload("res://world/regional_relief.gd")
const Relief = preload("res://world/relief.gd")
const Tiles = preload("res://world/travel_tiles.gd")
const Plan = preload("res://world/cities/plan.gd")
var failures := 0
var objects := 0
var corners := 0
var reserves: Array[Rect2] = []
var labels := PackedStringArray()
var regions: Array[Rect2] = []


func data(id: String):
	return JSON.parse_string(FileAccess.get_file_as_string(preload("res://content_path.gd").file("zones/"+id+".json")))


func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		if failures<10:
			printerr(label)


func reserve(box: Rect2, label: String) -> void:
	reserves.append(box)
	labels.append(label)


func protect(profile, depot: Vector2, stops: Array) -> void:
	for area in Plan.AREAS.values():
		reserve(Rect2(area.position+depot,area.size).grow(48),"city")
	for city in profile.urban.values():
		for site in city.sites:
			reserve(Rect2(depot+Vector2(site[0],site[1]),Vector2.ZERO).grow(32),"city lot")
		for crater in city.impacts:
			reserve(Rect2(depot+Vector2(crater[0],crater[1]),Vector2.ZERO).grow(1.24*crater[2]+24),"rim")
	for river in profile.crossings:
		reserve(Rect2(Vector2(river.x-440,river.z-175),Vector2(880,350)).grow(24),"bridge")
	for pad in Relief.PADS:
		var extent := Vector2(pad.z,pad.w)
		reserve(Rect2(depot+Vector2(pad.x,pad.y)-extent,extent*2).grow(64),"pad")
	# Both authored terrain loops and the spur in eden/approach.gd.
	reserve(Rect2(80,-2096,480,472).grow(32),"Eden")
	for sector in data("sector_index").sectors:
		var base := depot+Vector2(sector.xz[0],sector.xz[1])
		var radius: int = {"boneyard":1024,"cota":232,"wattz":210,"nukees":205,
			"dealey":205,"poseidon":205}.get(sector.id,180)
		reserve(Rect2(base,Vector2.ZERO).grow(radius),sector.id)
		var spawn: Array = sector.vehicle_spawn
		reserve(Rect2(base+Vector2(spawn[0],spawn[2]),Vector2.ZERO).grow(48),sector.id+" arrival")
		# Scale before enclosing the authored box at every yaw.
		for obj in data(sector.id).objects:
			var t: Dictionary = obj.transform
			var size: Array = obj.fallback_greybox.size
			var half := Vector2(size[0]*t.scale[0],size[2]*t.scale[2]).length()*.5
			reserve(Rect2(base+Vector2(t.pos[0],t.pos[2]),Vector2.ZERO).grow(half+32),obj.instance_id)
			objects += 1
	for stop in JSON.parse_string(FileAccess.get_file_as_string("res://world/north/stops.json")):
		for item in stop.items:
			reserve(Rect2(Vector2(item[2],-item[3]),Vector2.ZERO).grow(64),stop.id)
	for site in stops:
		var center := Vector2(site.x,site.z)
		reserve(Rect2(center,Vector2.ZERO).grow(80),site.kind)
		if site.kind=="board":
			continue
		for rect in [Rect2(-14,-11.5,28,23),Rect2(-21,-15.5,42,31),Rect2(-22,10,44,13)]:
			for corner in [rect.position,rect.end,Vector2(rect.end.x,rect.position.y),Vector2(rect.position.x,rect.end.y)]:
				var at: Vector2 = center+corner.rotated(-site.yaw)
				check(at.distance_to(center)<32 and (at-center).rotated(site.yaw).distance_to(corner)<.002,"waystop axes")
				reserve(Rect2(at,Vector2.ZERO).grow(24),"rotated driveway")
				corners += 1
	check(stops.size()==39 and corners==300,"waystops")
	print("objects=",objects," stops=",stops.size()," rotated corners=",corners)


func survey(box: Rect2) -> void:
	for i in reserves.size():
		if box.intersects(reserves[i],true):
			check(false,labels[i]+" "+str(box))


# Check the actual terrain_node inputs including authored cuts. The
# envelope is over the whole collision field, not just modified vertices.
func collision_fields(original, profile, offsets: Dictionary, depot: Vector2) -> Dictionary:
	var fields := {}
	for p: Vector2i in offsets:
		for dx in [-1,1]:
			for dz in [-1,1]:
				var index := Vector2i(((Vector2(p)+Vector2(dx,dz)-depot)/128.).floor())
				fields[index] = true
	var blocks := 0
	var held := 0
	for key: Vector2i in fields:
		var start := Vector2i(depot)+key*128
		survey(Rect2(Vector2(start),Vector2(128,128)))
		var old := PackedFloat32Array()
		var revised := PackedFloat32Array()
		for j in 17:
			for i in 17:
				var p := start+Vector2i(i,j)*8
				old.append(original.terrain_node(p.x,p.y))
				revised.append(profile.terrain_node(p.x,p.y))
		var stable: bool = Array(old).min()==Array(revised).min() and Array(old).max()==Array(revised).max()
		for j in range(0,16,2):
			for i in range(0,16,2):
				var a := []
				var b := []
				for z in 3:
					var k: int = (j+z)*17+i
					a.append_array(Array(old.slice(k,k+3)))
					b.append_array(Array(revised.slice(k,k+3)))
				if a.max()-a.min()>4.80001:
					held += 1
					check(a==b and stable,"steep block")
				elif a!=b:
					check(b.max()-b.min()<=4.80001,"quantization span")
					blocks += 1
	print("fields=",fields.size()," edited blocks=",blocks," steep blocks held=",held)
	return fields


func check_surface(profile) -> void:
	var map := Regional.mask(profile)
	check(map.get_data_size()<=900000 and not map.has_mipmaps(),"mask budget")
	var bands := {}
	var counts := [0,0,0]
	var area := 0.
	for row in profile.pastures:
		var uv: Vector2 = (row[0]-Regional.MINIMUM)/Regional.TEXEL
		check(map.get_pixelv(Vector2i(uv.round()))[row[5]]>.99,"habitat")
		counts[row[5]] += 1
		area += row[1].x*row[1].y*4.
		var band := floori(-row[0].y/500.)
		bands[band] = bands.get(band,0)+1
		check(bands[band]<=4,"section budget")
	check(bands.size()==28,"longitudinal coverage")
	# A linear tap influences its four adjoining cells. Require the
	# entire footprint to be in the surveyed box, not just the texel.
	var pixels := 0
	for y in map.get_height():
		for x in map.get_width():
			if map.get_pixel(x,y)==Color.BLACK:
				continue
			var point := Regional.MINIMUM+Vector2(x,y)*Regional.TEXEL
			var safe := false
			for box in regions:
				if box.encloses(Rect2(point,Vector2.ZERO).grow(Regional.TEXEL)):
					safe = true
					break
			check(safe,"surface escape "+str(point))
			pixels += 1
	print("habitats=",counts," bands=",bands.size()," envelope m2=",area," texels=",pixels)


func _initialize() -> void:
	var plan: Dictionary = data("i35_corridor")
	var stops: Array = JSON.parse_string(FileAccess.get_file_as_string("res://world/waystops.json"))
	var profile := Relief.new(plan)
	var depot := Vector2(profile.depot.x,profile.depot.z)
	protect(profile,depot,stops)
	for row in Regional.WINDOWS:
		var box := Rect2(row[0]-row[1],row[1]*2)
		survey(box)
		for other in regions:
			check(not box.intersects(other),"overlap")
		regions.append(box)
		check(Regional.clear_window(box,plan,stops),"route or pullout "+str(row[0]))
		var changed := plan.duplicate(true)
		changed.access = [[row[0].x-500,row[0].y],[row[0].x+500,row[0].y]]
		check(not Regional.clear_window(box,changed,stops),"route change")
	var start := Time.get_ticks_usec()
	var offsets := Regional.bake(profile,stops,[])
	print("windows=",Regional.WINDOWS.size()," objects=",objects," nodes=",offsets.size()," bake_us=",Time.get_ticks_usec()-start)
	check(offsets.size()>300 and offsets.size()<=60000,"sparse bound")
	# Reject all windows on the reference profile before the first
	# foundation height is sampled. Keep the real road curves below.
	var control := plan.duplicate(true)
	control.access = [[-2600,-15000],[2600,500]]
	var original := Relief.new(control)
	original.prepare_pads(stops)
	check(original.pastures.is_empty() and original.regional.is_empty(),"baseline")
	profile.prepare_pads(stops)
	check_surface(profile)
	for model in [original,profile]:
		preload("res://world/eden/approach.gd").grade_spur({"plan":plan,"relief":model})
	check(profile.regional==offsets,"determinism")
	# Every point on a 2 m baked segment lies within 2 m of a sample.
	# 48 m covers 8 m half deck + 5 m mask + 2 m sample + two full
	# 8 m cell diagonals. Thus both triangles and their neighbours are
	# outside the entire support, independent of the diagonal chosen.
	for row in Regional.WINDOWS:
		var box := Rect2(row[0]-row[1],row[1]*2)
		check(row in profile.pastures,"inactive window "+str(row[0]))
	var fields := collision_fields(original,profile,offsets,depot)
	for key in offsets:
		var inside := false
		for box in regions:
			if box.has_point(Vector2(key)):
				inside = true
				break
		check(inside,"outside surveyed support")
	check(profile.terrain_offsets==original.terrain_offsets and profile.foundations==original.foundations,"aprons")
	for key in profile.terrain_offsets:
		check(not offsets.has(key),"driveway")
	for x in range(-600,601,8):
		for z in range(-600,601,8):
			var p := Vector2i(depot)+Vector2i(x,z)
			check(profile.terrain_node(p.x,p.y)==original.terrain_node(p.x,p.y),"Temple and yard")
	var samples := 0
	var bands: Array[Rect2] = []
	for box in regions:
		bands.append(box.grow(48))
	for id in Regional.ROUTES:
		var road = preload("res://world/railway.gd").new() if id.begins_with("rail") else preload("res://world/highway.gd").new()
		if id=="rail_north":
			road.tracks = 2
		road.build(plan[id],16 if id=="i35" else 10,profile)
		for p in road.samples:
			var at := Vector2(p.x,p.z)
			for band in bands:
				if band.has_point(at):
					check(false,id+" band")
			for dx in [-48,48]:
				for dz in [-48,48]:
					var tile := Vector2i(((at+Vector2(dx,dz)-depot)/128.).floor())
					if fields.has(tile):
						check(false,id+" collision field "+str(tile))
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
	check(samples==33657,"route sample census")
	print("route samples=",samples)
	print("REGIONAL_FAILURES ",failures)
	quit(int(failures>0))
