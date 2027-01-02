extends SceneTree
# The Stockyards' own look: on near the gate, gone without a trace past it, and never a model moved.
# godot --headless --path src -s res://tests/gate_look.gd      (LOOK_PLACE=capitol for the Capitol; the Stockyards otherwise)
const OriginalModels = preload("res://world/look/works.gd")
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
		if str(root.get_path_to(node)).get_slice("/",0) in ["GateDressing","Works"]:
			continue
		# A modelled thing is added beside the plain block it is shown instead of; the block itself is still counted.
		if node.name=="Thing":
			continue
		# The Capitol swaps its flat sandbags for real ones in the same place.
		# Authored people must now retain their own visible model.
		if "sandbag_wall" in str(root.get_path_to(node)):
			continue
		out[node.get_instance_id()] = [node.global_transform,node.visible]
		if node is MultiMeshInstance3D:
			var rows: MultiMesh = node.multimesh
			for i in rows.instance_count:
				var c := rows.get_instance_color(i)
				out[node.get_instance_id()].append([rows.get_instance_transform(i),Color(c,1.) if rows.use_colors else Color.WHITE,rows.mesh.get_aabb()])
	return out


# Existing owner/actor geometry, material and rig identity are checked apart
# from the scenery model test, including accessories and local lights.
func protected_models(root: Node3D) -> Dictionary:
	var out := {}
	for node in root.find_children("*","Node3D",true,false):
		if not OriginalModels.preserve_model(node):
			continue
		var row: Array = [node.transform,node.visible]
		if node is GeometryInstance3D:
			row.append_array([node.material_override,node.material_overlay,node.visibility_range_begin,node.visibility_range_end,node.visibility_range_begin_margin,node.visibility_range_end_margin,node.cast_shadow,node.lod_bias])
		if node is MeshInstance3D:
			row.append_array([node.mesh,node.skin])
			for i in node.get_surface_override_material_count():
				row.append(node.get_surface_override_material(i))
		elif node is MultiMeshInstance3D and node.multimesh!=null:
			var batch: MultiMesh = node.multimesh
			row.append_array([batch,batch.mesh,batch.instance_count])
			for i in batch.instance_count:
				row.append([batch.get_instance_transform(i),batch.get_instance_color(i) if batch.use_colors else Color.WHITE,batch.get_instance_custom_data(i) if batch.use_custom_data else Color.WHITE])
		elif node is Skeleton3D:
			for i in node.get_bone_count():
				row.append([node.get_bone_name(i),node.get_bone_parent(i),node.get_bone_rest(i)])
		elif node is CollisionShape3D:
			row.append_array([node.shape,node.disabled])
		elif node is CollisionObject3D:
			row.append_array([node.collision_layer,node.collision_mask])
		elif node is Light3D:
			row.append_array([node.light_energy,node.light_color])
		out[node.get_instance_id()] = row
	return out


# Every half metre a person can walk to from where the road brings them in, and how wide the lane is open.
var FROM := Vector2.ZERO
const CELLS := Vector2i(132,212)
# With a floor, the walk is on that floor and inside its walls.
func reach(world, deck := {}) -> Dictionary:
	var space: PhysicsDirectSpaceState3D = world.get_world_3d().direct_space_state
	var body := PhysicsShapeQueryParameters3D.new()
	body.shape = CapsuleShape3D.new()
	body.shape.radius = .35
	body.shape.height = 1.5
	var out := {}
	var from: Vector2 = deck.area.position if not deck.is_empty() else FROM
	var todo: Array[Vector2i] = [Vector2i(((deck.start if not deck.is_empty() else FROM+Vector2(33,87))-from)*2.)]
	out[todo[0]] = true
	while not todo.is_empty():
		var c: Vector2i = todo.pop_back()
		for step in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
			var n: Vector2i = c+step
			if out.has(n) or n.x<0 or n.y<0 or n.x>=CELLS.x or n.y>=CELLS.y:
				continue
			var at := from+Vector2(n)*.5
			if not deck.is_empty() and not deck.area.has_point(at):
				continue
			var under: float = deck.y if not deck.is_empty() else world.relief.grade(at.x-world.position.x,at.y-world.position.z)
			body.transform.origin = Vector3(at.x,under+1.25,at.y)
			var free := true
			for hit in space.intersect_shape(body,4):
				free = free and (hit.collider is Terrain3D or hit.collider is CharacterBody3D or hit.collider is AnimatableBody3D)
			out[n] = free
			if free:
				todo.append(n)
	return out.keys().filter(func(k): return out[k]).reduce(func(sum: Dictionary, k): sum[k] = true; return sum,{})


func raiders(look, world, place: Node3D, open: Dictionary, upstairs: Array) -> void:
	var held: Node3D = look.held
	check(held!=null and held.get_parent()==place,"the works of the people there stand in the place")
	var solids := held.find_children("Solid*","StaticBody3D",true,false)
	check(solids.size()>20 and held.find_children("*","MeshInstance3D",true,false).size()>50,"barricades, lookouts and the rest (%d pieces, %d solid)" % [held.find_children("*","MeshInstance3D",true,false).size(),solids.size()])
	await physics_frame
	var now := reach(world)
	# A cell may close because something stands on it, never because it was cut off.
	var cut := 0
	for c: Vector2i in open:
		if now.has(c):
			continue
		var at := FROM+Vector2(c)*.5
		var near := false
		for solid: StaticBody3D in solids:
			var shape: CollisionShape3D = solid.get_child(0)
			var p: Vector3 = solid.global_transform.affine_inverse()*Vector3(at.x,solid.global_position.y,at.y)-shape.position
			near = near or (absf(p.x)<shape.shape.size.x*.5+.75 and absf(p.z)<shape.shape.size.z*.5+.75)
		cut += int(not near)
	check(open.size()>8000 and cut==0,"everywhere that could be walked to still can (%d of %d, %d cut off)" % [now.size(),open.size(),cut])
	var decks: Array = look.decks()
	for i in decks.size():
		var left := reach(world,decks[i])
		check(upstairs[i].size()>500 and left.size()>upstairs[i].size()*decks[i].get("share",.7),"so can the floor inside (%d of %d)" % [left.size(),upstairs[i].size()])
		var barred := []
		for thing: Vector3 in decks[i].things:
			var c := Vector2i(((Vector2(thing.x,thing.z)-decks[i].area.position)*2.).round())
			var close := false
			for dx in range(-3,4):
				for dz in range(-3,4):
					close = close or left.has(c+Vector2i(dx,dz))
			if not close:
				barred.append(thing)
		check(barred.is_empty(),"and everything to pick up there is in reach (%d, barred %s)" % [decks[i].things.size(),barred])
	var lane := 0
	for z in range(0,208):
		for x in range(roundi((33.+look.lane.x-look.lane.y)*2.),roundi((33.+look.lane.x+look.lane.y)*2.)+1):
			lane += int(open.has(Vector2i(x,z)) and not now.has(Vector2i(x,z)))
	check(lane==0,"the %d metres of lane stay clear, end to end (%d)" % [roundi(look.lane.y*2.),lane])
	# Every shop, door, person and thing with a use carries its tag on its body.
	var tags := {}
	var lost := []
	for thing in place.find_children("*","CollisionObject3D",true,false):
		if held.is_ancestor_of(thing) or not thing.has_meta("asset_tag"):
			continue
		var c := Vector2i(((Vector2(thing.global_position.x,thing.global_position.z)-FROM)*2.).round())
		var near := [0,0]
		for dx in range(-6,7):
			for dz in range(-6,7):
				near[0] += int(open.has(c+Vector2i(dx,dz)))
				near[1] += int(now.has(c+Vector2i(dx,dz)))
		tags[thing.get_meta("asset_tag")] = near
		if near[0]>0 and near[1]<near[0]*.5:
			lost.append([thing.get_meta("asset_tag"),near])
	print("LOOK tags ",tags.keys())
	check(tags.size()>2 and lost.is_empty(),"you can still walk up to everyone and everything there (%d kinds, lost %s)" % [tags.size(),lost])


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


# The pieces that go up one a tick, and the trucks that are read on a thread in real time.
func finish(world, look, at: Vector3) -> void:
	var until := Time.get_ticks_msec()+20000
	while Time.get_ticks_msec()<until and is_instance_valid(look.held) and not (look.held.jobs.is_empty() and look.held.coming.is_empty()):
		await tick(world,at)
		OS.delay_msec(1)


func run() -> void:
	var zone = load("res://main.tscn").instantiate()
	root.add_child(zone)
	await process_frame
	var game = zone.get_node("Game")
	var world = game.corridor
	var look = world.look.places[OS.get_environment("LOOK_PLACE") if OS.has_environment("LOOK_PLACE") else "stockyards"]
	FROM = look.middle+look.walk
	world.set_physics_process(false)
	var at := Vector3(look.middle.x+3.,-9.7,look.middle.y+12.)
	# A neighbour would take over on the way out.
	for other in world.look.places.values():
		if other!=look:
			other.on = false
	# The open road has a test of its own (country_look.gd).
	world.look.country.on = false
	check(look.on,"the look is on unless the project setting says otherwise")
	look.on = false
	game.player.position = at
	world.refresh(at)
	world.terrain.set_camera(root.get_camera_3d())
	settle(world)
	var place: Node3D = world.sectors.loaded[look.sector]
	await tick(world,at,20)
	# The refinery puts its own detail on, piece by piece, for a second or two after the sector is up.
	for i in 1500:
		if not place.find_children("*","",true,false).any(func(node): return node.get_script()==preload("res://interiors/refinery.gd") and node.is_processing()):
			break
		await process_frame
	check(not look.inside and look.mounted==null and not look.asked,"switched off, it does nothing at all")
	var were := models(place)
	var protected_before := protected_models(place)
	var open := reach(world)
	var upstairs: Array = look.decks().map(func(deck): return reach(world,deck))
	var sky := light(world.daylight)
	var soil: Shader = world.terrain.material.shader_override
	var wall: ShaderMaterial = world.cities.kit.material
	var nights := {}
	for lamp: Light3D in place.find_children("*","OmniLight3D",true,false)+place.find_children("*","SpotLight3D",true,false):
		if not (look.burning and lamp.get_parent().name==&"PermanentShell"):
			nights[lamp] = lamp.light_energy

	look.on = true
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
	# What was put off for a few frames is all done a moment later.
	await finish(world,look,at)
	var late := 0
	for works: Node in place.find_children("*","Node3D",true,false):
		if "jobs" in works and "coming" in works:
			late += works.jobs.size()+works.coming.size()
	check(late==0,"and nothing of it is still to come (%d)" % late)
	check(world.daylight.environment!=sky[0],"with a sky of its own")
	check(world.look.shared_sky()==sky[0],"while the shared sky is kept for everywhere else")
	check(world.terrain.material.get("_shader_parameters").gate_area.z==look.spread.x and "gate_road" in world.terrain.material.shader_override.code and "// An old road" in world.terrain.material.shader_override.code,"and ground of its own")
	check(nights.keys().all(func(lamp): return is_equal_approx(lamp.light_energy,nights[lamp]*(1. if OriginalModels.preserve_model(lamp) else .12))),"scenery lamps are low by day; protected lights stay original (%d)" % nights.size())
	check(wall.get_shader_parameter("daylight")==1.,"the skyline is lit by day")
	var left := 0
	for group: MultiMeshInstance3D in place.find_children("*","MultiMeshInstance3D",true,false):
		if not OriginalModels.preserve_model(group):
			left += int(group.material_override in preload("res://world/civic.gd").materials.values())
	check(left==0,"every scenery kit surface is repainted")
	check(protected_models(place)==protected_before,"all existing protected models, materials, rigs, local lights and colliders stay original (%d)" % protected_before.size())
	var former_people := {"mission":["superior","superior_far"],"nukees":["rawls","rawls_far"],"dealey":["brute_a","brute_a_far","brute_b","brute_b_far","brute_c","brute_c_far","overlord","overlord_far"],"belton":["brute_b","brute_b_far"],"poseidon":["odessa","odessa_far"],"waco_bridge":["paladin"],"fort_hood":["paladin"],"wattz":["boss","clerk_a","clerk_b","meter","shopper"]}
	if former_people.has(look.sector):
		check(look.held.find_children("*","MeshInstance3D",true,false).all(func(part): return String(part.name).to_snake_case() not in former_people[look.sector]),"no generated named people replace or duplicate the existing cast")
	if look.sector=="comanche_peak":
		check(look.held.find_children("Water","MeshInstance3D",true,false).is_empty(),"no added cooling water mesh in the dry wasteland")
	var now := models(place)
	check(were.size()>20 and were.size()==now.size() and were.keys().all(func(id): return now.has(id) and now[id].size()==were[id].size()),"nothing that stood there is dropped or swapped (%d)" % were.size())
	var things := 0
	var astray := []
	for thing: MeshInstance3D in place.find_children("Thing","MeshInstance3D",true,false):
		things += 1
		var block: MeshInstance3D = thing.get_parent().get_child(0)
		var a: AABB = block.transform*block.mesh.get_aabb()
		var b: AABB = thing.transform*thing.mesh.get_aabb()
		if not a.grow(.16).encloses(b) or absf(a.position.y-b.position.y)>.07 or not block.visible or block.visibility_range_begin<=0.:
			astray.append("%s %s %s" % [thing.get_parent().get_parent().name,a,b])
	check(astray.is_empty(),"each modelled thing fits the block that still stands there for it (%d) %s" % [things,astray.slice(0,6)])
	var moved := 0
	for id in were:
		for k in were[id].size():
			# A rounder drum or limb fills a little more of the same box: seven hundredths of its width at most.
			if k<2:
				moved += int(were[id][k]!=now[id][k])
			else:
				var a: Array = were[id][k]
				var b: Array = now[id][k]
				moved += int(a[0]!=b[0] or not a[1].is_equal_approx(b[1]) or not a[2].grow(.07).encloses(b[2]) or not b[2].grow(.07).encloses(a[2]))
	check(moved==0,"no model moves, changes size or changes its paint (%d)" % moved)
	var strips: Array = look.ribbons.values().map(func(row): return row[0])
	if look.road:
		check(not strips.is_empty() and strips.all(func(strip): return strip.material_override.shader==preload("res://world/look/road.gdshader")),"the highway wears the same old asphalt (%d lengths)" % strips.size())

	var space := world.get_world_3d().direct_space_state as PhysicsDirectSpaceState3D
	var buried := 0
	var floating := 0
	for row: Transform3D in look.cards+look.stones:
		var p := row.origin
		var y: float = look.relief(p.x,p.z)
		floating += int(absf(p.y-y)>.75)
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(p.x,y+6.,p.z),Vector3(p.x,y-.5,p.z)))
		buried += int(not hit.is_empty() and not hit.collider is Terrain3D)
	# Cards of one tuft lean a few centimetres off the point that was tested.
	check(buried<look.cards.size()*.02,"grass and stones stay out of buildings (%d)" % buried)
	# Something of the place can stand over a point and hide the ground from this ray.
	check(floating<(look.cards.size()+look.stones.size())*.005,"and lie on the ground (%d)" % floating)
	check(look.dressed.find_children("*","CollisionObject3D",true,false).is_empty(),"and neither can be bumped into")
	await raiders(look,world,place,open,upstairs)
	var afloat := []
	for d: Array in look.held.daubs:
		var face := Vector3.BACK.rotated(Vector3.UP,deg_to_rad(d[4]))
		var spot := place.to_global(Vector3(d[1],0,d[3]))
		spot.y = world.relief.grade(spot.x-world.position.x,spot.z-world.position.z)+d[2]
		if space.intersect_ray(PhysicsRayQueryParameters3D.create(spot+face*.5,spot-face*1.3)).is_empty():
			afloat.append(d.slice(0,5))
	check(afloat.is_empty(),"no painted mark hangs in the air %s" % [afloat])

	# The weather goes on easing the shared sky, so there is no jump on the way out.
	var mine: Environment = world.daylight.environment
	var fog := mine.fog_density
	for i in 20:
		world.director.update(at,.5)
	check(mine.fog_density==fog and mine.tonemap_exposure!=sky[0].tonemap_exposure,"the weather leaves this sky alone")
	await tick(world,at+Vector3(0,0,look.enter_at+10.),3)
	check(look.inside,"it holds a little past where it came on")
	var eased := light(world.daylight)
	await tick(world,at+Vector3(0,0,look.leave_at+60.),3)
	check(not look.inside,"and lets go further out")
	var back := light(world.daylight)
	for i in 12:
		if back[i]!=sky[i]:
			print("LOOK differs ",i," ",sky[i]," ",back[i])
	check(back.slice(0,12)==sky.slice(0,12),"the shared sky, sun and lens are back as they were")
	check(world.terrain.material.shader_override==soil and world.terrain.material.get("_shader_parameters").gate_area.z<=0.,"so is the ground")
	if look.road:
		check(strips.all(func(strip): return not is_instance_valid(strip) or strip.material_override.shader==preload("res://world/pavement.gdshader")),"so is the highway")
	check(nights.keys().all(func(lamp): return is_equal_approx(lamp.light_energy,nights[lamp])),"so are the lamps")
	check(wall.get_shader_parameter("daylight")==0.,"and the skyline")
	check(eased.size()>0 and not GameSettings.full.has(mine),"nothing of it stays in the graphics settings")

	await tick(world,at,3)
	check(look.inside,"coming back brings it back")
	# At night the place is the same place, under a moon.
	var hour: float = world.daylight.current_time
	var pieces: int = look.held.get_child_count() if is_instance_valid(look.held) else 0
	var noon: float = look.shown[1]
	world.daylight.current_time = 18.1
	await tick(world,at,160)
	check(look.inside and look.bright and world.look.by=="dusk" and world.daylight.sun.global_basis.z.y<.3 and not world.look.country.bright,"at dusk its sun stands low")
	world.daylight.current_time = 20.
	await tick(world,at,160)
	check(look.bright and world.daylight.sun.light_energy<noon*.5 and world.daylight.environment!=look.shared,"at night there is a moon over it")
	check(world.terrain.material==look.soil and (not is_instance_valid(look.held) or look.held.visible and look.held.get_child_count()>=pieces),"and the ground and all that stands on it stay")
	check(nights.keys().all(func(lamp): return not is_instance_valid(lamp) or is_equal_approx(lamp.light_energy,nights[lamp])),"with the lamps up")
	world.daylight.current_time = hour
	await tick(world,at,200)
	check(look.inside and look.bright and is_equal_approx(world.daylight.sun.light_energy,noon),"and the day brings its sun back")
	# A long way off all it has read is let go. The way back reads it in again, whole.
	var whole := [look.held.get_child_count(),look.things.size(),look.cards.size(),look.maps.size()]
	var off := at
	for other in world.look.places.values():
		var there := Vector3(other.middle.x,-9.7,other.middle.y)
		if there.distance_to(at)>off.distance_to(at):
			off = there
	game.player.position = off
	world.refresh(off)
	settle(world)
	for i in 400:
		await tick(world,off)
		if look.kit==null:
			break
	check(not look.inside and look.kit==null and look.also==null and look.maps.is_empty() and look.things.is_empty() and look.skins.is_empty(),"a long way off its models and maps are let go")
	game.player.position = at
	world.refresh(at)
	settle(world)
	until = Time.get_ticks_msec()+40000
	while Time.get_ticks_msec()<until and look.dressed==null:
		await tick(world,at)
	await finish(world,look,at)
	check(look.inside and is_instance_valid(look.held) and [look.held.get_child_count(),look.things.size(),look.cards.size(),look.maps.size()]==whole,"and the way back brings all of it again %s" % [whole])
	world.sky_outside(false)
	check(not look.inside and world.daylight==null,"going home from inside it is safe")
	print("LOOK ",look.sector," ",passed," passed, ",failed," failed")
	quit(int(failed>0))
