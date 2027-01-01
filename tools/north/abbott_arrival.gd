extends "inspection_drive.gd"

# First Watch Travel desk → Brazos → I-35 → Abbott. Use --fixed-fps 60,
# LONESTAR_FIRST_WATCH=1, LONESTAR_FRONT=1 and a fresh XDG_DATA_HOME.
# For build 03 placements use LONESTAR_MODELS and -- --north. Separately,
# --models requires the resolved salvage pickup in the project archive.
# The public test checks discovery and salvage without counting private models.
const Library = preload("res://world/north/library.gd")
const Draws = preload("draws.gd")
const CARRIER := Vector2(600.311,-10384.209)
var mounted := "--north" in OS.get_cmdline_user_args()
var beacon := Vector2.ZERO
var discovered_at := INF


func press(key: Key) -> void:
	for down in [true,false]:
		var event := InputEventKey.new()
		event.keycode = key
		event.physical_keycode = key
		event.pressed = down
		root.push_input(event)
		await process_frame


func done(ok: bool, stage: String) -> void:
	print("ABBOTT_ARRIVAL ", "PASS " if ok else "HOLD ",stage," north_requested=",mounted)
	if game:
		print("Abbott feet ",game.player.position," health ",game.hp," truck ",car.position,
				" hull ",car.hp," discovered ",game.progress.beacons)
	for kind in ["AudioStreamPlayer","AudioStreamPlayer2D","AudioStreamPlayer3D"]:
		for node in root.find_children("*",kind,true,false):
			node.stop()
			node.stream = null
	quit(0 if ok else 1)


func run() -> void:
	var scratch := OS.get_environment("XDG_DATA_HOME").trim_suffix("/")
	if (scratch.is_empty() or not ProjectSettings.globalize_path("user://").begins_with(scratch+"/")
			or FileAccess.file_exists(ConvoyState.SLOT) or OS.has_environment("BRAZOS_TRACE")):
		done(false,"fresh isolated directory and no trace required")
		return
	var has_models := not OS.get_environment("LONESTAR_MODELS").is_empty()
	if mounted!=has_models:
		done(false,"use --north only with the owner model directory")
		return
	if OS.get_environment("LONESTAR_FIRST_WATCH")!="1" or OS.get_environment("LONESTAR_FRONT")!="1":
		done(false,"First Watch and front input required")
		return
	if not await depart():
		done(false,"Travel desk to Brazos")
		return
	# The inherited departure walks to the truck and uses the ordinary
	# interaction ray. No cold_start(), beacon injection or map relocation.
	if not await roundhouse_start() or "abbott" in game.progress.beacons:
		done(false,"Brazos to northbound I-35")
		return
	wanted["abbott_carrier" if mounted else "abbott"] = CARRIER
	plan(world.get_node("i35"),Vector3.INF,8225.)
	trim_to(SCALE_LANE[0][1]-1.)
	turnoff(SCALE_LANE,"abbott","i35",8.)
	trim_to(10360.)
	observe_contacts()
	if not await drive() or not await park():
		done(false,"I-35 to Abbott and grounded exit")
		return
	if not check_site():
		done(false,"Abbott placement bindings")
		return
	done(await salvage(),"Brazos through Abbott discovery and unclaimed crate")


func depart() -> bool:
	if change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))!=OK:
		return false
	await scene_changed
	var beta = current_scene
	for i in 8: await process_frame
	if not is_instance_valid(beta.startup) or (not mounted and beta.owner_profile_requested()):
		return false
	var title = beta.startup.title
	if title.cursor!="new":
		return false
	await press(KEY_DOWN)
	if title.cursor!="travel":
		return false
	await press(KEY_ENTER)
	if not beta.menu.exploring or beta.menu.selected!=0:
		return false
	await press(KEY_ENTER)
	for i in 25000:
		if beta.menu.running and not beta.menu.loading:
			break
		await process_frame
	if beta.current!=0 or not beta.menu.running or beta.menu.loading or paused:
		return false
	game = beta.game
	world = game.corridor
	car = game.car
	beacon = world.sectors.centers.abbott
	for i in 16: await physics_frame
	if "abbott" in game.progress.beacons or world.sectors.loaded.has("abbott"):
		return false
	for node in game.player.get_children():
		if node.get_script()==preload("res://gameplay/player_input.gd"):
			# Supply movement axes while preserving normal key handling.
			node.set_physics_process(false)
			return true
	return false


func trim_to(north: float) -> void:
	var keep := route.size()
	while keep>0 and world.position.z-route[keep-1].z>north:
		keep -= 1
	route.resize(keep)
	labels.resize(keep)


# drive() samples every physics tick, while its streaming check runs every 24.
func sample_route(_mode: String, pos: Vector3) -> void:
	if is_inf(discovered_at) and "abbott" in game.progress.beacons:
		discovered_at = beacon.distance_to(Vector2(pos.x,pos.z))
		print("Abbott discovery radius ",discovered_at," at ",pos)


func streamed(pos: Vector3) -> bool:
	if is_finite(discovered_at) and (discovered_at>250.5 or not world.sectors.loaded.has("abbott")):
		return false
	if mounted:
		return super.streamed(pos)
	if is_finite(discovered_at):
		visited["abbott"] = true
	return true


func park() -> bool:
	for i in 250:
		car.drive(Vector2.ZERO,true)
		await physics_frame
		if car.linear_velocity.length()<.24:
			break
	await press(KEY_E)
	for i in 60: await physics_frame
	print("Abbott parking ",car.position-world.position," feet ",game.player.position-world.position)
	return (is_finite(discovered_at) and not car.driving and game.player.is_on_floor()
			and not world.sectors.failed and world.sectors.loaded.has("abbott")
			and not world.sectors.building.has("abbott") and contacts.is_empty())


func check_site() -> bool:
	var sites := get_nodes_in_group("north_sites").filter(func(site): return site.stop.id=="abbott")
	if not mounted:
		return sites.is_empty() and get_nodes_in_group("north_placements").is_empty()
	if not Library.inspection_sites or sites.size()!=1:
		return false
	var site = sites[0]
	if not site.live or site.failed or not site.waiting.is_empty() or site.is_queued_for_deletion():
		return false
	var expected := {}
	var batches := {}
	var plan: Array = JSON.parse_string(FileAccess.get_file_as_string("res://world/north/stops.json"))
	for stop: Dictionary in plan:
		if stop.id!="abbott":
			continue
		for row: Array in stop.items:
			var label: String = "abbott_"+row[0]
			expected[label] = row
			if not batches.has(row[1]):
				batches[row[1]] = PackedStringArray()
			batches[row[1]].append(label)
	var bodies := {}
	for body in get_nodes_in_group("north_placements"):
		var id: String = body.get_meta("placement_id","")
		if not id.begins_with("abbott_"):
			continue
		if body.get_parent()!=site or bodies.has(id) or not expected.has(id) or body.is_queued_for_deletion():
			return false
		var row: Array = expected[id]
		if not matches(body,row[1]) or not body.transform.is_equal_approx(site.pose(row)):
			return false
		bodies[id] = true
	var draws := Draws.new()
	for key: String in batches:
		if not draws.expect(key,Library.read(key,false)):
			return false
	var bindings := {}
	for view in site.find_children("*","GeometryInstance3D",true,false):
		var ids: PackedStringArray = view.get_meta("placement_ids",PackedStringArray())
		if ids.is_empty() or not expected.has(ids[0]):
			return false
		var key: String = expected[ids[0]][1]
		if ids!=batches[key] or not matches(view,key) or not view.is_visible_in_tree():
			return false
		if ids.size()==1:
			if not view is MeshInstance3D or not view.mesh or view.get_parent().get_meta("placement_id","")!=ids[0]:
				return false
		elif not view is MultiMeshInstance3D or not view.multimesh or not view.multimesh.mesh or view.multimesh.instance_count!=ids.size():
			return false
		if not draws.claim(key,view.mesh if ids.size()==1 else view.multimesh.mesh):
			return false
		for id in ids:
			bindings[id] = true
	print("Abbott bound roles ",bodies.size()," mesh bindings ",bindings.size())
	return expected.size()==32 and bodies.size()==32 and bindings.size()==32 and draws.pending.is_empty()


func matches(node: Node, key: String) -> bool:
	var source: Dictionary = Library.NODES.get(node.get_meta("asset_id",""),{})
	return (source.has(key) and source[key]==node.get_meta("source_node",-1)
			and node.get_meta("mesh_path","")==Library.path(key))


func salvage() -> bool:
	var actor = game.player
	var crate = world.sectors.loaded.abbott.get_node_or_null("returns")
	if not crate or crate.get_meta("instance_id","")!="abbott_returns" or crate.get_meta("ls_tag","")!="LS-9C39454851":
		return false
	var resolved: bool = (not crate.get_meta("placeholder_pending",true)
			and crate.get_meta("resolved_path","")=="res://assets/archive/LS-9C39454851.glb")
	print("Abbott crate archive resolved ",resolved)
	if "--models" in OS.get_cmdline_user_args() and not resolved:
		return false
	# Align the movement axes for the existing unclaimed cargo footpath.
	actor.look(Vector2(actor.rotation.y,actor.camera.rotation.x))
	var base: String = get_script().resource_path.get_base_dir()
	var paths: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(base.path_join("walks.json")))
	for point in paths.unclaimed.points.slice(1,8):
		if not await walk(Vector2(point[0]+world.position.x,world.position.z-point[1])):
			printerr("Blocked at ",actor.position-world.position," toward ",point)
			return false
	for i in 30: await physics_frame
	var aim: Vector3 = (crate.global_position+Vector3.UP*.31-actor.camera.global_position).normalized()
	actor.look(Vector2(actor.rotation.y-atan2(-aim.x,-aim.z),actor.camera.rotation.x-asin(aim.y)))
	for i in 4: await physics_frame
	if game.aim(3.5)!=crate or game.focus()!="Salvage wood_scrap":
		printerr("Unexpected crate focus ",game.focus())
		return false
	var stock: int = game.bag.count("wood_scrap")
	await press(KEY_E)
	for i in 3: await physics_frame
	var delta: Dictionary = game.saves.deltas.changes().get("abbott",{}).get("abbott_returns",{})
	print("Abbott returns wood_scrap ",stock," -> ",game.bag.count("wood_scrap")," receipt ",delta)
	return (not is_instance_valid(crate) and delta.get("kind")=="looted" and game.bag.count("wood_scrap")==stock+1
			and actor.is_on_floor() and game.hp>0 and not world.sectors.failed)
