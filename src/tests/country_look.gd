extends SceneTree
# The open road's own look: what it changes, what it must leave alone, and that all of it can be taken back.
var passed := 0
var failed := 0


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, what: String) -> void:
	passed += int(ok)
	failed += int(not ok)
	print("  " if ok else "FAIL ",what)


func settle(world) -> void:
	world.budget.travel = true
	for i in 9000:
		if not world.cities.busy() and not world.sectors.busy():
			break
		world.cities._process(.016)
		world.sectors._process(.016)
		OS.delay_msec(1)
	world.budget.travel = false


func tick(world, at: Vector3, n := 1) -> void:
	for i in n:
		await physics_frame
		world.look.update(at)


func shape(part: GeometryInstance3D) -> Mesh:
	if part is MultiMeshInstance3D:
		return part.multimesh.mesh
	return part.mesh if part is MeshInstance3D else null


# The ground's own code is there from the start. Asleep, it draws nothing: no open country, and no place anywhere near.
func asleep(world) -> bool:
	var set_to: Dictionary = world.terrain.material.get("_shader_parameters")
	return not set_to.get("land") and set_to.gate_area==world.look.country.NOWHERE


# Every surface on the streamed miles, and whether it shows.
func surfaces(world) -> Dictionary:
	var out := {}
	for mile: Node3D in world.chunks.values():
		for part: GeometryInstance3D in mile.find_children("*","GeometryInstance3D",true,false):
			out[part] = [part.material_override,part.visible,part.global_transform,shape(part)]
	return out


func run() -> void:
	var zone = load("res://main.tscn").instantiate()
	root.add_child(zone)
	await process_frame
	var game = zone.get_node("Game")
	var world = game.corridor
	if is_instance_valid(game.front):
		game.front.level = 2	# a machine with no graphics card starts on Low
		game.front.tuned = true
	var look = world.look.country
	world.set_physics_process(false)
	var at := Vector3(6,0,-610)
	check(look.on,"the look is on unless the project setting says otherwise")
	look.on = false
	game.player.position = at
	world.refresh(at)
	world.terrain.set_camera(root.get_camera_3d())
	settle(world)
	await tick(world,at,10)
	check(not look.inside and not look.asked and look.miles.is_empty(),"switched off, it does nothing at all")
	var were := surfaces(world)
	var day: Sky3D = world.daylight
	var sky: Environment = day.environment
	var sun := [day.sun.light_color,day.sun.light_energy,day.sun.transform,day.camera_attributes]
	var soil: Shader = world.terrain.material.shader_override
	check("gate_road" in soil.code and asleep(world),"and the new ground under it sleeps")

	look.on = true
	var longest := 0
	var until := Time.get_ticks_msec()+40000
	while Time.get_ticks_msec()<until:
		await physics_frame
		var from := Time.get_ticks_usec()
		world.look.update(at)
		if look.inside:
			longest = maxi(longest,Time.get_ticks_usec()-from)
		if look.beds.size()>=(25 if look.phone else 49) and look.miles.size()>=world.chunks.size() and look.turn>=1. and look.stepped>200:
			break
	print("ROAD beds=%d groves=%d miles=%d longest_tick_ms=%.1f" % [look.beds.size(),look.groves.size(),look.miles.size(),longest/1000.])
	check(look.inside and day.environment!=sky,"the open road has a sky of its own")
	check(world.look.shared_sky()==sky,"while the shared sky is kept")
	check("gate_road" in world.terrain.material.shader_override.code and "vec3 tx_bare" in world.terrain.material.shader_override.code,"and ground of its own, with the streets told apart from the soil")
	var walls: ShaderMaterial = world.cities.kit.material
	check(walls.shader==preload("res://world/look/facade.gdshader") and walls.get_shader_parameter("brick")!=null and walls.get_shader_parameter("plaster_n")!=null,"the cities wear their walls for full light")
	check(not look.ribbons.is_empty() and look.ribbons.values().all(func(row): return row[0].material_override.shader==preload("res://world/look/road.gdshader")),"the highway wears the old asphalt (%d lengths)" % look.ribbons.size())
	var moved := 0
	for part in were:
		moved += int(not is_instance_valid(part) or part.global_transform!=were[part][2])
	check(moved==0,"nothing along the road moves or goes (%d)" % were.size())

	# Stones: cut finer, near their own shells.
	until = Time.get_ticks_msec()+40000
	while (look.hewing!=null or not look.rough.is_empty()) and Time.get_ticks_msec()<until:
		await tick(world,at,1)
	var bare := 0
	var rich := 0
	var closed := true
	for row in look.hewn.values():
		if row[0] is MeshInstance3D:
			bare += row[1].surface_get_array_len(0)/3
			rich += row[0].mesh.surface_get_array_index_len(0)/3
			closed = closed and row[0].mesh.get_aabb().grow(.01).size.length()>row[1].get_aabb().size.length()*.99
	check(look.rough.is_empty() and rich>bare*2 and rich<bare*12 and look.odd==0,"the stones are cut finer, each of them whole (%d faces, were %d)" % [rich,bare])
	check(closed and look.furthest>.05 and look.furthest<=look.Hewer.STRAY+.001,"and none leaves the shell you bump into (%.2f m)" % look.furthest)

	# Grass: on the ground, never on tar, and nothing to bump into.
	var blades := 0
	var on_road := 0
	var adrift := 0
	for key in look.beds:
		if not is_instance_valid(look.beds[key]):
			continue
		# A headless renderer keeps no plants, so sow the same square again and read them from the plot.
		var plot = look.survey(key)
		plot.sow()
		for i in range(0,plot.rows.size(),12):
			var p := Vector3(plot.corner.x+plot.rows[i+3],plot.rows[i+7],plot.corner.y+plot.rows[i+11])
			blades += 1
			on_road += int(world.scenery.reserved(p,0.) or world.roads.any(func(road): return road.nearby(p,-1.8)))
			if i%108==0:
				adrift += int(absf(p.y-Vector3(plot.rows[i+1],plot.rows[i+5],plot.rows[i+9]).length()*.43-world.relief.grade(p.x,p.z))>1.3)
	check(blades>500 and on_road==0,"grass keeps off the road (%d cards, %d on it)" % [blades,on_road])
	check(adrift<blades*.002,"and stands on the ground (%d)" % adrift)
	check(look.find_children("*","CollisionObject3D",true,false).all(func(body): return look.verges.is_ancestor_of(body)),"and none of it can be bumped into")
	# Leaves stand exactly where the crowns were.
	var balls := 0
	var crowns := 0
	for key in look.groves:
		balls += look.groves[key].multimesh.instance_count
		crowns += look.crowns[key].size()
	check(balls>0 and balls==crowns,"every near crown is drawn once as leaves (%d)" % balls)

	# What lies beside the road: dead cars, poles, rail, litter.
	for i in 600:
		look.verges.tend(at)
	var things: Array[Node] = look.verges.find_children("*","MeshInstance3D",true,false)
	var lying := {"kinds":{},"on_road":0,"adrift":0,"in_place":0,"hollow":0,"buried":0}
	for thing: MeshInstance3D in things:
		var id := String(thing.name).rstrip("0123456789")
		lying.kinds[id] = true
		var spot: Vector3 = thing.global_position-world.position
		var tread := id.begins_with("shred")
		for lane in world.roads:
			if not tread and lane.nearby(spot,0.) and lane.curve.get_closest_point(spot*Vector3(1,0,1)).distance_to(spot*Vector3(1,0,1))<lane.half+.5:
				lying.on_road += 1
		lying.adrift += int(not tread and absf(spot.y-world.relief.grade(spot.x,spot.z))>.6)
		lying.in_place += int(world.scenery.reserved(spot,0.))
		lying.hollow += int(look.verges.SOLID.has(id) and not thing.get_parent().get_children().any(func(body): return body is StaticBody3D and body.transform.is_equal_approx(thing.transform)))
	check(things.size()>40 and lying.kinds.size()>=8,"old cars, poles, rail and litter lie beside the road (%d, %s)" % [things.size(),", ".join(lying.kinds.keys())])
	check(lying.on_road==0 and lying.in_place==0,"none of it on a lane, in a place or in the lot of a stop (%d, %d)" % [lying.on_road,lying.in_place])
	check(lying.adrift==0 and lying.hollow==0,"all of it is on the ground, and what looks solid is (%d, %d)" % [lying.adrift,lying.hollow])
	var first := things.map(func(thing): return [thing.name,thing.global_position.snapped(Vector3.ONE*.01)])
	look.verges.free()
	for i in 12:
		look.line_road(at)
		look.stepped += 1
	for i in 600:
		look.verges.tend(at)
	var again: Array = look.verges.find_children("*","MeshInstance3D",true,false).map(func(thing): return [thing.name,thing.global_position.snapped(Vector3.ONE*.01)])
	check(first==again,"and it lies the same way next time")

	# The story turns the clock: an evening, a night under a moon, and a morning that stays. Everything that is a thing
	# stays what it was.
	var clock: float = day.current_time
	var dressed: int = look.tended.size()
	var noon: float = look.shown[1]
	var high: float = look.shown[2].z.y
	day.current_time = 18.1
	await tick(world,at,160)	# the light comes round in two seconds
	check(look.bright and world.look.by=="dusk" and day.environment!=sky and day.environment.sky.sky_material.shader==preload("res://world/look/air.gdshader"),"at dusk it is the same sky")
	check(day.sun.light_energy<noon*.8 and day.sun.global_basis.z.y>0. and day.sun.global_basis.z.y<high*.6,"with a low sun (%.2f of %.2f, %.2f up)" % [day.sun.light_energy,noon,day.sun.global_basis.z.y])
	day.current_time = 20.
	await tick(world,at,160)
	check(look.bright and world.look.by=="moon" and day.sun.light_energy<noon*.5 and day.sun.global_basis.z.y>0.,"at night there is a moon, and it is no second sun (%.2f, %.2f by day)" % [day.sun.light_energy,noon])
	check(walls.shader==preload("res://world/cities/masonry.gdshader") and walls.get_shader_parameter("daylight")==0.,"with the lit windows of the cities")
	# hours.gd sets the clock and the shade again and again while the story runs.
	day.current_time = 20.1
	day.ambient_energy = .5
	world.look._process(.016)
	check(is_equal_approx(day.sun.light_energy,look.shown[1]) and day.environment.ambient_light_energy==1.,"and it stays when the clock moves on")
	check(look.inside and not look.ribbons.is_empty() and world.terrain.material.get("_shader_parameters").land==1. and look.tended.size()>=dressed,"the road, the ground and the rocks stay")
	check(look.verges.stood==things.size(),"and so do the cars beside it")
	# On its way to the morning the clock runs back through the afternoon.
	for hour: float in [17.,16.6,16.2,15.8]:
		day.current_time = hour
		await tick(world,at,1)
	check(world.look.by!="sun","the night doesn't turn to afternoon on the way to morning")
	day.current_time = 7.6
	await tick(world,at,160)
	var east: Vector3 = day.sun.global_basis.z
	check(look.bright and world.look.by=="dawn" and day.sun.light_energy>noon*.8 and east.y>.2 and east.x>0. and walls.get_shader_parameter("daylight")==1.,"the morning after Act One has its full light, from the east")
	day.current_time = clock
	day.ambient_energy = .83
	await tick(world,at,200)
	check(look.inside and look.bright and world.look.by=="sun" and is_equal_approx(day.sun.light_energy,noon),"and by day its sun comes back")

	# The stops by the road: one of each kind, and the one with a shop in it.
	var kinds := {}
	for i in world.stops.size():
		var site: Dictionary = world.stops[i]
		if not kinds.has(site.kind) or site.caption=="WACO IRON EXCHANGE":
			kinds[site.kind+("+" if site.caption=="WACO IRON EXCHANGE" else "")] = i
	var good := {"stands":0,"clear":0,"words":0,"solid":0,"back":0}
	for i: int in kinds.values():
		world.wayside.clear()
		await process_frame
		world.wayside.stream(world,Vector3(world.stops[i].x,0,world.stops[i].z)+world.position)
		var anchor: Node3D = world.wayside.active[i]
		var blocks := anchor.find_children("*","MultiMeshInstance3D",true,false)
		var words := anchor.find_children("*","Label3D",true,false)
		var hulls := anchor.find_children("*","CollisionShape3D",true,false).size()
		for n in 40:
			look.model_stops()
		var stop: Node3D = anchor.get_node_or_null("Stop")
		if stop==null:
			continue
		good.stands += int(stop.get_child_count()>=1 and stop.get_children().all(func(piece): return piece.mesh!=null and piece.visibility_range_end>50.))
		good.clear += int(not blocks.is_empty() and blocks.all(func(part): return part.visibility_range_begin>=stop.reach()*.7-.01))
		good.words += int(not words.is_empty() and words.all(func(part): return part.visibility_range_begin==0. and part.visible))
		good.solid += int(hulls>0 and anchor.find_children("*","CollisionShape3D",true,false).size()==hulls)
		stop.take_down()
		good.back += int(blocks.all(func(part): return part.visibility_range_begin==0.))
		look.built.clear()
	check(kinds.size()==5 and good.stands==5,"every kind of stop by the road is modelled (%s)" % good)
	check(good.clear==5,"and no plain block shows through it")
	check(good.words==5,"its signs still say what they said")
	check(good.solid==5,"nothing new to bump into, and nothing gone")
	check(good.back==5,"and the blocks come back when the look goes")
	world.wayside.clear()
	await tick(world,at,2)

	# Driving up to a place hands over, and the light eases.
	var belton = world.look.places.belton
	var there := Vector3(belton.middle.x+6.,0,belton.middle.y+30.)
	game.player.position = there
	world.refresh(there)
	settle(world)
	until = Time.get_ticks_msec()+40000
	var eased := false
	while Time.get_ticks_msec()<until:
		await physics_frame
		world.look.update(there)
		eased = eased or belton.inside and belton.turn<1.
		if belton.inside and belton.turn>=1. and belton.dressed:
			break
	check(belton.inside and not look.inside,"a place takes over when you reach it")
	check(eased,"and its light comes round over a few seconds")
	check(absf(day.environment.tonemap_exposure-(belton.exposure if not belton.phone else 1.))<.001,"to just what that place asks for")
	check(world.look.shared_sky()==sky,"with the same shared sky behind both")
	check("gate_road" in world.terrain.material.shader_override.code,"the land round it stays as the road had it")

	# Low, Medium and High, and a machine that turns out slow.
	var looks = world.look
	var grass: MultiMeshInstance3D = belton.dressed.get_node("Grass")
	var all := grass.multimesh.instance_count
	check(looks.fill==2 and grass.multimesh.visible_instance_count==all,"everything is drawn to begin with")
	looks.spared = 2
	looks.update(there)
	var cards: Array = look.tended.values().filter(func(row): return is_instance_valid(row[0]) and row[0].name=="OakSavanna")
	check(not cards.is_empty() and cards.all(func(row): return row[0].material_override.get_shader_parameter("crowns_from")==0.) and look.groves.is_empty(),"the near brush goes back to cards")
	check(looks.fill==0 and grass.multimesh.visible_instance_count==roundi(all*.35) and grass.visibility_range_end<61.,"two steps down, a third of the grass is left and it ends sooner")
	looks.spared = 0
	looks.update(there)
	check(grass.multimesh.visible_instance_count==all and is_equal_approx(grass.visibility_range_end,110.),"and it all comes back")
	check(belton.phone or is_equal_approx(day.sun.directional_shadow_max_distance,140.) and day.environment.ssao_enabled,"with the shadows and the contact shade")
	for i in 800:
		looks.judge(1./60.)
	check(looks.spared==0,"at sixty frames a second nothing is taken")
	for i in 420:
		looks.judge(1./30.)
	check(looks.spared==1,"at thirty for twelve seconds, one step is")
	looks.update(there)
	for i in 420:
		looks.judge(1./30.)
	check(looks.spared==0 and looks.watch.done,"which is put back when it made no difference")
	looks.watch = {"time":0.,"frames":0,"slow":0,"was":0.,"done":false}
	for i in 420:
		looks.judge(1./30.)
	for i in 700:
		looks.judge(1./50.)
	check(looks.spared==1 and not looks.watch.done,"and kept when it did")
	looks.spared = 0
	looks.update(there)

	# The other way round: a place has laid its ground before the road's maps are in.
	look.on = false
	look.untend()
	belton.leave()
	await tick(world,there,8)
	check(belton.inside and look.laid==null and world.terrain.material.get("_shader_parameters").gate_area.z==belton.spread.x,"a place can be first on the ground")
	look.on = true
	await tick(world,there,8)
	var code: String = world.terrain.material.shader_override.code
	check(code.count("uniform sampler2D gate_road ")==1 and look.laid==world.terrain.material and world.terrain.material.get("_shader_parameters")["land"]==1.,"and the road's ground goes round it, laid once")
	check(world.terrain.material.get("_shader_parameters")["gate_area"].z==belton.spread.x,"and leaves it its own")

	# Home again: everything back.
	at = Vector3(6,0,-610)
	game.player.position = at
	world.refresh(at)
	settle(world)
	await tick(world,at,40)
	check(look.inside and not belton.inside,"leaving it hands back to the road")
	check(world.terrain.material.get("_shader_parameters")["gate_road"]==look.maps.asphalt_a and world.terrain.material.get("_shader_parameters")["gate_area"].z<0.,"and the streets are asphalt again")
	world.look.leave()
	var wrong := 0
	for part in were:
		if is_instance_valid(part):
			wrong += int(part.material_override!=were[part][0] or part.visible!=were[part][1] or shape(part)!=were[part][3])
	check(wrong==0,"taken off, every surface is as it was (%d wrong)" % wrong)
	check(day.environment==sky and day.camera_attributes==sun[3] and day.sun.light_color==sun[0] and is_equal_approx(day.sun.light_energy,sun[1]) and day.sun.transform.is_equal_approx(sun[2]),"and so are the sky, the sun and the lens")
	check(asleep(world) and world.terrain.material.shader_override==soil,"and the ground, which was never compiled again")
	check(look.get_child_count()==0 or look.get_children().all(func(node): return node.is_queued_for_deletion()),"no grass or leaves are left behind")
	await tick(world,at,5)
	world.sky_outside(false)
	check(not look.inside and world.daylight==null and look.ribbons.is_empty(),"going home from the road is safe")
	await tick(world,at,2)
	check(look.miles.is_empty(),"and the yard's side of the fence is left alone")
	print("ROAD ",passed," passed, ",failed," failed")
	quit(int(failed>0))
