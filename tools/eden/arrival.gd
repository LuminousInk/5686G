extends "works.gd"

# First Watch Travel desk → Austin → Eden. Keys operate the
# menus and cab. Steering and walking use the production movement axes.
# Use --fixed-fps 60, LONESTAR_FIRST_WATCH=1, LONESTAR_FRONT=1 and a
# fresh XDG_DATA_HOME. The default checks public eligibility. The owner can
# pass -- --works --mounted with LONESTAR_MODELS for actual published roles.
const Works = preload("res://world/eden/waterworks.gd")
const Hollow = preload("res://world/eden/hollow.gd")
var beta
var car
var contacts := []
var route := PackedVector3Array()
var step_peak := 0.
var distance := 0.
var discovery := false


func press(code: Key) -> void:
	for pressed in [true,false]:
		var e := InputEventKey.new()
		e.physical_keycode = code
		e.keycode = code
		e.pressed = pressed
		root.push_input(e)
		await process_frame


func done(success: bool, s: String) -> void:
	print("ROUTE_RESULT ", "PASS " if success else "HOLD ",s)
	if game:
		print("Stream state ",world.sectors.loaded.keys()," failures ",world.sectors.failed," beacons ",game.progress.beacons)
		print("Player ",actor.position," HP ",game.hp," truck ",car.position," hull ",car.hp," maxstep ",step_peak," m ",distance)
	for kind in ["AudioStreamPlayer","AudioStreamPlayer2D","AudioStreamPlayer3D"]:
		for n in root.find_children("*",kind,true,false):
			n.stop()
			n.stream = null
	quit(0 if success else 2)


func run() -> void:
	var scratch := OS.get_environment("XDG_DATA_HOME").trim_suffix("/")
	if (scratch.is_empty() or not ProjectSettings.globalize_path("user://").begins_with(scratch+"/")
			or FileAccess.file_exists(ConvoyState.SLOT)):
		done(false,"fresh isolated XDG_DATA_HOME required")
		return
	var has_models := not OS.get_environment("LONESTAR_MODELS").is_empty()
	if has_models!=installed or mode!=("mounted" if installed else "stock"):
		done(false,"use both --works and --mounted with the model directory or neither in a public run")
		return
	if OS.get_environment("LONESTAR_FIRST_WATCH")!="1" or OS.get_environment("LONESTAR_FRONT")!="1":
		done(false,"First Watch and front input required")
		return
	if change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))!=OK:
		done(false,"scene")
		return
	await scene_changed
	beta = current_scene
	for i in 8: await process_frame
	if not is_instance_valid(beta.startup) or (not installed and beta.owner_profile_requested()):
		done(false,"unexpected First Watch title profile")
		return
	var title = beta.startup.title
	if title.cursor!="new":
		done(false,"unexpected initial title choice")
		return
	await press(KEY_DOWN)
	if title.cursor!="travel":
		done(false,"travel selection")
		return
	await press(KEY_ENTER)
	if not beta.menu.exploring:
		done(false,"travel desk")
		return
	await press(KEY_DOWN)
	if beta.menu.selected!=1:
		done(false,"Austin selection")
		return
	await press(KEY_ENTER)
	for i in 25000:
		if beta.menu.running and not beta.menu.loading: break
		await process_frame
	if beta.current!=1 or not beta.menu.running or beta.menu.loading or paused:
		done(false,"Austin launch")
		return
	game = beta.game
	world = game.corridor
	car = game.car
	actor = game.player
	for i in 80: await physics_frame
	print("Austin arrival ",actor.position," truck ",car.position, " beacons ",game.progress.beacons)
	if not world.sectors.loaded.has("capitol") or "eden" in game.progress.beacons:
		done(false,"invalid departure")
		return
	var input_node
	for n in actor.get_children():
		if n.get_script()==preload("res://gameplay/player_input.gd"): input_node = n
	if not input_node:
		done(false,"no gameplay input")
		return
	# Direct movement axes as in the repository's steering controller, retaining the actual E handler.
	input_node.set_physics_process(false)
	for goal in [Vector2(10.,3340.),Vector2(44.9,3396.)]:
		if not await walk(goal):
			done(false,"blocked walk to truck")
			return
	var aim: Vector3 = (car.position+Vector3.UP*.8-actor.camera.global_position).normalized()
	actor.look(Vector2(wrapf(actor.rotation.y-atan2(-aim.x,-aim.z),-PI,PI),actor.camera.rotation.x-asin(aim.y)))
	for i in 3: await physics_frame
	print("Truck focus ",game.focus()," at ",actor.position)
	await press(KEY_E)
	if not car.driving:
		done(false,"E truck entry")
		return
	plan()
	car.body_entered.connect(func(other): contacts.append(str(other.get_path())))
	if not await drive():
		done(false,"truck drive")
		return
	for i in 250:
		car.drive(Vector2.ZERO,true)
		await physics_frame
		if car.linear_velocity.length()<.24: break
	await press(KEY_E)
	for i in 90: await physics_frame
	if (car.driving or world.sectors.failed or not actor.is_on_floor() or not discovery
			or not world.sectors.loaded.has("eden") or world.sectors.building.has("eden")):
		done(false,"parking and Eden arrival")
		return
	var sector = world.sectors.loaded.eden
	if installed:
		done(await check_arrival(sector),"Travel desk Austin to Eden, mounted role audit")
		return
	print("Source-only resident groups ",get_nodes_in_group("eden_works").size()," canopy ",get_nodes_in_group("eden_canopy").size())
	done(eligible(sector),"Travel desk Austin to Eden, source-only")


# A detached inspector surveys streamed requirements without mounting or publishing.
func eligible(sector: Node3D) -> bool:
	if not get_nodes_in_group("eden_works").is_empty() or not get_nodes_in_group("eden_canopy").is_empty():
		return false
	var survey := Works.new()
	survey.sector = sector
	survey.deltas = game.saves.deltas
	survey.survey()
	var counts := {}
	var ids := {}
	var keys := {}
	var expected := {"canyon_dam_00":69,"canyon_dam_06":68,"collector":14,"eden_relay_14":2,
		"geothermal_15":3,"sluice":12,"inspection":2,"handwheel":8,"governor":31}
	for group: Dictionary in survey.groups:
		counts[group.id] = group.items.size()
		for row: Array in group.items:
			ids["eden_"+group.id+"_"+row[0]] = true
			keys[row[1]] = true
	var ok := survey.chamber_ready() and not survey.failed and counts==expected and survey.groups.size()==9
	ok = ok and ids.size()==209 and keys.size()==27 and survey.queue.size()==28 and "signal" in survey.queue
	print("Closed gate eligibility ",counts," rows ",ids.size()," keys ",keys.size()," queue ",survey.queue.size()," floor ",survey.chamber_ready())
	# Occupy the east slot between survey and publication. Both original
	# colliders and meshes must survive, with no partially published crest.
	if ok:
		var east := sector.get_node("canyon_dam_06")
		var west_mesh := survey.original("canyon_dam_00")
		var east_mesh := survey.original("canyon_dam_06")
		east.set_meta("placeholder_pending",false)
		survey.publish_next()
		east.set_meta("placeholder_pending",true)
		ok = survey.original("canyon_dam_00")==west_mesh and survey.original("canyon_dam_06")==east_mesh
		survey.groups.clear()
		survey.queue.clear()
		survey._process(0.)
		ok = ok and survey.count==0 and survey.failed and not survey.finished and survey.held.size()==9
		print("Changed abutment preserved both supports and refused incomplete work ",ok)
	survey.free()
	var stand := preload("res://world/eden/stand.gd").new()
	stand.prepare(world.relief,sector.global_position-world.position,"","")
	var base: String = get_script().resource_path.get_base_dir()
	var models: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(base.path_join("sources.json"))).models
	var kinds := {}
	for slot in stand.kinds:
		var model: int = stand.MODELS[slot]
		kinds[model] = kinds.get(model,0)+1
	for model in stand.MODELS:
		var recipe: Dictionary = models["%02d" % model]
		if Hollow.TREES[model]!=recipe.file or Hollow.TREE_DIGESTS[model]!=recipe.sha256:
			return false
	if kinds!={1:595,2:234,4:1724,5:141,9:381,10:1374,12:351,13:1160,14:634}:
		return false
	var aligned := 0
	var trunks := Hollow.Trunks.new()
	trunks.stand = stand
	for k: String in stand.anchors:
		var tree := trunks.anchor_slot(sector,k)
		if not tree:
			return false
		var tag: String = tree.get_meta("asset_tag")
		tree.set_meta("asset_tag","landmark.spring")
		var rejected := not trunks.anchor_slot(sector,k)
		tree.set_meta("asset_tag",tag)
		if not rejected:
			return false
		aligned += 1
	print("Tree eligibility ",stand.ids.size()," anchor alignments ",aligned)
	return ok and stand.valid and aligned==10 and stand.ids.size()==6594 and check_trunks(trunks,true)


func walk(goal: Vector2) -> bool:
	var p := Vector2.ZERO
	var stuck := 0
	for i in 2100:
		var at := Vector2(actor.position.x,actor.position.z)
		var delta := goal-at
		if delta.length()<.16:
			actor.move(Vector2.ZERO)
			for f in 15: await physics_frame
			return actor.is_on_floor()
		stuck = stuck+1 if p.distance_to(at)<.003 else 0
		if stuck>25:
			print("Stuck ",actor.position," target ",goal)
			for j in actor.get_slide_collision_count():
				print("contact ",actor.get_slide_collision(j).get_collider().get_path())
			return false
		p = at
		actor.move(delta.normalized()*minf(1.,delta.length()*2.5),true)
		await physics_frame
	return false


func plan() -> void:
	var road = world.get_node("i35")
	for z in range(3396,5102,2):
		var p: Vector3 = world.position+road.at_north(world.position.z-z)
		p.x -= 3.5
		p.x = lerpf(car.position.x,p.x,smoothstep(3396.,3440.,z))
		route.append(p)
	var lane = world.get_node("sw")
	# Pass the end of the bridge barrier before turning onto the spur.
	var sw := PackedVector3Array()
	for i in range(1,lane.samples.size()-1):
		var p: Vector3 = lane.samples[i]+world.position
		if p.z<5124. and sw.is_empty(): continue
		var f: Vector3 = (lane.samples[i+1]-lane.samples[i-1]).slide(Vector3.UP).normalized()
		sw.append(p+f.cross(Vector3.UP)*2.12)
	var a: Vector3 = route[-1]
	var b: Vector3 = sw[0]
	var c := a+Vector3.BACK*29.
	var d := b+Vector3(23.,0.,-23.)
	print("Bridge exit and spur ",a," -> ",b)
	for i in range(1,41):
		route.append(a.bezier_interpolate(c,d,b,i/41.))
	route.append_array(sw)


func drive() -> bool:
	var nearest := 0
	var prev: Vector3 = car.position
	var stalled := 0
	for tick in 16500:
		await physics_frame
		var p: Vector3 = car.position
		var speed: float = car.pace()
		var step_m := prev.distance_to(p)
		distance += step_m
		step_peak = maxf(step_peak,step_m)
		prev = p
		while nearest+1<route.size() and p.distance_squared_to(route[nearest+1])<=p.distance_squared_to(route[nearest]): nearest += 1
		var err := (route[nearest]-p).slide(Vector3.UP).length()
		var remaining := (route[-1]-p).slide(Vector3.UP).length()
		stalled = stalled+1 if absf(speed)<.3 else 0
		if tick%3000==0: print("Drive ",tick," ",p," lane error ",err)
		if not discovery and "eden" in game.progress.beacons:
			print("Discovered Eden ",tick," ",p," radius ",Vector2(-722.,5409.).distance_to(Vector2(p.x,p.z)))
			discovery = Vector2(-722.,5409.).distance_to(Vector2(p.x,p.z))<=250.5
			if not discovery: return false
		if (not car.driving or world.sectors.failed or world.chunks.size()>5 or not world.chunks.has(world.cell)
				or err>7. or step_m>.85 or stalled>165 or car.hp<=0 or not contacts.is_empty()):
			print("Drive held ",tick," ",p," err ",err," active ",car.driving," speed ",speed," contacts ",contacts)
			return false
		if remaining<14.:
			car.drive(Vector2.ZERO,true)
			return true
		var target := 18.
		if p.z<3450.: target = 7.2
		if p.z>5040. and p.z<5160.: target = 7.5
		target = minf(target,lerpf(5.3,18.,smoothstep(23.,80.,remaining)))
		var look := nearest
		while look+1<route.size() and p.distance_to(route[look])<clampf(speed*.77,5.2,15.): look += 1
		var heading: Vector3 = car.global_basis.inverse()*(route[look]-p)
		var gain := lerpf(2.5,4.5,clampf(speed/18.,0.,1.))
		var steer := clampf(atan2(heading.x,heading.z)*gain,-1.,1.)
		car.drive(Vector2(steer,clampf((target-speed)*.25,-.6,.82)))
	return false
