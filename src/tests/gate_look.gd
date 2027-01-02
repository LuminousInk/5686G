extends SceneTree
# The Stockyards' own look: on near the gate, gone without a trace past it, and never a model moved.
# godot --headless --path src -s res://tests/gate_look.gd
const Look = preload("res://world/look/gate_look.gd")
var passed := 0
var failed := 0


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, label: String) -> void:
	passed += int(ok)
	failed += int(not ok)
	print("PASS " if ok else "FAIL ",label)


func settle(world) -> void:
	world.budget.travel = true
	for tick in 10000:
		if not world.cities.busy() and not world.sectors.busy():
			break
		world.cities._process(.016)
		world.sectors._process(.016)
		OS.delay_msec(1)
	world.budget.travel = false


# Everything in the place that could be moved, swapped or dropped.
func models(root: Node3D) -> Dictionary:
	var out := {}
	for node in root.find_children("*","Node3D",true,false):
		if node.owner==null and str(root.get_path_to(node)).begins_with("GateDressing"):
			continue
		out[node.get_instance_id()] = [node.global_transform,node.visible]
		if node is MultiMeshInstance3D:
			var rows: MultiMesh = node.multimesh
			for i in rows.instance_count:
				var c := rows.get_instance_color(i)
				out[node.get_instance_id()].append([rows.get_instance_transform(i),Color(c,1.) if rows.use_colors else Color.WHITE,rows.mesh.get_aabb()])
	return out


func light(day: Sky3D) -> Array:
	var out: Array = [day.environment,day.camera_attributes,day.is_processing(),day.tod.is_processing()]
	for key in ["light_color","light_energy","transform","light_angular_distance","directional_shadow_max_distance","shadow_normal_bias","shadow_bias","directional_shadow_blend_splits"]:
		out.append(day.sun.get(key))
	for key in day.environment.get_property_list():
		if key.usage & PROPERTY_USAGE_STORAGE:
			out.append(day.environment.get(key.name))
	return out


func tick(world, at: Vector3, n := 1) -> void:
	for i in n:
		await physics_frame
		world.look.update(at)


func run() -> void:
	var zone = load("res://main.tscn").instantiate()
	root.add_child(zone)
	await process_frame
	var game = zone.get_node("Game")
	var world = game.corridor
	var look = world.look
	world.set_physics_process(false)
	var at := Vector3(Look.GATE.x+3.,-9.7,Look.GATE.y+25.)
	check(Look.on,"the look is on unless the project setting says otherwise")
	Look.on = false
	game.player.position = at
	world.refresh(at)
	world.terrain.set_camera(root.get_camera_3d())
	settle(world)
	var place: Node3D = world.sectors.loaded[Look.SECTOR]
	await tick(world,at,20)
	check(not look.inside and look.mounted==null and not look.asked,"switched off, it does nothing at all")
	var were := models(place)
	var sky := light(world.daylight)
	var soil: Shader = world.terrain.material.shader_override
	var wall: ShaderMaterial = world.cities.kit.material
	var nights := {}
	for lamp: Light3D in place.find_children("*","OmniLight3D",true,false)+place.find_children("*","SpotLight3D",true,false):
		nights[lamp] = lamp.light_energy

	Look.on = true
	var longest := 0
	# The maps load on threads, in real time, however fast the ticks run.
	var until := Time.get_ticks_msec()+40000
	while Time.get_ticks_msec()<until:
		await physics_frame
		var from := Time.get_ticks_usec()
		look.update(at)
		longest = maxi(longest,Time.get_ticks_usec()-from)
		if look.dressed:
			break
	check(look.inside and look.dressed!=null,"it comes on near the gate")
	if look.dressed==null:
		print("LOOK stuck: inside=",look.inside," maps=",look.maps.size()," mounted=",look.mounted," seen=",look.seen.size()," building=",world.sectors.building.keys()," pending=",world.sectors.pending," steps=",world.sectors.steps.size()," paused=",paused)
		quit(1)
		return
	print("LOOK grass=%d stones=%d groups=%d longest_tick_ms=%.1f" % [look.cards.size(),look.stones.size(),look.seen.size()-1,longest/1000.])
	check(world.daylight.environment!=sky[0],"with a sky of its own")
	check(look.shared_sky()==sky[0],"while the shared sky is kept for everywhere else")
	check(world.terrain.material.shader_override!=soil and "gate_road" in world.terrain.material.shader_override.code and "// An old road" in world.terrain.material.shader_override.code,"and ground of its own")
	check(nights.keys().all(func(lamp): return is_equal_approx(lamp.light_energy,nights[lamp]*.12)),"lamps are low by day (%d)" % nights.size())
	check(wall.get_shader_parameter("daylight")==1.,"the skyline is lit by day")
	var left := 0
	for group: MultiMeshInstance3D in place.find_children("*","MultiMeshInstance3D",true,false):
		left += int(group.material_override in preload("res://world/civic.gd").materials.values())
	check(left==0,"every kit surface is repainted")
	var now := models(place)
	check(were.size()>20 and were.size()==now.size() and were.keys().all(func(id): return now.has(id) and now[id].size()==were[id].size()),"no model is added, dropped or swapped (%d)" % were.size())
	var moved := 0
	for id in were:
		for k in were[id].size():
			if k<2:
				moved += int(were[id][k]!=now[id][k])
			else:
				var a: Array = were[id][k]
				var b: Array = now[id][k]
				moved += int(a[0]!=b[0] or not a[1].is_equal_approx(b[1]) or not a[2].is_equal_approx(b[2]))
	check(moved==0,"no model moves, changes size or changes its paint (%d)" % moved)

	var space := world.get_world_3d().direct_space_state as PhysicsDirectSpaceState3D
	var buried := 0
	var floating := 0
	for row: Transform3D in look.cards+look.stones:
		var p := row.origin
		var y: float = world.relief.grade(p.x-world.position.x,p.z-world.position.z)
		floating += int(absf(p.y-y)>.75)
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(p.x,y+6.,p.z),Vector3(p.x,y-.5,p.z)))
		buried += int(not hit.is_empty() and not hit.collider is Terrain3D)
	# Cards of one tuft lean a few centimetres off the point that was tested.
	check(buried<look.cards.size()*.02,"grass and stones stay out of buildings (%d)" % buried)
	check(floating==0,"and lie on the ground (%d)" % floating)
	check(look.dressed.find_children("*","CollisionObject3D",true,false).is_empty(),"and nothing new can be bumped into")

	# The weather goes on easing the shared sky, so there is no jump on the way out.
	var mine: Environment = world.daylight.environment
	var fog := mine.fog_density
	for i in 20:
		world.director.update(at,.5)
	check(mine.fog_density==fog and mine.tonemap_exposure!=sky[0].tonemap_exposure,"the weather leaves this sky alone")
	await tick(world,at+Vector3(0,0,310),3)
	check(look.inside,"it holds a little past where it came on")
	var eased := light(world.daylight)
	await tick(world,at+Vector3(0,0,420),3)
	check(not look.inside,"and lets go further out")
	var back := light(world.daylight)
	for i in 12:
		if back[i]!=sky[i]:
			print("LOOK differs ",i," ",sky[i]," ",back[i])
	check(back.slice(0,12)==sky.slice(0,12),"the shared sky, sun and lens are back as they were")
	check(world.terrain.material.shader_override==soil,"so is the ground")
	check(nights.keys().all(func(lamp): return is_equal_approx(lamp.light_energy,nights[lamp])),"so are the lamps")
	check(wall.get_shader_parameter("daylight")==0.,"and the skyline")
	check(eased.size()>0 and not GameSettings.full.has(mine),"nothing of it stays in the graphics settings")

	await tick(world,at,3)
	check(look.inside,"coming back brings it back")
	world.sky_outside(false)
	check(not look.inside and world.daylight==null,"going home from inside it is safe")
	print("GATE LOOK ",passed," passed, ",failed," failed")
	quit(int(failed>0))
