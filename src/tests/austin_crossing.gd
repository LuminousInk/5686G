extends SceneTree

# Run on fresh saves with LONESTAR_MODELS unset, with LoneStarCities.pck
# alone, then with both it and LoneStarCrossing. Explicit expectations can
# also exercise an absent or rejected package without silently skipping it.
const City = preload("res://world/south/austin_stock.gd")
const MODULES := ["end_north","span","span","end_south"]
const STEP := 14.26019608-.001
const WATER := -14.7
const START := Vector3(8,-8,3400)
var cities := false
var crossing := false
var game
var world
var loader
var camera := Camera3D.new()
var rays := 0
var census := 0
var deck := []


func _initialize() -> void:
	var path := OS.get_environment("LONESTAR_MODELS")
	cities = not path.is_empty() and FileAccess.file_exists(path.path_join("LoneStarCities.pck"))
	crossing = cities and FileAccess.file_exists(path.path_join("LoneStarCrossing/9535850099.glb")) \
		and FileAccess.file_exists(path.path_join("LoneStarCrossing/9528430690.glb"))
	for mode: String in OS.get_cmdline_user_args():
		if mode in ["--owner","--cities-only","--fallback"]:
			cities = mode!="--fallback"
			crossing = mode=="--owner"
	run.call_deferred()


func fail(reason: String) -> bool:
	printerr("FAIL Austin | ",reason)
	return false


func run() -> void:
	var base := ProjectSettings.globalize_path("res://")
	loader = load(base.path_join("../tools/capture_load.gd").simplify_path())
	var zone = load("res://main.tscn").instantiate()
	root.add_child(zone)
	game = zone.get_node("Game")
	world = game.corridor
	world.set_physics_process(false)
	root.add_child(camera)
	camera.make_current()
	var success := await visit()
	if success:
		var previous = weakref(world.sectors.loaded.capitol)
		world.refresh(Vector3(8,0,1600))
		await process_frame
		await physics_frame
		if previous.get_ref() or world.sectors.loaded.has("capitol") or world.cities.active.has("austin"):
			success = fail("Capitol or Austin survived unload")
		else:
			success = await visit()
	if success:
		print("PASS Austin | visits=2 cities=",cities," bridge=",crossing," parcels=",census," Jolt rays=",rays)
	await process_frame
	quit(0 if success else 1)


func visit() -> bool:
	camera.position = START
	world.refresh(START)
	if not loader.settle(world) or not world.sectors.loaded.has("capitol"):
		return fail("sector publication")
	world.terrain.collision_target = camera
	await physics_frame
	await physics_frame
	var site: Node3D = world.sectors.loaded.capitol
	if not addresses(site) or not parcels():
		return false
	var district := site.get_node_or_null("Congress") as Node3D
	if cities!=(district!=null) or cities!=City.ready() or crossing!=world.relief.crossing:
		return fail("unexpected city pack state")
	if district:
		if not district.global_position.is_zero_approx():
			return fail("Congress shifted with sector origin")
		if not inventory(district):
			return false
	return await walk()


func addresses(site: Node3D) -> bool:
	if site.global_position.distance_to(world.sectors.location("capitol",[0,0,0]))>.01:
		return fail("sector origin")
	var data: Dictionary = game.data("zones/capitol")
	var at: Array = data.vehicle_spawn
	if Vector2(data.xz[0],data.xz[1])!=Vector2(63,3376) or Vector3(at[0],at[1],at[2])!=Vector3(-15,.92,20):
		return fail("original sector or spawn moved")
	var spawn := site.get_node_or_null("VehicleSpawn") as Marker3D
	if not spawn or spawn.global_position.distance_to(world.sectors.location("capitol",data.vehicle_spawn))>.01:
		return fail("vehicle spawn")
	var expected := {"prop.bounty_board":Vector2(39,3327),"npc.marshal_pike":Vector2(34,3328)}
	var seen := {}
	var seats := 0
	for child in site.get_children():
		if child.has_meta("instance_id"):
			var id: String = child.get_meta("instance_id")
			if seen.has(id):
				return fail("duplicate "+id)
			seen[id] = child
	for row: Dictionary in data.objects:
		var obj := seen.get(row.instance_id) as Node3D
		if not obj or obj.get_meta("asset_tag","")!=row.asset_tag:
			return fail("missing "+row.instance_id)
		if cities and row.asset_tag=="landmark.capitol_dome":
			for view in obj.find_children("*","MeshInstance3D",true,false):
				if view.mesh==City.acquire("legislature"):
					seats += 1
			if seats!=1 or obj.get_meta("source_uid","")!="aa83cc3a4cdb439a91f5dbf22361b8ad":
				return fail("Capitol mesh or provenance")
		var p := obj.global_position
		# The private university tower has moved behind the State House.
		var offset: Array = [-17,0,-137] if cities and row.id=="ut_tower_12" else row.transform.pos
		if p.distance_to(world.sectors.location("capitol",offset))>.01:
			return fail("displaced "+row.instance_id)
		if expected.has(row.asset_tag) and Vector2(p.x,p.z).distance_to(expected[row.asset_tag])<.01:
			expected.erase(row.asset_tag)
	return (data.objects.size()>=16 and expected.is_empty()) or fail("original quest addresses")


func parcels() -> bool:
	var district = world.cities.active.get("austin")
	if not district:
		return fail("Austin did not load")
	var lots := {}
	var ruined := 0
	for part in district.get_children():
		var group: Dictionary = part.get_meta("parcels")
		if part.get_meta("asset_tag")==world.cities.Plan.SLOTS[1]:
			ruined += group.size()
		for address in group:
			if lots.has(address):
				return fail("duplicate parcel "+str(address))
			lots[address] = true
	if lots.size()<=600 or lots.size()!=world.cities.totals.austin or ruined*10!=lots.size()*7:
		return fail("parcel census %d, ruined %d"%[lots.size(),ruined])
	if census and census!=lots.size():
		return fail("census changed on reload")
	census = lots.size()
	return true


func inventory(district: Node3D) -> bool:
	var pieces := 0
	var pools := 0
	var stock := City.meshes.values()
	for node in district.find_children("*","GeometryInstance3D",true,false):
		if node is MeshInstance3D and node.material_override is ShaderMaterial:
			if node.material_override.shader==preload("res://world/river.gdshader"):
				var bounds: AABB = node.global_transform*node.mesh.get_aabb()
				if absf(bounds.get_center().y-WATER)>.015 or not bounds.grow(.02).has_point(Vector3(8,WATER,3456)):
					return fail("waterline "+str(bounds))
				pools += 1
		if node is MeshInstance3D and node.mesh in stock:
			pieces += 1
		elif node is MultiMeshInstance3D and node.multimesh and node.multimesh.mesh in stock:
			var owner_body = node.get_parent()
			var instances: int = node.multimesh.instance_count
			if owner_body.find_children("*","CollisionShape3D",false,false).size()!=instances:
				return fail("missing city collisions "+str(owner_body.name))
			pieces += instances
	if pools!=int(crossing):
		return fail("unexpected pool count "+str(pools))
	var plan = load("res://world/south/congress_blocks.gd")
	var expected := 0
	for block in plan.LOTS.values():
		expected += block.size()
	if not pieces or pieces!=expected:
		return fail("placed %d of %d city source meshes"%[pieces,expected])
	var parts := []
	for body in district.find_children("*","StaticBody3D",true,false):
		if body.get_meta("module","") in MODULES:
			parts.append(body)
	if parts.size()!=(4 if crossing else 0):
		return fail("found %d bridge modules"%parts.size())
	deck.clear()
	parts.sort_custom(func(a,b): return a.global_position.z<b.global_position.z)
	for i in parts.size():
		var body: StaticBody3D = parts[i]
		var key: String = MODULES[i]
		if body.get_meta("module")!=key or body.get_meta("source_uid","")!="9535850099":
			return fail("bridge order or provenance "+str(i))
		var center := Vector3(8,-12,3456+(i-1.5)*STEP)
		if body.global_position.distance_to(center)>.09:
			return fail("bridge datum "+str(body.global_position))
		var visual := body.find_children("*","MeshInstance3D",false,false)
		var shapes := body.find_children("*","CollisionShape3D",false,false)
		if visual.size()!=1 or shapes.size()!=1 or not shapes[0].shape is ConcavePolygonShape3D:
			return fail("missing bridge geometry "+key)
		var shape: ConcavePolygonShape3D = shapes[0].shape
		var mesh: Mesh = visual[0].mesh
		if not mesh or not shape.backface_collision or shape.get_faces()!=mesh.get_faces():
			return fail("collision triangles "+key)
		# Transform the rendered triangles before testing the common seam.
		var visible := TriangleMesh.new()
		visible.create_from_faces(visual[0].global_transform*mesh.get_faces())
		deck.append(visible)
		if key=="span" and absf((visual[0].global_transform*mesh.get_aabb()).size.x-8.98)>.04:
			return fail("span width")
	print("Congress city placements=",pieces," bridge modules=",parts.size())
	return true


func ray(from: Vector3, to: Vector3) -> Dictionary:
	rays += 1
	return game.ray(from,to,[game.player.get_rid(),game.car.get_rid()])


# Sample Terrain3D's actual grid. Jolt triangulates the heightfield along
# the NW-SE diagonal. The road planner uses the opposite diagonal, which
# matters where the south bank meets the broken asphalt.
func terrain_y(p: Vector3) -> float:
	var step: float = world.terrain.vertex_spacing
	var nw := (p/step).floor()*step
	var uv := (p-nw)/step
	var se := nw+Vector3(step,0,step)
	var corner := nw+(Vector3.RIGHT if uv.x>uv.z else Vector3.BACK)*step
	var data = world.terrain.data
	return data.get_height(nw)*(1.-maxf(uv.x,uv.z))+data.get_height(se)*minf(uv.x,uv.z) \
		+data.get_height(corner)*absf(uv.x-uv.z)


func walk() -> bool:
	# Move the terrain collision focus with the probes, leaving the hero at home.
	var previous := INF
	var touched := {}
	var stations: Array[float] = []
	for tick in 357:
		stations.append(3492.-tick*.5)
	if crossing:
		# Include all three joins, even those between the half-metre samples.
		stations.append_array([3456.+STEP,3456.-STEP])
		stations.sort()
		stations.reverse()
	for tick in stations.size():
		var z := stations[tick]
		if tick%40==0:
			camera.position = Vector3(8,-7,z-10.)
			await process_frame
			await physics_frame
			await physics_frame
		var on_deck := crossing and absf(z-3456.)<=2.*STEP
		var offsets := [0.,-1.5,1.5] if on_deck else [0.]
		for dx: float in offsets:
			var point := Vector3(8.+dx,0,z)
			var ground := terrain_y(point)
			point.y = ground
			if on_deck:
				# The original lanes are cracked through the asphalt. Test the
				# visual deck at this wheel, not an idealized flat plane.
				var datum := -INF
				for section: TriangleMesh in deck:
					var q := Vector3(point.x,-11.,z)
					var surface: Dictionary = section.intersect_segment(q,q+Vector3.DOWN*2.)
					if not surface.is_empty():
						datum = maxf(datum,surface.position.y)
				if datum< -12.45 or datum> -11.91:
					return fail("missing source deck "+str(point)+" y="+str(datum))
				point.y = maxf(datum,ground)
			var hit := ray(point+Vector3.UP*2.,point-Vector3.UP*.6)
			if not hit or not is_finite(ground) or absf(hit.position.y-point.y)>(.018 if on_deck else .22):
				return fail("missing or obstructed support at "+str(point)+" hit "+str(hit.get("position")))
			if cities and hit.normal.y<cos(game.player.floor_max_angle):
				return fail("steep face "+str(point))
			if dx==0.:
				if cities and previous!=INF and absf(hit.position.y-previous)>FPSController.STEP:
					return fail("unwalkable step at "+str(point))
				previous = hit.position.y
			# At the approaches terrain can meet the deck exactly. Over the
			# channel require hits on real bridge geometry, including both lanes.
			if on_deck and ground<point.y-.08:
				var body = hit.get("collider")
				if not body or body.get_meta("module","") not in MODULES:
					return fail("unsupported deck at "+str(point))
				touched[body] = true
		if z==3456. and cities:
			var bed := ray(Vector3(-2,-11,3456),Vector3(-2,-25,3456))
			if not bed or (bed.position.y<WATER)!=crossing:
				return fail("riverbed or missing-pack hole")
	if crossing and touched.size()!=4:
		return fail("not all four sections supported the walk")
	for x in [4.,6.,8.,10.,12.]:
		var foot := Vector3(x,-7,3332)
		var gate := ray(foot+Vector3.UP*2,foot-Vector3.UP*.25)
		if not gate or absf(gate.position.y-foot.y)>.1:
			return fail("blocked gate at "+str(foot))
		for height: float in [.35,1.65]:
			var p := foot+Vector3.UP*height
			if ray(p+Vector3.BACK*2,p+Vector3.FORWARD*2):
				return fail("gate lane obstruction "+str(p))
	return true
