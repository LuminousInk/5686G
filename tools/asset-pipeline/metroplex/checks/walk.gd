extends SceneTree

# Enter at the surveyed terrain and use the real player controller all the
# way to the destination. No position correction between waypoints.
const DEALEY := {
	"check_in":[[70.66,-138.2],[70.66,-150.41],[74.61,-150.85],[74.61,-151.96],
		[70.37,-151.96],[70.,-154.47],[68.,-154.36],[70.66,-154.36],[70.66,-138.2]],
	"court":[[98.,-136.17],[98.14,-141.52],[98.03,-145.59],[99.13,-153.31],
		[99.13,-157.06,-21.43],[99.13,-154.17],[115.13,-162.18],[119.45,-162.18],
		[119.45,-142.9],[119.45,-136.62],[125.44,-136.62],[125.44,-142.1,-22.71]],
	"pharmacy":[[83.44,-136.5],[83.44,-140.86,-21.58],[85.64,-140.86],[88.25,-140.03],
		[84.,-140.84],[83.44,-140.78],[83.44,-137.28],[98.37,-136.6],[98.27,-144.22,-21.98],
		[98.27,-136.58],[111.82,-136.58],[111.82,-140.16,-22.22]],
	"balcony":[[70.66,-138.2],[70.66,-143.8,-20.83],[70.66,-148.1],[70.66,-150.4],
		[70.66,-155.5],[71.77,-155.5],[77.26,-155.5,-17.73],[77.26,-153.2],
		[76.51,-152.76],[76.51,-150.4],[69.88,-150.4],[69.88,-151.],[67.43,-151.],[67.43,-147.14]],
	"attic":[[70.66,-138.2],[70.66,-150.4],[70.66,-155.5],[71.77,-155.5],
		[77.26,-155.5],[77.26,-153.2],[76.51,-152.76],[76.51,-150.4],
		[70.46,-150.4],[70.46,-155.45],[77.14,-155.45,-14.64],[77.14,-151.5]],
	"station":[[70.66,-138.2],[70.66,-143.8],[70.66,-148.1],[70.66,-150.4],
		[70.66,-155.5],[71.77,-155.5],[77.26,-155.5],[77.26,-153.2],
		[76.51,-152.76],[76.51,-150.4],[69.88,-150.4],[69.88,-151.],[67.43,-151.],[67.43,-147.14],
		[67.43,-142.,-16.61],[51.23,-142.,-9.65],[51.23,-130.8,-6.03],
		[66.1,-130.8],[75.,-130.8,-2.36],[84.28,-130.4],[84.28,-116.43,-2.36],
		[86.05,-116.43],[101.2,-116.43],[117.23,-116.43,-15.97],[117.23,-106.82,-18.07],
		[117.23,-101.64,-18.88],[106.91,-101.64,-22.64],[98.23,-101.64],
		[98.23,-104.86,-22.64],[98.23,-101.62],[98.23,-96.28]],
	"shelter":[[98.23,-96.28],[98.23,-104.69,-22.64],[99.22,-104.26],[101.,-104.26],
		[103.42,-104.82],[104.23,-106.12],[103.33,-104.82],[100.,-104.26],[98.23,-104.26],[98.23,-96.28]],
	"roof":[[98.23,-96.28],[98.23,-101.62],[106.91,-101.64,-22.64],
		[117.23,-101.64,-18.88],[117.23,-106.82,-18.07],[106.74,-106.82],[101.15,-106.82]],
	"dispatch":[[-10,30],[-29,17],[-43,6],[-55,-5],[-61,-7],[-61,-12,-24.43],
		[-61,-15,-24.43],[-62,-15],[-67.28,-15,-21.844],[-67.28,-16.9],[-64,-16.9,-21.844]],
	"escape":[[-61,-7],[-61,-15],[-67.28,-15],[-67.28,-16.9],
		[-65,-16.9],[-62,-17.31],[-61.2,-19.5],[-61.35,-21.63,-21.84],
		[-58.43,-21.63],[-50,-21.63,-16.82],[-50,-35.6,-11.05],
		[-44.68,-35.6,-11.53],[-44.68,-6],[-44.68,28],[-44.68,65],[-44.68,112,-11.53],[-44.68,129]],
	"service":[[-104,-4.43],[-104,.1],[-104,5.24,-22.965],[-104,11.64],
		[-107.76,13.35],[-107.76,16.58],[-107.76,18.56,-22.815],[-107.76,14.22],
		[-108.,12.28],[-109.67,10.4],[-109.89,4.09],[-109.89,-4.4]],
	"frontage":[[-146,66],[-143,54],[-143,29],[-143,9.6],[-141,2.5],
		[-136,-2.58],[-129,-4.43],[-109,-4.43],[-88,-4.43],[-62,-4.43],[-34,-4.43]],
	"ridge":[[-44.68,131],[-44.68,120],[-44.68,96,-11.53],[-44.68,79],
		[-44.68,68],[-44.68,61],[-44.68,47],[-44.68,35],[-44.68,7,-11.53],
		[-44.68,-21],[-44.68,-46],[-44.68,-72],[-44.68,-83,-11.53]]
}
const STOCKYARDS := {
	"packing":[[34.,-66.],[39.5,-65.],[39.5,-50.],[45.,-50.6],[54.,-50.8],
		[56.43,-53.85],[56.43,-50.83],[65.,-50.88],[65.,-68.]],
	"chute":[[37.97,39.6],[37.97,13.4],[38.,7.48],[38.,11.65],[41.12,11.4],
		[41.12,1.],[41.12,-15.5],[52.55,-15.5],[52.55,-32.],[52.55,-35.33]],
	"cattle":[[52.55,43.6],[52.55,27.],[52.55,-15.5],[52.55,-35.29],
		[39.5,-35.29],[39.5,-46.]],
	"weigh_in":[[0.,-19.],[24.,-19.],[24.,-28.31],[24.,-32.],[24.,-38.66],[24.,-43.],
		[24.,-55.],[24.,-62.,-11.207],[34.,-62.],[34.,-56.],[34.,-50.],[34.,-41.],
		[34.,-38.24],[34.,-35.3],[52.55,-35.3],[52.55,-19.]],
	"press":[[34.,-68.],[34.,-62.3],[34.,-57.],[34.,-46.],[34.,-42.21],
		[24.,-42.21],[24.,-51.05],[26.65,-51.05],[24.,-51.05],[24.,-38.],[24.,-18.]],
	"consignment":[[0.,-19.],[24.,-19.],[24.,-28.31,-11.21],[24.,-32.,-11.19],
		[22.36,-32.],[24.,-32.],[24.,-35.1],[39.5,-35.1],[39.5,-44.,-12.5]],
	"blue":[[53.,-18.],[52.55,-20.],[52.55,-28.9],[52.55,-32.],[54.49,-32.],
		[52.55,-32.],[52.55,-35.29],[24.,-35.29],[24.,-28.65],[24.,-19.]],
	"call":[[23.,-18.],[24.,-19.],[24.,-35.4],[57.45,-35.4],[57.45,-38.72],
		[63.42,-38.72],[63.42,-40.8,-7.93],[61.67,-40.55,-7.95]],
	"signal_box":[[39.5,-45.],[39.5,-35.24],[57.45,-35.24],[57.45,-38.72],
		[63.42,-38.72],[63.42,-40.8,-7.93],[61.17,-40.8],
		[63.42,-40.8],[63.42,-38.72],[57.45,-38.72],[57.45,-35.24],[52.55,-35.24],
		[52.55,-27.9],[52.55,-19.6]],
	"flats":[[39.5,-45.],[39.5,-35.2],[35.,-35.2],[35.,-28.8],[24.,-28.8],[24.,-18.]]
}
var game
var player
var world
var frames := 0
var failed := 0


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	RenderingServer.render_loop_enabled = false
	root.disable_3d = true
	var zone = load("res://main.tscn").instantiate()
	root.add_child(zone)
	for tick in 14:
		await physics_frame
	game = zone.get_node("Game")
	player = game.player
	world = game.corridor
	world.set_physics_process(false)
	player.set_physics_process(false)
	for n in player.get_children():
		if n.get_script()==preload("res://gameplay/player_input.gd"):
			n.process_mode = Node.PROCESS_MODE_DISABLED
	var filter := OS.get_cmdline_user_args()
	var routes := DEALEY.duplicate(true)
	var back: Array = routes.station.duplicate(true)
	back.reverse()
	routes.from_shelter = back
	routes.merge(STOCKYARDS)
	for label in routes:
		if filter.is_empty() or label in filter:
			var ok := await walk("stockyards" if label in STOCKYARDS else "dealey",routes[label])
			if ok and label=="dispatch":
				ok = await collect("dealey","last_coach_radio","circuitry")
			if ok and label=="attic":
				ok = await collect("dealey","union_supper","food")
			if ok and label=="call":
				ok = await collect("stockyards","waybill_phone","circuitry")
			print("ROUTE ",label," ",ok)
			if not ok:
				failed += 1
	zone.queue_free()
	await process_frame
	print("DISTRICTS failures=",failed," ticks=",frames)
	quit(int(failed!=0 or frames==0))


func walk(key: String, path: Array) -> bool:
	var s = world.sectors
	player.global_position = s.location(key,[path[0][0],.16,path[0][1]])
	player.velocity = Vector3.ZERO
	player.rotation = Vector3.ZERO
	world.refresh(player.global_position)
	world.director.update(player.global_position,6.)
	for tick in 7000:
		await process_frame
		if not world.cities.busy() and not s.busy():
			break
	if s.failed or s.busy() or world.cities.busy() or not s.loaded.has(key):
		return false
	var site = s.loaded[key].get_node_or_null("District_"+key)
	if not site or not site.done:
		return false
	var origin: Vector3 = site.global_position
	for tick in 8:
		await physics_frame
	for p in path:
		if not await step(origin,Vector2(p[0],p[1])):
			return false
		if p.size()>2 and absf(player.global_position.y-p[2])>.1:
			print("Wrong level ",player.global_position-origin)
			return false
	return true


func step(origin: Vector3, point: Vector2) -> bool:
	var best := INF
	var stalls := 0
	for tick in 900:
		await physics_frame
		var at: Vector3 = player.global_position-origin
		var v := point-Vector2(at.x,at.z)
		player.move(v.normalized() if v.length()>.14 else Vector2.ZERO)
		player._physics_process(1./60.)
		frames += 1
		if v.length()<=.14 and player.is_on_floor():
			print("REACHED ",point," level ",snappedf(at.y,.001))
			return true
		if v.length()<best-.015:
			best = v.length()
			stalls = 0
		else:
			stalls += 1
		if stalls>55:
			print("BLOCK ",at," seeking ",point)
			for j in player.get_slide_collision_count():
				var contact: KinematicCollision3D = player.get_slide_collision(j)
				print(contact.get_collider()," ",contact.get_collider_shape()," ",contact.get_normal())
			return false
	print("TIMEOUT ",player.global_position-origin," seeking ",point)
	return false


func collect(key: String, id: String, resource: String) -> bool:
	var body: Node3D = world.sectors.loaded[key].get_node_or_null(id)
	if body==null or body.get_meta("placeholder_pending"):
		return false
	var had: int = game.bag.count(resource)
	var center := body.global_position+Vector3.UP*.16
	for child in body.get_children():
		if child is CollisionShape3D:
			center = child.global_position
	player.camera.look_at(center)
	print("LOOT ",body.global_position," ",body.get_meta("resolved_path")," ",game.focus())
	if game.focus()!="Salvage "+resource or not game.interact():
		return false
	player.camera.rotation = Vector3.ZERO
	if game.interact() or game.bag.count(resource)!=had+1:
		return false
	await process_frame
	var expected: Dictionary = game.saves.deltas.changes()
	if expected.get(key,{}).get(key+"_"+id,{}).get("kind")!="looted":
		return false
	var save := JSON.stringify(game.saves.snapshot(),"",true,true)
	if not game.saves.restore(save) or game.saves.deltas.changes()!=expected:
		return false
	for i in 9000:
		await process_frame
		if not world.cities.busy() and not world.sectors.busy():
			break
	var sector = world.sectors.loaded.get(key)
	return sector and not sector.has_node(id) and game.bag.count(resource)==had+1
