extends SceneTree

# Native route, inventory, barter and unloading regression. Use an isolated
# ROUNDHOUSE_TEST_SAVE. --owner requires actual companion packs including cast.
const City = preload("res://world/south/austin_stock.gd")
const Depot = preload("res://world/south/antone/v2/depot.gd")
const Neighbours = preload("res://world/south/antone/v2/neighbours.gd")
const Bridge = preload("res://world/south/antone/freeways.gd")
const START := Vector3(-921.,-5.,7385.)
const ORIGINAL := {"mission":Vector2(-824,7559),"river_walk":Vector2(-921,7365)}
const SCENES := {"crossroads":"10408941057","blackout":"12198355361","theatre":"7730892469",
	"school_bunker":"13211718275","shelter":"8ae9b3b7e8324033a061ebc8a9e33753",
	"burned":"12015661880","tenement":"8812190537","printworks":"8639689582","boarding":"8638891696",
	"veranda":"9483167217","turquoise":"9483167217","swing":"7940550031",
	"television":"9485641856","cola_banner":"93816830834174",
	"petrol":"7924004700","park_truck":"18252554915","rocket_board":"8596329272",
	"rocket_shop":"7924004700","refill":"7924004700","rocket_rate":"7924004700",
	"bungalow":"8072986974","joists":"8072986974","atom_board":"8596329272",
	"walkup":"10527996678","streamliner":"16109879826","workshop":"14503026369",
	"cola_fridge":"93816830834174","stockpot":"13337984511","swivel":"13991950186",
	"steak_sign":"85170450162138","parts_sign":"85170450162138","rolled_cab":"108106412564690",
	"filling_station":"13991147764","pier":"8587855708","cracked":"9535840182","switcher":"11574854937"}
var game
var world
var loader
var owner := false
var issues := 0
var shots := 0
var placements := 0
var people := 0
var traffic := 0
var tested := 0
var notes := 0
var fittings := 0


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool,detail: String) -> void:
	if not ok:
		issues += 1
		if issues<=24:
			printerr("FAIL San Antonio | ",detail)


func run() -> void:
	# This candidate must never consume old V1 results or activate a private pack.
	if not preload("res://world/south/antone/dispatch.gd").v2_source_receipt() and not preload("res://world/south/antone/dispatch.gd").v2_review_source_receipt():
		print("HOLD Lavaca V2 | exact activation receipt and companions required")
		quit(1 if "--owner" in OS.get_cmdline_user_args() else 0)
		return
	var base := ProjectSettings.globalize_path("res://")
	loader = load(base.path_join("../tools/capture_load.gd").simplify_path())
	owner = City.ready() and Depot.ready()
	var args := OS.get_cmdline_user_args()
	if "--owner" in args:
		check(owner and Neighbours.ready(),"expected private geometry and residents")
	if "--fallback" in args:
		check(not owner,"expected unaided game")
	# Exercise the actual rendering server buffer even on a slow software GPU.
	# The separate capture pass draws the views with the gameplay settings.
	RenderingServer.render_loop_enabled = false
	var zone = load("res://main.tscn").instantiate()
	root.add_child(zone)
	game = zone.get_node("Game")
	world = game.corridor
	if world.relief.antone_generation!=preload("res://world/south/antone/dispatch.gd").v2_expected_generation():
		printerr("HOLD Lavaca V2 | current world selected another generation")
		zone.queue_free()
		await process_frame
		quit(1)
		return
	for child in game.player.get_children():
		if child.get_script()==preload("res://gameplay/player_input.gd"):
			child.process_mode = Node.PROCESS_MODE_DISABLED
	for i in 12:
		await physics_frame
	game.player.set_physics_process(false)
	world.set_physics_process(false)
	game.player.camera.make_current()
	await visit(true)
	if issues==0 and not "--once" in args:
		var previous = weakref(world.sectors.loaded.river_walk)
		world.refresh(Vector3(-302,0,5052))
		await process_frame
		await physics_frame
		check(not previous.get_ref() and not world.sectors.loaded.has("mission"),"unload")
		var count := placements
		await visit(false)
		check(count==placements,"different scene after reload")
	zone.queue_free()
	await process_frame
	preload("res://world/south/stock.gd").stock.clear()
	preload("res://world/south/temple.gd").shapes.clear()
	City.shapes.clear()
	City.meshes.clear()
	await process_frame
	print("PASS" if issues==0 else "FAIL"," San Antonio | owner=",owner," instances=",placements,
			" fittings=",fittings," notes=",notes," residents=",people," trades=",tested," supported vehicles=",traffic," Jolt rays=",shots," issues=",issues)
	await process_frame
	quit(0 if issues==0 else 1)


func visit(first: bool) -> void:
	game.player.position = START
	world.refresh(START)
	if world.terrain:
		world.terrain.collision_target = game.player.camera
	if not loader.settle(world):
		check(false,"sector publication")
		return
	await physics_frame
	await physics_frame
	for id: String in ORIGINAL:
		var zone: Node3D = world.sectors.loaded.get(id)
		if not zone:
			check(false,"missing "+id)
			return
		addresses(zone,id)
	var district = world.sectors.loaded.river_walk.get_node_or_null("SanAntonio")
	check(owner==(district!=null) and owner==world.relief.antone,"unexpected companion state")
	if not district:
		return
	check(district.global_position.is_zero_approx(),"shifted district")
	placements = 0
	people = 0
	notes = 0
	fittings = 0
	traffic = 0
	var keys := {}
	var sections := {}
	for body in district.get_children():
		if body is Marker3D:
			for child in body.get_children():
				if child.has_meta("placements"):
					fittings += child.get_meta("placements").size()
					check(preload("res://tests/antone_collision.gd").fitting(child),"fixture mismatch "+str(child.get_path()))
				if child.has_meta("san_antonio_note"):
					notes += 1
					if first:
						await read_note(child)
		if body.has_meta("san_antonio_resident"):
			people += 1
			if first:
				await talk(body)
		if body.has_meta("placements") or body.has_meta("part_of"):
			check(preload("res://tests/antone_collision.gd").matches(body),"face mismatch "+str(body.name))
		if body.has_meta("part_of"):
			check(district.has_node(body.get_meta("part_of")),"orphan render page")
		if not body.has_meta("placements"):
			continue
		var key: String = body.get_meta("module")
		var group: Array = body.get_meta("placements")
		var mesh: MultiMesh = body.get_child(-1).multimesh
		check(body.get_child_count()==group.size()+1 and mesh.instance_count==group.size(),key+" counts")
		var uid: String = body.get_meta("source_uid")
		check(not uid.is_empty() and SCENES.get(key,uid)==uid,key+" source")
		keys[key] = uid
		for i in group.size():
			placements += 1
			var pose: Transform3D = group[i][0]
			var block: String = group[i][1]
			sections[block] = sections.get(block,0)+1
			var hit := body.get_child(i) as CollisionShape3D
			check(hit and hit.shape and not hit.disabled and hit.transform.is_equal_approx(pose),key+" collision")
			if block=="Flight":
				traffic += 1
				var floor_hit := ray(pose.origin+Vector3.UP*.5,pose.origin-Vector3.UP*.45,[body.get_rid()])
				check(floor_hit.get("collider",district).get_meta("module","") in ["double","pier","shear"],
						key+" lost deck at "+str(pose.origin))
	for key: String in SCENES:
		check(keys.has(key),"missing "+key)
	if preload("res://world/south/stock.gd").mount():
		check(notes==15 and fittings>=143,"counter fittings")
	var expected := 0
	for block: String in Neighbours.POSTS:
		expected += Neighbours.POSTS[block].size()
	check(people==(expected if Neighbours.ready() else 0),"cast census")
	check(sections.get("Commerce",0)==Bridge.COUNT and traffic>=20,"bridge or traffic census")
	print("Blocks ",sections)
	if first:
		roadways()


func addresses(zone: Node3D,id: String) -> void:
	var data: Dictionary = game.data("zones/"+id)
	check(Vector2(data.xz[0],data.xz[1])==ORIGINAL[id],"original centre "+id)
	var spawn: Marker3D = zone.get_node("VehicleSpawn")
	check(spawn.global_position.distance_to(world.sectors.location(id,data.vehicle_spawn))<.01,id+" car spawn")
	var found := {}
	for body in zone.get_children():
		if body.has_meta("instance_id"):
			found[body.get_meta("instance_id")] = body
	for row in data.objects:
		var node: Node3D = found.get(row.instance_id)
		var pos: Vector3 = world.sectors.location(id,row.transform.pos)
		check(node and node.get_meta("asset_tag","")==row.asset_tag and
			Vector2(node.global_position.x-pos.x,node.global_position.z-pos.z).length()<.01,row.instance_id)


func ray(a: Vector3,b: Vector3,skip := []) -> Dictionary:
	shots += 1
	return game.ray(a,b,skip+[game.player.get_rid(),game.car.get_rid()])


func roadways() -> void:
	# Full length and both directions. Probe at 1 m intervals between wheels.
	for step in int(Bridge.COUNT*Bridge.SPAN):
		var p := Vector3(Bridge.COMMERCE.x+step+.32,Bridge.commerce_y((step+.32)/Bridge.SPAN),Bridge.COMMERCE.y)
		for lane in [-3.,-1.,1.,3.]:
			var at: Vector3 = p+Vector3.BACK*lane
			var hit := ray(at+Vector3.UP*.44,at-Vector3.UP*.44)
			check(not hit.is_empty() and absf(hit.position.y-at.y)<.23,"deck "+str(at))
			check(ray(at+Vector3.UP*.51,at+Vector3.UP*4.35).is_empty(),"overhead "+str(at))
	for i in [0,3]:
		var road = world.roads[i]
		var probes := 0
		for start: Vector3 in road.samples:
			var p: Vector3 = start+world.position
			if p.z<6880. or p.z>7700.:
				continue
			for x in [-5.,-2.,0.,2.,5.] if i==0 else [-1.7,0.,1.7]:
				var at: Vector3 = p+Vector3.RIGHT*x
				var above := ray(at+Vector3.UP*.72,at+Vector3.UP*4.3)
				if above and above.collider.has_meta("module"):
					check(false,"clearance "+str(above.collider.name)+" at "+str(at))
				probes += 1
		check(probes>60,"unsampled route "+str(i))


func talk(actor) -> void:
	check(actor.animation and actor.animation.has_animation("Watch") and actor.animation.has_animation("March"),
			actor.who+" existing clips")
	var offset: Vector3 = Vector3.BACK.rotated(Vector3.UP,actor.rotation.y)
	game.player.position = actor.position+offset*(2.29 if actor.who in ["Sister Mina","Sol Rocha","Beto Cantú","Inés Ortiz"] else 1.7)
	game.player.camera.look_at(actor.position+Vector3.UP*1.2)
	await physics_frame
	game.player.camera.look_at(actor.position+Vector3.UP*1.2)
	if game.aim(3.5)!=actor:
		check(false,actor.who+" unreachable through "+str(game.aim(3.5)))
		return
	var original: Dictionary = game.bag.stock.duplicate()
	check(game.focus()=="Talk to "+actor.who and game.interact() and actor.speech in game.modal,actor.who+" talk")
	check(game.bag.stock==original,"unconfirmed trade")
	game.modal = ""
	if actor.offer.is_empty():
		return
	var deal: Array = actor.OFFERS[actor.offer]
	check(game.focus()==deal[0],actor.who+" quote")
	game.bag.stock.clear()
	check(game.interact() and game.bag.stock.is_empty(),"insufficient stock")
	for item in deal[1]:
		if deal[1][item]<0:
			game.bag.stock[item] = -deal[1][item]
	check(game.interact(),actor.who+" re-open")
	game.modal = ""
	check(game.interact(),actor.who+" accept")
	for item in deal[1]:
		check(game.bag.count(item)==maxi(0,deal[1][item]),actor.who+" receipt "+item)
	game.bag.stock = original
	tested += 1

# Aim at the original concave radio and terminal meshes, down onto
# the control surface so the desk cannot handle the interaction instead.
func read_note(body: StaticBody3D) -> void:
	var p: Vector3 = body.get_child(0).global_position
	var offsets := {
		"LastFare_terminal":Vector3(-.038,0.,-1.319),
		"BellDesk_radio":Vector3(.04,0.,-1.28),
		"Deliveries_terminal":Vector3(-1.19,0.,.04),
		"DayWard_radio":Vector3(.04,0.,1.18),
		"Vela_radio":Vector3(1.012,0.,-.493),
		"LunchWindow_radio":Vector3(-1.14,0.,.58),
		"Warranty_terminal":Vector3(.99,0.,.79),
		"NightClass_radio":Vector3(-.1,0.,1.22),
		"PorchWatch_radio":Vector3(.29,0.,-1.24),
		"BoxOffice_radio":Vector3(-.27,0.,1.24),
		"Baggage_terminal":Vector3(-.1,0.,1.17),
		"FirstResponse_radio":Vector3(.16,0.,-1.24),
		"RailOffice_radio":Vector3(.8,0.,.83),
		"Receiver_terminal":Vector3(0.,0.,1.12),
		"Clinic_radio":Vector3(-.33,0.,1.14)
	}
	game.player.position = p+offsets[String(body.name)]-Vector3.UP*.85
	await physics_frame
	var towards := Vector3.UP*(.28 if String(body.name).ends_with("_terminal") else .078)
	game.player.camera.look_at(p+towards)
	var text: Array = body.get_meta("san_antonio_note")
	check(game.focus()==text[0] and game.interact() and game.modal==text[1],
		"note "+str(body.name)+" blocked by "+str(game.aim(3.5)))
	game.modal = ""
