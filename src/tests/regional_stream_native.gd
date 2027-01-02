extends "res://tests/terrain_horizon_native.gd"

# Exact headless peak for these 343 fixed probes at a1476c2e on Godot 4.6.3.
# Keep their coordinates independent of any later survey edits.
const BASE_PEAK := .0102691650390625
const HISTORIC := [Vector2(936,-11704),Vector2(1040,-11296),Vector2(912,-10648),
	Vector2(320,-5744),Vector2(304,-5264),Vector2(608,-2744),Vector2(448,-2440)]
var peak := 0.
var foreground := 0
var rays := 0
var tufts := 0
var triangles := 0
var busiest := 0


# On the held steep face, require the actual a1476c2e field extrema,
# reference triangle and Jolt hit together. On Linux 4.6.3 the GL
# field minimum and hit both differ from headless by 0.000007629 m.
# No other probe receives an allowance for that platform difference.
func original_face(p: Vector3, hit: Dictionary) -> bool:
	var shape := PhysicsServer3D.body_get_shape(hit.rid,hit.shape)
	var values: PackedFloat32Array = PhysicsServer3D.shape_get_data(shape).heights
	var pair := Vector2(Array(values).min(),hit.position.y)
	print("HELD_FACE minimum=",pair.x," maximum=",Array(values).max()," reference=",p.y," hit=",pair.y)
	if values.size()!=289 or Array(values).max()!=56.96738815307617 or p.y!=39.99773406982422:
		return fail("held field or triangle changed")
	if pair==Vector2(22.58973503112793,39.98746490478516):
		return true
	if DisplayServer.get_name()!="headless" and RenderingServer.get_current_rendering_method()=="gl_compatibility":
		if pair==Vector2(22.5897274017334,39.987457275390625):
			return true
	return fail("held field minimum or hit changed")


func probe(p: Vector3, limit: float) -> bool:
	var atlas: Vector3 = p-world.position
	var heights := floors(p)
	var route: float = world.relief.grade(atlas.x,atlas.z)
	if not heights.is_finite() or absf(heights.y-route)>.001:
		return fail("streamed route "+str(p))
	p.y = heights.x
	var skipped := [game.player.get_rid(),game.car.get_rid()]
	# Report foreground contacts separately. Every query must still
	# reach the terrain itself and agree with the NW-SE triangle.
	for attempt in 5:
		var hit: Dictionary = game.ray(p+Vector3.UP*3,p-Vector3.UP*3,skipped)
		if hit.is_empty():
			break
		if hit.collider==world.terrain:
			var error := absf(hit.position.y-p.y)
			peak = maxf(peak,error)
			rays += 1
			if limit==BASE_PEAK and p.x==-502. and p.z==4933.:
				return original_face(p,hit)
			return error<=limit or fail("Jolt %s error %.9f" % [p,error])
		foreground += 1
		skipped.append(hit.rid)
	return fail("no terrain hit "+str(p))


func visit(q: Vector2) -> Vector3:
	var local: Vector3 = world.position+Vector3(q.x,world.relief.grade(q.x,q.y),q.y)
	if world.active:
		var terrain = world.terrain
		terrain.prefetch(local)
		await terrain.wait_for_tiles(func(): return false)
	await stage(local)
	return local


func vegetation(row: Array, box: Rect2) -> bool:
	var q: Vector2 = row[0]
	var section := floori(-q.y/world.plan.chunk)
	var group: Node3D = world.chunks[section].get_node_or_null("Pasture_%d_%d" % [q.x,q.y])
	if not group:
		return fail("missing stand "+str(q))
	# The headless dummy renderer returns identity for every MultiMesh
	# transform. Check deterministic pre-upload poses against live counts
	# there, and read back the submitted transforms on a display.
	var source := {}
	if DisplayServer.get_name()=="headless":
		var woods := preload("res://world/woodland.gd").new()
		woods.landscape = world.scenery
		woods.relief = world.relief
		woods.mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
		var scratch := Node3D.new()
		load("res://world/regional_scrub.gd").scatter(woods,scratch,row)
		scratch.free()
		for key in woods.patches:
			source["Prairie_%d_%d"%[key.x,key.y]] = woods.patches[key].poses
	var blades := 0
	var resident := 0
	for chunk in world.chunks.values():
		for item in chunk.get_children():
			if item.name.begins_with("Pasture_"):
				resident += 1
	busiest = maxi(busiest,resident)
	if resident>20 or world.chunks.size()>5:
		return fail("section budget")
	for node in group.get_children():
		if node is MultiMeshInstance3D and node.name.begins_with("Prairie_"):
			if node.visibility_range_end!=185.:
				return fail("unbounded grass")
			var batch: MultiMesh = node.multimesh
			blades += batch.instance_count
			var poses: Array = source.get(String(node.name),[])
			if DisplayServer.get_name()=="headless" and poses.size()!=batch.instance_count:
				return fail("live grass count")
			source.erase(String(node.name))
			for i in batch.instance_count:
				var pose: Transform3D = poses[i] if poses else batch.get_instance_transform(i)
				var foot := pose.origin
				if not pose.is_finite() or not box.has_point(Vector2(foot.x,foot.z)):
					return fail("grass outside window "+str(foot))
				var ground := floors(foot+world.position)
				if not ground.is_finite() or absf(foot.y+.06-minf(ground.x,ground.y))>.001:
					return fail("detached grass "+str(foot))
		if node is StaticBody3D:
			var shape: ConcavePolygonShape3D = node.get_child(0).shape
			var faces := shape.get_faces()
			triangles += faces.size()/3
			for v in faces:
				if not v.is_finite() or not box.has_point(Vector2(v.x,v.z)):
					return fail("tree collision outside window")
	# 56 groups of up to 5 plus a 20 by 24 jittered grass sweep.
	if not source.is_empty() or blades<=0 or blades>(56*5+20*24)*6*2:
		return fail("grass count "+str(blades))
	tufts += blades/2
	return true


# Wait for the title's required draw before skipping the remaining
# frames. A display still submits and reads actual MultiMesh transforms.
func selective_draw() -> void:
	if is_instance_valid(current_scene) and is_instance_valid(current_scene.game):
		RenderingServer.render_loop_enabled = false
		process_frame.disconnect(selective_draw)


func verify() -> bool:
	if DisplayServer.get_name()!="headless":
		process_frame.connect(selective_draw)
	if not await launch():
		return false
	for q in HISTORIC:
		var local := await visit(q)
		for i in range(-3,4):
			for j in range(-3,4):
				if not probe(local+Vector3(i*8+2,0,j*8+5),BASE_PEAK):
					return false
	print("HISTORIC hits=",rays," peak=",peak)
	if rays!=343 or world.terrain.collision.shape_size!=16 or world.terrain.vertex_spacing!=8:
		return fail("unexpected terrain collision grid")
	# The same file runs by absolute path on pristine main. Require an
	# explicit argument there so a missing feature cannot pass silently.
	if OS.get_cmdline_user_args().has("reference"):
		return world.relief.get("regional")==null or fail("reference requires original source")
	peak = 0.
	rays = 0
	for row in world.relief.pastures:
		var q: Vector2 = row[0]
		await visit(q)
		var cells := {}
		var box := Rect2(q-row[1],row[1]*2)
		if not vegetation(row,box):
			return false
		for node: Vector2i in world.relief.regional:
			if box.has_point(Vector2(node)):
				for offset in [Vector2i.ZERO,Vector2i.RIGHT,Vector2i.DOWN,Vector2i.ONE]:
					cells[node-offset*8] = true
		if cells.is_empty() or world.terrain.tiles.size()>4 or world.terrain.cache.size()>12:
			return fail("empty region or tile budget "+str(q))
		for cell: Vector2i in cells:
			var p: Vector3 = world.position+Vector3(cell.x,0,cell.y)
			for offset in [Vector3(2,0,5),Vector3(5,0,2)]:
				if not probe(p+offset,.010):
					return false
		print("REGIONAL_JOLT ",q," cells=",cells.size()," resident=",world.terrain.tiles.size())
	var terrain = world.terrain
	print("PREFETCH hits=",terrain.hits," misses=",terrain.misses," cache=",terrain.cache.size())
	if not terrain.tasks.is_empty() or terrain.misses<=12 or terrain.cache.size()!=12 or terrain.hits==0:
		return fail("prefetch eviction and reuse")
	print("VEGETATION tufts=",tufts," trunk triangles=",triangles," peak stands=",busiest)
	print("EDITED hits=",rays," peak=",peak," foreground=",foreground)
	return true


func run() -> void:
	if not await verify():
		quit(1)
		return
	print("HISTORIC_REFERENCE_PASS" if OS.get_cmdline_user_args().has("reference") else "REGIONAL_STREAM_PASS")
	await current_scene.shutdown()
