extends SceneTree

# XDG_DATA_HOME="$(mktemp -d)" LONESTAR_FIRST_WATCH=1 LONESTAR_FRONT=1 \
# godot --headless --path src -s res://tests/route_bunchgrass.gd
# Append -- --route-sweep to verify all 26 woodland cells.
# Omit --headless to also measure rendered coverage with an orthographic lens.
const Wood = preload("res://world/woodland.gd")
var failures := 0


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, label: String) -> bool:
	print("PASS " if ok else "FAIL ",label)
	if not ok:
		failures += 1
	return ok


func run() -> void:
	var scratch := OS.get_environment("XDG_DATA_HOME").trim_suffix("/")
	if scratch.is_empty() or not ProjectSettings.globalize_path("user://").begins_with(scratch+"/") or FileAccess.file_exists(ConvoyState.SLOT):
		print("Use an isolated XDG_DATA_HOME with no campaign slot.")
		quit(2)
		return
	if change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))!=OK:
		quit(2)
		return
	await scene_changed
	await process_frame
	var host = current_scene
	if not check(is_instance_valid(host.startup) and host.startup.title.cursor=="new","First Watch title on New Game"):
		quit(2)
		return
	var enter := InputEventKey.new()
	enter.keycode = KEY_ENTER
	enter.pressed = true
	root.push_input(enter)
	for i in 10000:
		if is_instance_valid(host.game) and is_instance_valid(host.game.watch) and not host.menu.loading:
			break
		await process_frame
	var game = host.game
	if not check(is_instance_valid(game) and is_instance_valid(game.watch) and game.watch.opening.phase=="treatment","New Game enters treatment"):
		quit(2)
		return
	# Stage the live corridor at the yard exit without advancing the story.
	var world = game.corridor
	world.refresh(Vector3(65,0,35))
	# The pixel check uses its own viewport. Leave the main scene in the
	# physics world without rendering the entire corridor between assertions.
	root.disable_3d = true
	var chunk: Node3D = world.chunks[world.cell]
	var first := Wood.new()
	var again := Wood.new()
	var sample := Node3D.new()
	var repeat := Node3D.new()
	first.build(world.scenery,sample,world.cell,world.plan.chunk)
	again.build(world.scenery,repeat,world.cell,world.plan.chunk)
	var body := trunk_body(chunk,first.trunks)
	check(not first.trunks.is_empty() and first.trunks==again.trunks and body!=null,"live solid trunk faces match both seeded builds")
	var live := chunk.get_node("OakSavanna") as MeshInstance3D
	check(live.mesh.get_faces()==sample.get_node("OakSavanna").mesh.get_faces(),"live oak and juniper geometry matches the rebuild")
	check_patches(chunk,first,again)
	var count := inspect(world,first)
	check(count.x>0 and count.y>0,"Temple grounded tufts=%d, near I-35=%d, patches=%d" % [count.x,count.y,first.patches.size()])
	if "--route-sweep" in OS.get_cmdline_user_args():
		sweep(world)
	var road: Vector3 = world.position+world.roads[0].at_north(-world.relief.depot.z)
	await physics_frame
	await physics_frame
	var hit: Dictionary = game.ray(road+Vector3.UP*2,road-Vector3.UP,[])
	check(hit.has("collider") and hit.collider.name==&"i35Pavement","Jolt ray lands on Temple pavement")
	check(body!=null and hit_trunk(game,body,first.trunks),"Jolt ray strikes a live oak trunk")
	check(check_ground(game,world,first),"Jolt terrain covers the roots on a Temple saddle")
	if DisplayServer.get_name()!="headless":
		await coverage(chunk,first)
	sample.free()
	repeat.free()
	print("ROUTE_BUNCHGRASS failures=",failures)
	quit(int(failures>0))


func trunk_body(chunk: Node3D, faces: PackedVector3Array) -> StaticBody3D:
	for body in chunk.get_children():
		if body is StaticBody3D and body.get_child_count()==1:
			var hit := body.get_child(0) as CollisionShape3D
			if hit and hit.shape is ConcavePolygonShape3D and hit.shape.get_faces()==faces:
				return body
	return null


func hit_trunk(game, body: StaticBody3D, faces: PackedVector3Array) -> bool:
	for i in range(0,faces.size(),3):
		var a := faces[i]
		var b := faces[i+1]
		var c := faces[i+2]
		var center := body.to_global((a+b+c)/3.)
		var normal := (b-a).cross(c-a).normalized()*.05
		if game.ray(center+normal,center-normal,[]).get("collider")==body:
			return true
	return false


func check_ground(game, world, wood: Wood) -> bool:
	var hits := 0
	for patch in wood.patches.values():
		for pose: Transform3D in patch.poses:
			var p := pose.origin
			# Target the diagonal where the road grade alone would leave a gap.
			if world.relief.grade(p.x,p.z)-physics_height(world.relief,p)<.065:
				continue
			var at: Vector3 = p+world.position
			var hit: Dictionary = game.ray(at+Vector3.UP,at-Vector3.UP,[])
			if hit.get("collider") is Terrain3D:
				hits += 1
				if at.y>hit.position.y-.01:
					return false
	return hits>0


func physics_height(relief, p: Vector3) -> float:
	# Independently interpolate the two NW-SE collision triangles.
	var step: int = relief.STEP
	var x := floori(p.x/step)*step
	var z := floori(p.z/step)*step
	var u := (p.x-x)/step
	var v := (p.z-z)/step
	var nw: float = relief.node_height(x,z,relief.route_nodes)
	var se: float = relief.node_height(x+step,z+step,relief.route_nodes)
	if u>v:
		return nw*(1-u)+se*v+relief.node_height(x+step,z,relief.route_nodes)*(u-v)
	return nw*(1-v)+se*u+relief.node_height(x,z+step,relief.route_nodes)*(v-u)


func check_patches(chunk: Node3D, first: Wood, again: Wood) -> void:
	# The dummy renderer does not retain instance transforms. Inspect the
	# generator's poses and check the real streamed batches separately.
	var stable := first.patches.keys()==again.patches.keys()
	var visible := first.patches.size()>1
	for key in first.patches:
		var patch := first.patches[key]
		var view := chunk.get_node_or_null("Prairie_%d_%d" % [key.x,key.y]) as MultiMeshInstance3D
		stable = stable and patch.poses==again.patches[key].poses and patch.tints==again.patches[key].tints
		visible = visible and view!=null and view.is_visible_in_tree() and view.multimesh.instance_count==patch.poses.size()
		visible = visible and view.material_override.get_shader_parameter("blade_reach")==Wood.REACH
		visible = visible and view.visibility_range_end-view.visibility_range_end_margin>Wood.REACH+Wood.PATCH*.71
		visible = visible and view.get_child_count()==0 and view.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	check(stable,"repeatable poses and dry tints per patch")
	check(visible,"streamed patches retain full near coverage and a finite draw range")


# Check every root with the full exclusion query, independent of the faster
# clump-level road filtering. Each tuft is a pair of crossed triangles.
func inspect(world, wood: Wood) -> Vector2i:
	var counts := Vector2i.ZERO
	for patch in wood.patches.values():
		for i in patch.poses.size():
			var pose: Transform3D = patch.poses[i]
			for p in [pose.origin,pose*Vector3.RIGHT]:
				var floor_y := minf(world.relief.grade(p.x,p.z),physics_height(world.relief,p))
				if absf(p.y-floor_y+.06)>.002:
					print("Ungrounded base ",p)
					return Vector2i(-1,-1)
			var tip := pose*Vector3(.5,1,0)
			if tip.y<=maxf(world.relief.grade(tip.x,tip.z),physics_height(world.relief,tip)):
				print("Buried tip ",tip)
				return Vector2i(-1,-1)
			var foot := pose*Vector3(.5,0,0)
			if foot.y>minf(world.relief.grade(foot.x,foot.z),physics_height(world.relief,foot))+.002:
				print("Floating root ",foot)
				return Vector2i(-1,-1)
			if i%2:
				continue
			var local: Vector3 = foot-world.relief.depot
			if maxf(absf(local.x),absf(local.z))<122.5 or world.scenery.excluded(foot,5.5) or Wood.Verge.keep_clear(foot,.5):
				print("Inside reserved area ",foot)
				return Vector2i(-1,-1)
			counts.x += 1
			if world.roads[0].nearby(foot,23):
				counts.y += 1
	return counts


func sweep(world) -> void:
	var total := Vector2i.ZERO
	for cell in 26:
		var wood := Wood.new()
		var holder := Node3D.new()
		wood.build(world.scenery,holder,cell,world.plan.chunk)
		var count := inspect(world,wood)
		holder.free()
		if count.x<=0:
			check(false,"cell %d placement" % cell)
			return
		total += count
	check(total.y>0,"26 woodland cells, grounded tufts=%d, near I-35=%d" % [total.x,total.y])


# Render one real tall tuft from the streamed material at a constant screen
# scale. Its silhouette should thin before the range cutoff, even without fog.
func coverage(chunk: Node3D, wood: Wood) -> void:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(192,192)
	viewport.transparent_bg = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport.own_world_3d = true
	root.add_child(viewport)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 1.4
	viewport.add_child(camera)
	camera.make_current()
	var sample := Wood.Batch.new()
	var material: Material
	var foot := Vector3.ZERO
	for key in wood.patches:
		var patch := wood.patches[key]
		for i in range(0,patch.poses.size(),2):
			if patch.poses[i].basis.y.y<.82:
				continue
			foot = patch.poses[i]*Vector3(.5,0,0)
			sample.template = patch.template
			for j in [i,i+1]:
				sample.add(patch.poses[j],patch.tints[j])
			material = chunk.get_node("Prairie_%d_%d" % [key.x,key.y]).material_override
			break
		if material:
			break
	var holder := Node3D.new()
	viewport.add_child(holder)
	sample.publish(holder,"Sample",material)
	var counts := []
	for distance in [12,85,110]:
		camera.position = foot+Vector3(0,.4,distance)
		for i in 3:
			await RenderingServer.frame_post_draw
		var frame := viewport.get_texture().get_image()
		var pixels := 0
		for x in frame.get_width():
			for y in frame.get_height():
				pixels += int(frame.get_pixel(x,y).a>.5)
		counts.append(pixels)
	check(counts[0]>counts[1] and counts[1]>0 and counts[2]==0,"tuft pixels at 12, 85 and 110 m %s" % str(counts))
	viewport.free()
