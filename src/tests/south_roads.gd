extends SceneTree

# Run twice on a fresh save, first without LONESTAR_ROADS, then pointing
# it at the verified private files. Use -- --fallback for a broken pack.
const DECK := {"i35":"highway","access":"country","sh130":"country","se":"country","sw":"country","Temple":"town"}
const SOUTH := ["i35","sh130","access","se","sw"]
const NORTH := ["nw","chalk"]
var owner := false
var game
var world
var visits := {}
var rays := 0
var triangles := 0
var metres := {}
var intervals := {}
var i35_sides := [false,false]
var gate_sides := [false,false]


func _initialize() -> void:
	var models := OS.get_environment("LONESTAR_MODELS")
	owner = not OS.get_environment("LONESTAR_ROADS").is_empty() or (
		not models.is_empty() and FileAccess.file_exists(models.path_join("LoneStarRoads/roads.json")))
	if "--fallback" in OS.get_cmdline_user_args():
		owner = false
	run.call_deferred()


func run() -> void:
	var zone = load("res://main.tscn").instantiate()
	root.add_child(zone)
	game = zone.get_node("Game")
	world = game.corridor
	world.set_physics_process(false)
	world.refresh(Vector3(126,1,80))
	for tick in 4:
		await physics_frame
	if not terrain():
		quit(1)
		return
	# Each refresh loads a five-cell window. Sweep -1..28 with no skipped
	# approaches, including both sides of the shared Brazos bridge cell.
	for cell in [1,6,11,16,21,26]:
		var station: float = (cell+.5)*world.plan.chunk
		world.refresh(world.position+world.roads[0].at_north(station))
		for tick in 3:
			await physics_frame
		for index in range(cell-2,cell+3):
			if not world.chunks.has(index) or not inspect_chunk(world.chunks[index]):
				printerr("FAIL streamed road cell ",index)
				quit(1)
				return
	for key in SOUTH+NORTH+["rail_north","rail_south"]:
		if not visits.has(key):
			printerr("FAIL missing route ",key)
			quit(1)
			return
	for id in SOUTH+NORTH:
		var lane = world.get_node(NodePath(id))
		if intervals[id].size()!=lane.samples.size()-1:
			printerr("FAIL missing station interval on ",id)
			quit(1)
			return
		if (metres.get(id,0.)>0.)!=(id in SOUTH):
			printerr("FAIL southern coverage ",id)
			quit(1)
			return
	if false in i35_sides or false in gate_sides:
		printerr("FAIL incomplete boundary probes ",i35_sides," ",gate_sides)
		quit(1)
		return
	if not town():
		quit(1)
		return
	print("Eligible centreline metres including fades (excludes terrain survey) ",metres)
	print("PASS south roads | private=",owner," chunks by route=",visits,
		" matched triangles=",triangles," Jolt contacts=",rays)
	quit(0)


func problem(where: String, reason: String) -> bool:
	printerr("FAIL ",where," | ",reason)
	return false


func bound(tex) -> bool:
	return tex is Texture2D and tex.get_width()>0 and tex.get_height()>0


func terrain() -> bool:
	var material = world.terrain.material
	# Terrain3D's public getter queries RenderingServer, which returns null
	# on Godot's dummy headless renderer. Check the stored uniforms instead.
	var parameters: Dictionary = material.get("_shader_parameters")
	if not bound(parameters.get(&"city_grid")):
		return problem("Terrain3D","missing street survey")
	var city = parameters.get(&"road_city")
	if bound(city)!=owner or (owner and city.get_meta("road_source","")!="survey"):
		return problem("Terrain3D","unexpected road_city binding")
	return true


func binding(view: MeshInstance3D, id: String, radius: float) -> bool:
	var mat := view.material_override as ShaderMaterial
	if not mat or not mat.shader:
		return problem(id,"missing pavement material")
	var deck = mat.get_shader_parameter("road_deck")
	if bound(deck)!=(owner and id not in NORTH):
		return problem(id,"unexpected road_deck binding")
	if not bound(deck):
		return true
	if deck.get_meta("road_source","")!=DECK[id]:
		return problem(id,"expected "+DECK[id]+" atlas")
	var actual = mat.get_shader_parameter("road_radius")
	if actual==null or not is_equal_approx(actual,radius):
		return problem(id,"road width mismatch")
	# A single I-35 or access mesh can straddle the protected boundary.
	if id=="i35" or id=="access":
		var key := "road_south_z" if id=="i35" else "road_access_x"
		var cutoff = mat.get_shader_parameter(key)
		if cutoff==null or not is_equal_approx(cutoff,-1825. if id=="i35" else 93.):
			return problem(id,"missing or incorrect "+key)
	return true


func probe(body: StaticBody3D, local: Vector3) -> bool:
	var p := body.to_global(local)
	var hit: Dictionary = game.ray(p+Vector3.UP*.045,p-Vector3.UP*.045,
		[game.player.get_rid(),game.car.get_rid()])
	if hit.get("collider")!=body or absf(hit.position.y-p.y)>.005:
		return problem(body.name,"Jolt support missing at "+str(p))
	rays += 1
	return true


func town() -> bool:
	var body: StaticBody3D = game.town.get_node("Streets")
	var road := body.get_child(0) as MeshInstance3D
	var kerb := body.get_child(1) as MeshInstance3D
	var shape := (body.get_child(2) as CollisionShape3D).shape as ConcavePolygonShape3D
	if not road or not kerb or not shape or not binding(road,"Temple",4.7):
		return problem("Temple","expected carriageway, walk and collider")
	if not kerb.material_override is StandardMaterial3D:
		return problem("Temple","pavement replacement reached the kerb")
	var original: PackedVector3Array = game.town.streets.faces
	if shape.get_faces()!=original:
		return problem("Temple","street collision changed")
	var arrays := road.mesh.surface_get_arrays(0)
	var pts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	if not arrays[Mesh.ARRAY_TEX_UV] is PackedVector2Array:
		return problem("Temple","missing road UVs")
	var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var offset := 0
	var streets := 0
	for street in game.town.plan.streets:
		if street.get("walk_only",false):
			continue
		streets += 1
		var marks: Array = game.town.streets.cuts(street)
		for k in range(marks.size()-1):
			if marks[k+1]-marks[k]<.02:
				continue
			metres[street.name] = metres.get(street.name,0.)+marks[k+1]-marks[k]
			# Two directions of travel plus the centre stripe. UV.x is signed
			# metres from centre, UV.y is station, continuous across cuts.
			for i in 18:
				if offset>=uv.size() or offset>=pts.size():
					return problem(street.name,"incomplete lane")
				var v := uv[offset]
				var p: Vector3 = game.town.streets.corner(street,v.y,v.x,0.)
				if p.distance_to(pts[offset])>.002 or absf(v.x)>street.half+.002:
					return problem(street.name,"incorrect side/station UV at "+str(pts[offset]))
				offset += 1
			triangles += 6
		for t in [.17,.52,.86]:
			var axis := 1 if street.from[0]==street.to[0] else 0
			var along := lerpf(street.from[axis],street.to[axis],t)
			if not probe(body,game.town.streets.corner(street,along,.6,0.)):
				return false
	return (offset==pts.size() and streets==4) or problem("Temple","unexpected street layout")


func inspect_chunk(chunk: Node3D) -> bool:
	for body in chunk.get_children():
		if not body is StaticBody3D:
			continue
		var label := String(body.name)
		if label.ends_with("Track"):
			var rails := body.get_child(1) as MeshInstance3D
			if not rails or not rails.material_override is StandardMaterial3D:
				return problem(label,"rail material changed")
			visits[label.trim_suffix("Track")] = true
		elif label.ends_with("Pavement"):
			var id := label.trim_suffix("Pavement")
			var view := body.get_child(0) as MeshInstance3D
			var radius := 8. if id=="i35" else 5.
			if id not in SOUTH and id not in NORTH:
				return problem(id,"unclassified route")
			if not view or not binding(view,id,radius) or not match_deck(body,view,id,radius):
				return false
			visits[id] = visits.get(id,0)+1
	return true


func match_deck(body: StaticBody3D, view: MeshInstance3D, id: String, radius: float) -> bool:
	var shape := (body.get_child(1) as CollisionShape3D).shape as ConcavePolygonShape3D
	if not shape or not shape.backface_collision:
		return problem(id,"missing Jolt deck")
	var faces := shape.get_faces()
	var arrays := view.mesh.surface_get_arrays(0)
	var pts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	if not arrays[Mesh.ARRAY_TEX_UV] is PackedVector2Array:
		return problem(id,"missing UVs")
	var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var offset := 0
	var centres := PackedVector3Array()
	var lane = world.get_node(NodePath(id))
	if not intervals.has(id):
		intervals[id] = {}
	for i in range(0,pts.size(),3):
		var a := uv[i]
		var b := uv[i+1]
		var c := uv[i+2]
		# The two shoulder skirts share the road edge but have no wheel faces.
		if minf(absf(a.x),minf(absf(b.x),absf(c.x)))>=radius-.001:
			continue
		if absf((b-a).cross(c-a))<.000001:
			return problem(id,"collapsed road UVs")
		for k in 3:
			if offset>=faces.size() or pts[i+k].distance_squared_to(faces[offset])>.000001:
				return problem(id,"visual/physics mismatch at "+str(i+k))
			offset += 1
		triangles += 1
		if absf(a.x)<.12 and absf(b.x)<.12 and absf(c.x)<.12:
			# First triangle of each median quad. Check the UV station in
			# the original spline so a chunk-local reset is caught at a seam.
			if a.x<0:
				var idx: int = lane.stations.bsearch(a.y)
				if idx+1>=lane.stations.size() or absf(a.y-lane.stations[idx])>.001 or absf(b.y-lane.stations[idx+1])>.001:
					return problem(id,"unexpected longitudinal UV station")
				if intervals[id].has(idx):
					return problem(id,"duplicate interval "+str(idx))
				intervals[id][idx] = true
				if id in SOUTH:
					var first: Vector3 = body.to_global(lane.samples[idx])
					var last: Vector3 = body.to_global(lane.samples[idx+1])
					var portion := 1.
					if id=="i35" or id=="access":
						var low := first.z+1825. if id=="i35" else first.x-93.
						var high := last.z+1825. if id=="i35" else last.x-93.
						if maxf(low,high)<=0.:
							portion = 0.
						elif minf(low,high)<0.:
							portion = maxf(low,high)/absf(high-low)
					metres[id] = metres.get(id,0.)+(b.y-a.y)*portion
				var mid := (pts[i]+pts[i+2])*.5
				var sample: Vector3 = lane.samples[idx]
				if absf(mid.x-sample.x)>.002 or absf(mid.z-sample.z)>.002:
					return problem(id,"station lies outside the spline centre")
			centres.append((pts[i]+pts[i+1]+pts[i+2])/3.)
	if offset!=faces.size() or centres.is_empty():
		return problem(id,"missing or extra deck faces")
	for t in [.13,.51,.89]:
		var p := centres[floori(t*centres.size())]
		if not probe(body,p):
			return false
		var local := body.to_global(p)
		if id=="i35" and absf(local.z+1825.)<430:
			i35_sides[int(local.z>=-1825.)] = true
		if id=="access":
			gate_sides[int(local.x>=93.)] = true
	return true
