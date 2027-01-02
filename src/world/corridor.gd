extends Node3D
var budget := preload("res://world/publish_budget.gd").new()

const Highway = preload("res://world/highway.gd")
const Ground = preload("res://world/travel_tiles.gd")
var atlas := preload("res://world/texas_map.gd").new()
var encounters := preload("res://world/encounter_director.gd").new()
var resolver
var director := preload("res://world/biome_director.gd").new()
var cities := preload("res://world/cities/districts.gd").new()
var sectors := preload("res://world/corridor_streamer.gd").new()
var look := preload("res://world/look/looks.gd").new()
var game
var relief
var plan: Dictionary
var roads := []
var terrain
var scenery
var chunks := {}
var cell := 999
var last_tile_check := Vector3.INF
var daylight: Sky3D
var edges := StaticBody3D.new()
var stops: Array = JSON.parse_string(FileAccess.get_file_as_string("res://world/waystops.json"))
var wayside = preload("res://world/wayside.gd").new()
var station := "temple"
var active := false
var parked_stream_frozen := false
const PARK_STREAM_DISTANCE := 250.0
const PARK_WAKE_DISTANCE := 200.0


func _ready() -> void:
	game = get_parent()
	plan = game.data("zones/i35_corridor")
	relief = preload("res://world/relief.gd").new(plan)
	position = -relief.depot
	relief.prepare_pads(stops)
	resolver = preload("res://world/asset_tag_resolver.gd").new(game.data("assets/archive_manifest"))
	plan.sectors = game.data("zones/sector_index").sectors
	add_child(sectors)
	sectors.setup(self)
	sectors.instantiated.connect(preload("res://world/garden.gd").interior)
	sectors.instantiated.connect(game.saves.apply_delta)
	sectors.sector_started.connect(game.saves.restore_drops)
	preload("res://world/owner_mission/install.gd").bind_site(self)
	preload("res://world/paluxy.gd").bind_site(self)
	preload("res://world/eden/hollow.gd").bind_site(self)
	preload("res://world/taylor/company_town.gd").bind_site(self)
	add_child(director)
	director.setup(self)
	add_child(look)
	look.setup(self)
	for id in ["i35","sh130","access","rail_south","rail_north","nw","chalk","se","sw"]:
		var road = preload("res://world/railway.gd").new() if id.begins_with("rail") else Highway.new()
		if id=="rail_north":
			road.tracks = 2
		road.name = id
		road.build(plan[id],16 if id=="i35" else 10,relief)
		add_child(road)
		roads.append(road)
	add_child(cities)
	cities.setup(self)
	# Optional reviewed architecture providers validate actual assets before attaching.
	preload("res://world/north/suburbs/provider.gd").install(self)
	preload("res://world/south/suburbs/provider.gd").install(self)
	game.progress.corridor_seed = randi() & 0x7fffffff
	add_child(encounters)
	encounters.setup(self)
	var layer := CanvasLayer.new()
	layer.layer = 20
	add_child(layer)
	layer.add_child(atlas)
	atlas.setup(self)
	# End the playable strip beyond the Dallas turnaround and the San Antonio approach.
	add_child(edges)
	var half_width := float(plan.width)*.5
	var length := float(plan.length)
	for side in [-1,1]:
		boundary(Vector3(half_width*side+(40 if side<0 else 0),0,-length*.5),Vector3(1,480,length+960))
	for z in [399,-length-190]:
		boundary(Vector3(40,0,z),Vector3(plan.width,480,1))


func boundary(center: Vector3, size: Vector3) -> void:
	var wall := CollisionShape3D.new()
	wall.shape = BoxShape3D.new()
	wall.shape.size = size
	wall.position = center
	edges.add_child(wall)


func activate() -> void:
	active = true
	terrain = Ground.new()
	terrain.setup(relief)
	terrain.set_as_top_level(true)
	add_child(terrain)
	terrain.set_camera(get_viewport().get_camera_3d())
	scenery = preload("res://world/landmarks.gd").new(self)


func sky_outside(outside: bool) -> void:
	var zone = game.get_parent()
	if outside and not daylight:
		zone.get_node("Sky").environment = null
		zone.get_node("Sky").camera_attributes = null
		zone.get_node("Sun").hide()
		daylight = Sky3D.new()
		add_child(daylight)
		daylight.tod.latitude = deg_to_rad(30.3)
		daylight.tod.longitude = deg_to_rad(-97.7)
		daylight.tod.utc = -6.0
		daylight.tod.game_time_enabled = false
		daylight.tod.month = 10
		daylight.tod.day = 14
		daylight.current_time = 16.62

		# Use only Environment fog. The additional Sky3D screen pass veils the ridges.
		daylight.fog_enabled = false
		daylight.sky.atm_day_tint = Color("d0d6d3")
		daylight.sky.ground_color = Color("d2bd9f")
		daylight.sky.atm_horizon_light_tint = Color("f3cda9")
		daylight.sky.atm_sun_mie_intensity = .28
		daylight.sky.atm_sun_intensity = 29.
		daylight.sky.cirrus_coverage = .28
		daylight.skydome_energy = 1.16
		daylight.environment.adjustment_enabled = true
		daylight.environment.adjustment_contrast = 1.11
		daylight.environment.adjustment_saturation = .87
		daylight.sky_contribution = .24
		daylight.cloud_intensity = .19
		daylight.sun.directional_shadow_max_distance = 235
		daylight.sun_energy = 2.85
		daylight.ambient_energy = .83
		daylight.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		daylight.environment.ambient_light_color = Color("e2e4ff")
		daylight.environment.ambient_light_sky_contribution = .33
		daylight.environment.fog_light_color = Color("e3c8b5")
		daylight.environment.tonemap_mode = Environment.TONE_MAPPER_AGX
		preload("res://world/garden.gd").exterior(daylight,game.visual_preset)
		daylight.environment.fog_enabled = true
		daylight.environment.fog_density = .00036
		daylight.environment.fog_sky_affect = .08
		GameSettings.grade_exterior(game)
	elif not outside and daylight:
		look.leave()
		GameSettings.full.erase(daylight.environment)
		remove_child(daylight)
		daylight.queue_free()
		daylight = null
		zone.get_node("Sky").environment = zone.lighting.env
		zone.get_node("Sky").camera_attributes = zone.lighting.exposure
		zone.get_node("Sun").show()


func protect_parked_car(at: Vector3) -> void:
	var car = game.car
	var p: Vector3 = car.position
	var distance := Vector2(p.x-at.x,p.z-at.z).length()
	if not car.driving and distance>PARK_STREAM_DISTANCE:
		if not parked_stream_frozen and not car.freeze:
			car.linear_velocity = Vector3.ZERO
			car.angular_velocity = Vector3.ZERO
			car.freeze = true
			parked_stream_frozen = true
		return
	if not parked_stream_frozen or (not car.driving and distance>PARK_WAKE_DISTANCE):
		return
	var support: Dictionary = game.ray(p+Vector3.UP*3,p-Vector3.UP*5,[car.get_rid(),game.player.get_rid()])
	if support.is_empty() or support.normal.y<.25 or not (support.collider is StaticBody3D or support.collider is Terrain3D):
		return
	var depot: bool = support.collider.name==&"DepotYard"
	var tile := Vector2i(floori(p.x/Ground.TILE),floori(p.z/Ground.TILE))
	var car_cell := clampi(floori((position.z-p.z)/plan.chunk),-1,28)
	# Called before refresh; support newly restored this frame thaws next tick.
	if depot or (active and terrain.tiles.has(tile) and chunks.has(car_cell)):
		car.freeze = false
		car.sleeping = false
		parked_stream_frozen = false


# Only the paused travel desk supplies a yielding checkpoint.
func refresh(at: Vector3, checkpoint := Callable()) -> void:
	protect_parked_car(at)
	sectors.request(at)
	cities.request(at)
	if not active:
		if absf(at.x)<42 and absf(at.z)<48:
			return
		activate()
	var distance := Vector2(at.x,at.z).length()
	sky_outside(distance>165)
	if distance<32 and not game.car.driving and game.car.position.length()<42:
		shutdown()
		return
	if at.distance_to(last_tile_check)>120:
		if checkpoint.is_valid():
			# Roads use the immutable profile, independent of Terrain3D uploads.
			terrain.prefetch(at)
			await stream_sections(at,checkpoint)
			await terrain.wait_for_tiles(checkpoint)
			if await checkpoint.call(): return
		last_tile_check = at
		terrain.stream(at)
		if checkpoint.is_valid() and await checkpoint.call(): return
	terrain.set_camera(get_viewport().get_camera_3d())
	wayside.stream(self,at)
	await stream_sections(at,checkpoint)


func stream_sections(at: Vector3, checkpoint: Callable) -> void:
	var north := position.z-at.z
	var index := clampi(floori(north/plan.chunk),-1,28)
	if cell==index or (checkpoint.is_valid() and await checkpoint.call()): return
	# Invalidate until complete so rollback rebuilds the anchor's neighbours.
	cell = 999
	for key in chunks.keys():
		if absi(key-index)>2:
			chunks[key].queue_free()
			chunks.erase(key)
	for k in range(maxi(-1,index-2),mini(29,index+3)):
		if chunks.has(k):
			continue
		var part := Node3D.new()
		part.name = "Mile_%d" % (k+1)
		add_child(part)
		chunks[k] = part
		for road in roads:
			road.section(part,k,plan.chunk)
			if checkpoint.is_valid() and await checkpoint.call():
				part.queue_free()
				chunks.erase(k)
				return
		if k==floori((position.z-35)/plan.chunk):
			var gate := Node3D.new()
			gate.position = Vector3(68,0,35)-position
			gate.rotation.y = -PI/2
			part.add_child(gate)
			scenery.sign_at(gate,Vector3.ZERO,"I-35   /   DALLAS   ·   SAN ANTONE")
		if k>=0:
			scenery.scatter(part,k,plan.chunk)
		for entry in plan.stations:
			if entry.type!="depot" and floori(entry.north/plan.chunk)==k:
				scenery.build(part,entry)
		if checkpoint.is_valid() and await checkpoint.call(): return
	cell = index
	for entry in plan.stations:
		if absf(north-entry.north)<plan.chunk and station!=entry.id:
			station = entry.id
			game.notify(entry.name)


func shutdown() -> void:
	wayside.clear()
	for part in chunks.values():
		part.queue_free()
	chunks.clear()
	terrain.queue_free()
	terrain = null
	scenery = null
	last_tile_check = Vector3.INF
	cell = 999
	active = false


func _physics_process(_delta: float) -> void:
	var at: Vector3 = game.car.position if game.car.driving else game.player.position
	refresh(at)
	look.update(at)
	director.update(at,_delta)
	if active:
		encounters.update(at,_delta)
		discover(at)


func discover(at: Vector3) -> void:
	for entry in plan.sectors:
		if not entry.id in game.progress.beacons and Vector2(at.x,at.z).distance_to(Vector2(entry.xz[0],entry.xz[1]))<=250:
			game.progress.beacons.append(entry.id)
			game.notify("Discovered   ·   "+entry.title)


func travel_block_reason(id: String) -> String:
	if not id in game.progress.beacons or not sectors.catalog.has(id) or game.hp<=0:
		return "Travel unavailable"
	if game.yard.defense.active:
		return "Travel locked · ongoing defense"
	return ""


func travel(id: String) -> bool:
	if not travel_block_reason(id).is_empty():
		return false
	var row: Dictionary = sectors.catalog[id]
	var spawn: Vector3 = sectors.location(id,row.vehicle_spawn)
	if sectors.loaded.has(id):
		spawn = sectors.loaded[id].get_node("VehicleSpawn").global_position
	refresh(spawn)
	game.car.drive(Vector2.ZERO)
	game.car.linear_velocity = Vector3.ZERO
	game.car.angular_velocity = Vector3.ZERO
	game.car.rotation = Vector3.ZERO
	game.car.position = spawn
	game.car.sleeping = false
	game.player.velocity = Vector3.ZERO
	game.player.position = spawn if game.car.driving else sectors.location(id,[row.vehicle_spawn[0]+3,.5,row.vehicle_spawn[2]])
	game.notify(row.title)
	return true
