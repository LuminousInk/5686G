extends SceneTree

const Witness = preload("res://tests/north_suburbs_witness.gd")
const Provider = preload("res://world/north/suburbs/provider.gd")
const Houses = preload("res://world/north/suburbs/houses.gd")
const Lanes = preload("res://world/north/suburbs/lanes.gd")
const Plan = preload("res://world/north/suburbs/plan.gd")
const Relief = preload("res://world/relief.gd")
const Content = preload("res://content_path.gd")
const City = preload("res://world/cities/plan.gd")
const Highway = preload("res://world/highway.gd")
const Railway = preload("res://world/railway.gd")
var failures := 0
var plan: Dictionary
var relief: Relief
var roads := []
var stops: Array
var position: Vector3
var terrain
var game := {"town":null}


func check(ok: bool, reason: String) -> void:
	if not ok:
		printerr("NORTH_SUBURBS_FAIL ",reason)
		failures += 1


func data(path: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(Content.file(path+".json")))


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	plan = data("zones/i35_corridor")
	plan.sectors = data("zones/sector_index").sectors
	relief = Relief.new(plan)
	stops = JSON.parse_string(FileAccess.get_file_as_string("res://world/waystops.json"))
	relief.prepare_pads(stops)
	for lane in ["i35","sh130","access","rail_south","rail_north","nw","chalk","se","sw"]:
		var road = Railway.new() if lane.begins_with("rail") else Highway.new()
		if lane=="rail_north":
			road.tracks = 2
		road.build(plan[lane],16 if lane=="i35" else 10,relief)
		roads.append(road)
	position = -relief.depot
	var city := City.new()
	city.setup(self)
	var census := {}
	for name in ["dfw","waco"]:
		var out := {}
		city.generate(name,out,Vector2.ZERO)
		census[name] = out.tiles
		print("Canonical ",name," parcels=",out.total)
	var resolver := preload("res://world/asset_tag_resolver.gd").new(data("assets/archive_manifest"))
	var refs: Dictionary = resolver.references
	check(Plan.bound(refs),"archive house identity and scale")
	check(not Plan.bound({}),"missing binding")
	var altered := refs.duplicate(true)
	altered[Plan.RUIN].provider_id = refs[Plan.CABIN].provider_id
	check(not Plan.bound(altered),"swapped source")
	var installed := 0
	for code: String in Plan.SOURCES:
		var spec := Houses.spec(code)
		var role: Dictionary = Houses.MODELS[code]
		check(spec.ls_tag==code and spec.mesh_path==role.path,"prepared house path")
		check(role.sha256.length()==64 and role.sha256.is_valid_hex_number(false),"digest")
		if FileAccess.file_exists(role.path):
			installed += 1
			check(FileAccess.get_sha256(role.path)==role.sha256,code+" source digest")
			check(resolver.lookup(spec)==role.path,code+" prepared role")
			check(Houses.current_import(role.path),code+" native import")
		else:
			check(Houses.bake(code).is_empty(),"no alternate geometry")
	var stock := Houses.stock(resolver)
	if installed<2:
		check(stock.is_empty(),"no partial palette")
	else:
		check(stock.size()==2,"both fitted architecture selections")
		for code: String in stock:
			var selected: Dictionary = stock[code]
			check(selected.shape.get_faces()==selected.mesh.get_faces(),code+" collision geometry")
			print("Fitted ",code," bounds=",selected.bounds," upper cover=",selected.cover,
				" triangles=",selected.mesh.get_faces().size()/3," surfaces=",selected.mesh.get_surface_count())
	print("Prepared house files=",installed,"/",Plan.SOURCES.size())
	var provider := Provider.new()
	var started := Time.get_ticks_usec()
	var prepared := provider.prepare(self)
	print("NORTH_PROFILE standalone prepare_usec=",Time.get_ticks_usec()-started," without house import or publish")
	check(prepared and provider.districts.size()==3,"district preparation")
	if prepared and stock.size()==2:
		check(Witness.profile_publication(root,position,provider,stock),"qualified publish")
	var landscape := preload("res://world/landmarks.gd").new(self)
	var occupied := []
	var ids := {}
	var cache := {}
	for id: String in Plan.BLOCKS:
		var district := Plan.layout(id)
		var atlas: Dictionary = relief.urban[district.city]
		check(connected(district.paths),id+" disconnected path")
		check(nearest_place(Plan.BLOCKS[id].centre)==district.place,id+" atlas locality")
		var ruined := 0
		var bounds := Rect2(Plan.BLOCKS[id].centre,Vector2.ZERO)
		for path in district.paths:
			bounds = bounds.expand(path.start).expand(path.end)
		var closest := INF
		var worst := 0.
		var steepest := 0.
		var nearest := INF
		var join: Vector2 = district.paths[0].start
		check(atlas_clear(atlas,district.lots),id+" existing street clearance")
		for line in atlas.roads:
			for i in range(2,line.size(),2):
				var a := Vector2(line[i-2],line[i-1])
				var b := Vector2(line[i],line[i+1])
				nearest = minf(nearest,join.distance_to(Geometry2D.get_closest_point_to_segment(join,a,b)))
		check(nearest<.002,id+" atlas approach")
		for lot: Dictionary in district.lots:
			var p: Vector2 = lot.xz
			bounds = bounds.expand(p-Plan.HALF_LOT).expand(p+Plan.HALF_LOT)
			var pad := Plan.support(relief,lot,cache)
			worst = maxf(worst,pad.burial)
			steepest = maxf(steepest,pad.slope)
			ruined += int(lot.ls_tag==Plan.RUIN)
			check(lot.ls_tag in Plan.SOURCES and not ids.has(lot.instance_id),lot.instance_id)
			ids[lot.instance_id] = true
			var pose: Transform3D = pad.pose
			check(pose.is_finite() and is_equal_approx(pose.basis.determinant(),1.),lot.instance_id+" scale")
			check(p.direction_to(lot.curb)==lot.front and pose.basis.z.z*lot.front.y>.99,lot.instance_id+" orientation")
			for other: Vector2 in occupied:
				check(p.distance_to(other)>=14.,lot.instance_id+" duplicate/overlap")
			occupied.append(p)
			check(not city.reserved(p),lot.instance_id+" corridor")
			for old in census[district.city].values():
				for site in old:
					closest = minf(closest,p.distance_to(Vector2(site[0])))
			var size: Vector3 = Houses.MODELS[lot.ls_tag].size
			var box := pose*AABB(Vector3(-.5,0,-.5)*size,size)
			var projection := Rect2(Vector2(box.position.x,box.position.z),Vector2(box.size.x,box.size.z))
			var pad_area := Rect2(p-Plan.HALF_LOT,2.*Plan.HALF_LOT).grow(.1)
			for route: Dictionary in district.paths:
				var zone := Lanes.rect(route)
				check(not zone.intersects(pad_area),lot.instance_id+" "+route.kind)
				check(not zone.intersects(projection.grow(.04)),lot.instance_id+" tilted "+route.kind)
		var cell := floori((position.z-Plan.BLOCKS[id].centre.y)/plan.chunk)
		var packet: Dictionary = provider.districts[cell]
		check(packet.id==id and packet.homes[Plan.RUIN].size()==ruined,id+" chunk ownership")
		await check_lanes(district,packet)
		check(closest>24.,id+" existing parcels")
		check(scatter_clear(landscape,bounds.grow(4.)),id+" rock/trunk collision")
		print("NORTH_SUBURBS ",id," nearest_parcel=",closest," lots=",district.lots.size()," ruins=",ruined,
			" paths=",district.paths.size()," max_burial=",worst," max_grade=",steepest)
		check(worst<.25 and steepest<.13,id+" terrain")
		check(ruined*10==district.lots.size()*7,id+" ruin count")
	check(ids.size()==100,"expected residential census")
	provider.free()
	for road in roads:
		road.free()
	print("NORTH_SUBURBS_NATIVE failures=",failures," qualified roles=",stock.size())
	quit(int(failures>0))


# A five-texel road stroke in the DFW survey extends up to 9.6 m from
# its centre. Keep the whole 8 x 10 m pad and a verge outside that stroke.
func atlas_clear(atlas: Dictionary, lots: Array) -> bool:
	for layer in ["roads","edges"]:
		var margin := 18. if layer=="roads" else 12.
		for line in atlas[layer]:
			for i in range(2,line.size(),2):
				var a := Vector2(line[i-2],line[i-1])
				var b := Vector2(line[i],line[i+1])
				for lot: Dictionary in lots:
					var p: Vector2 = lot.xz
					if p.distance_to(Geometry2D.get_closest_point_to_segment(p,a,b))<margin:
						return false
	return true


# Use the existing obstacle builders. Check each triangle's projected
# bounds, including long edges whose three corners lie outside the block.
func scatter_clear(landscape, bounds: Rect2) -> bool:
	var first := floori((position.z-bounds.end.y)/plan.chunk)-1
	var last := floori((position.z-bounds.position.y)/plan.chunk)+1
	var clear := true
	for cell in range(first,last+1):
		var section := Node3D.new()
		landscape.scatter(section,cell,plan.chunk)
		for collision in section.find_children("*","CollisionShape3D",true,false):
			if collision.disabled or not collision.shape is ConcavePolygonShape3D:
				continue
			var faces: PackedVector3Array = collision.shape.get_faces()
			var pose: Transform3D = collision.get_parent().transform*collision.transform
			for i in range(0,faces.size(),3):
				var a: Vector3 = pose*faces[i]+position
				var rect := Rect2(Vector2(a.x,a.z),Vector2.ZERO)
				for j in [1,2]:
					var b: Vector3 = pose*faces[i+j]+position
					rect = rect.expand(Vector2(b.x,b.z))
				if bounds.intersects(rect,true):
					clear = false
		section.free()
	return clear


func check_lanes(district: Dictionary, packet: Dictionary) -> void:
	var cache := {}
	var street := Lanes.body_for(packet.mesh,packet.shape)
	street.position = packet.origin
	root.add_child(street)
	await physics_frame
	await physics_frame
	var space := street.get_world_3d().direct_space_state
	var count := 0
	var highest := 0.
	var visual: Mesh = street.get_child(0).mesh
	var shape: ConcavePolygonShape3D = street.get_child(1).shape
	var top_vertices := 0
	for i in 3:
		top_vertices += visual.surface_get_array_index_len(i)
	check(visual.get_surface_count()==4 and top_vertices==shape.get_faces().size(),district.id+" deck-only collision")
	for vertex: Vector3 in shape.get_faces():
		var q := street.position+vertex
		var floors := Plan.heights(relief,Vector2(q.x,q.z),cache)
		var gap := q.y-maxf(floors.x,floors.y)
		check(absf(gap-Lanes.LIFT)<.002,district.id+" deck vertex")
		highest = maxf(highest,q.y-minf(floors.x,floors.y))
	check(highest<Lanes.LIP-.03,district.id+" shoulder height")
	for path in district.paths:
		var steps := ceili(path.start.distance_to(path.end))
		for i in steps:
			var p: Vector2 = path.start.lerp(path.end,(i+.5)/steps)
			var h := Plan.heights(relief,p,cache)
			var top := Vector3(p.x,maxf(h.x,h.y)+Lanes.LIFT,p.y)
			var ray := PhysicsRayQueryParameters3D.create(top+Vector3.UP,top-Vector3.UP)
			var hit := space.intersect_ray(ray)
			check(hit.get("collider")==street and absf(hit.position.y-top.y)<.003,
				"%s %s deck at %s"%[district.id,path.kind,p])
			count += 1
	print("Jolt ",district.id," ground rays=",count," deck triangles=",shape.get_faces().size()/3," maximum lip=",highest)
	street.free()


func nearest_place(centre: Vector2) -> String:
	var map: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://world/texas.json"))
	var best := INF
	var label := ""
	for place in map.places:
		var distance := centre.distance_to(Vector2(place[2]+position.x,position.z-place[3]))
		if distance<best:
			best = distance
			label = place[0]
	return label


# Starting at the atlas approach, a continuous strip at least one metre
# across must connect every front walk, car pad and rear access.
func connected(paths: Array) -> bool:
	var pending := [0]
	var visited := {0:true}
	var areas := []
	for path in paths:
		areas.append(Lanes.rect(path))
	while not pending.is_empty():
		var a: Rect2 = areas[pending.pop_back()]
		for index in areas.size():
			if visited.has(index):
				continue
			var b: Rect2 = areas[index]
			var overlap := a.end.min(b.end)-a.position.max(b.position)
			if minf(overlap.x,overlap.y)>=-.001 and maxf(overlap.x,overlap.y)>=1.:
				pending.append(index)
				visited[index] = true
	return visited.size()==areas.size()
